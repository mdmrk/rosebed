const std = @import("std");

const zigglgen = @import("zigglgen");

const Modules = struct {
    sdl3_mod: *std.Build.Module,
    java_mod: *std.Build.Module,
    mc_client_mod: *std.Build.Module,
    mc_server_mod: *std.Build.Module,
    assets_mod: *std.Build.Module,
};

const McSide = enum { client, server };

fn mcModule(
    b: *std.Build,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    java_mod: *std.Build.Module,
    assets_mod: *std.Build.Module,
    side: McSide,
    gles: bool,
) *std.Build.Module {
    const gl_mod = if (gles) b.createModule(.{
        .root_source_file = b.path("src/app/gles.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
        .imports = &.{.{ .name = "gles", .module = zigglgen.generateModule(b, .{ .api = .gles, .version = .@"3.0" }) }},
    }) else zigglgen.generateModule(b, .{ .api = .gl, .version = .@"2.1" });
    const options = b.addOptions();
    options.addOption(McSide, "side", side);
    return b.createModule(.{
        .root_source_file = b.path("src/mc/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "java", .module = java_mod },
            .{ .name = "assets", .module = assets_mod },
            .{ .name = "mc_options", .module = options.createModule() },
            .{ .name = "gl", .module = gl_mod },
        },
    });
}

fn setupModules(
    b: *std.Build,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    system_include_path: ?std.Build.LazyPath,
    gles: bool,
) Modules {
    const debug = optimize == .debug;
    const sdl3_dep = if (system_include_path) |include_path| b.dependency("sdl3", .{
        .target = target,
        .optimize = optimize,
        .c_sdl_strip = !debug,
        .c_sdl_lto = ltoMode(target, optimize),
        .c_sdl_sanitize_c = .off,
        .ext_mixer = true,
        .sdl_system_include_path = include_path,
    }) else b.dependency("sdl3", .{
        .target = target,
        .optimize = optimize,
        .c_sdl_strip = !debug,
        .c_sdl_lto = ltoMode(target, optimize),
        .c_sdl_sanitize_c = .off,
        .ext_mixer = true,
    });
    const java_mod = b.createModule(.{
        .root_source_file = b.path("src/java/root.zig"),
        .target = target,
        .optimize = optimize,
    });
    const assets_mod = b.createModule(.{
        .root_source_file = b.path("src/assets/root.zig"),
        .target = target,
        .optimize = optimize,
    });
    return .{
        .sdl3_mod = sdl3_dep.module("sdl3"),
        .java_mod = java_mod,
        .mc_client_mod = mcModule(b, target, optimize, java_mod, assets_mod, .client, gles),
        .mc_server_mod = mcModule(b, target, optimize, java_mod, assets_mod, .server, false),
        .assets_mod = assets_mod,
    };
}

fn ltoMode(target: std.Build.ResolvedTarget, optimize: std.lang.Optimize) std.zig.LtoMode {
    return if (optimize != .debug and (target.result.os.tag == .linux or target.result.os.tag == .emscripten)) .full else .none;
}

fn clientModule(b: *std.Build, modules: Modules, target: std.Build.ResolvedTarget, optimize: std.lang.Optimize) *std.Build.Module {
    const module = b.createModule(.{
        .root_source_file = b.path("src/app/client.zig"),
        .target = target,
        .optimize = optimize,
        .strip = optimize != .debug,
        .link_libc = true,
        .imports = &.{
            .{ .name = "gl", .module = modules.mc_client_mod.import_table.get("gl").? },
            .{ .name = "sdl3", .module = modules.sdl3_mod },
            .{ .name = "assets", .module = modules.assets_mod },
            .{ .name = "mc", .module = modules.mc_client_mod },
            .{ .name = "java", .module = modules.java_mod },
        },
    });
    const options = b.addOptions();
    options.addOption([]const u8, "version", std.mem.trimStart(u8, gitOutput(b, &.{ "git", "describe", "--tags", "--match", "v*", "--abbrev=0" }), "v"));
    module.addOptions("options", options);
    module.addAnonymousImport("touch_png", .{ .root_source_file = b.path("android/hud.png") });
    return module;
}

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const debug = optimize == .debug;
    const lto = ltoMode(target, optimize);

    if (target.result.os.tag == .emscripten) return buildWeb(b, target, optimize);
    if (target.result.abi.isAndroid()) return buildAndroid(b, target, optimize);
    if (target.result.os.tag == .ios) return buildIos(b, target, optimize);

    const gles = b.option(bool, "gles", "Draw with OpenGL ES 3, as on the web and on phones") orelse false;
    const modules = setupModules(b, target, optimize, null, gles);

    const client = b.addExecutable(.{
        .name = "rosebed",
        .root_module = clientModule(b, modules, target, optimize),
    });
    client.lto = lto;

    b.installArtifact(client);

    const run_step = b.step("run", "Run the app");

    const run_cmd = b.addRunArtifact(client);
    run_step.dependOn(&run_cmd.step);

    run_cmd.step.dependOn(b.getInstallStep());

    run_cmd.addPassthruArgs();

    const server = b.addExecutable(.{
        .name = "rosebed-server",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/app/server.zig"),
            .target = target,
            .optimize = optimize,
            .strip = !debug,
            .imports = &.{
                .{ .name = "mc", .module = modules.mc_server_mod },
                .{ .name = "java", .module = modules.java_mod },
            },
        }),
    });
    server.lto = lto;
    b.installArtifact(server);

    const run_server_step = b.step("run-server", "Run the dedicated server");
    const run_server_cmd = b.addRunArtifact(server);
    run_server_step.dependOn(&run_server_cmd.step);
    run_server_cmd.step.dependOn(b.getInstallStep());
    run_server_cmd.addPassthruArgs();

    const fetch_assets = b.addExecutable(.{
        .name = "fetch-assets",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tools/fetch_assets.zig"),
            .target = b.graph.host,
        }),
    });
    const fetch_assets_run = b.addRunArtifact(fetch_assets);
    fetch_assets_run.addDirectoryArg2(.{ .relative = .{ .base = .install_bin, .sub_path = "resources" } }, .{});
    const fetch_assets_step = b.step("fetch-assets", "Download the official Beta 1.7.3 client jar and extract its assets");
    fetch_assets_step.dependOn(&fetch_assets_run.step);

    addFetchAndroidSdl(b);
    addFetchIosSdl(b);

    const port_tool = b.addExecutable(.{
        .name = "port",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tools/port.zig"),
            .target = b.graph.host,
        }),
    });
    const port_run = b.addRunArtifact(port_tool);
    port_run.setCwd(b.path("."));
    port_run.addPassthruArgs();
    port_run.has_side_effects = true;
    const port_step = b.step("port", "Porting tracker: check | report | next | show <unit> | mark (see docs/port/PORTING.md)");
    port_step.dependOn(&port_run.step);

    const test_step = b.step("test", "Run unit tests");
    for ([_]*std.Build.Module{ modules.java_mod, modules.mc_client_mod, modules.mc_server_mod, client.root_module, server.root_module }) |module| {
        test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = module })).step);
    }

    const play_step = b.step("play", "Build the players that compare whole scenes and sessions with the real game's");
    for (
        [_][]const u8{ "play", "play-game", "play-server" },
        [_][]const u8{ "test/play/main.zig", "test/play/game.zig", "test/play/server.zig" },
        [_]*std.Build.Module{ modules.mc_client_mod, modules.mc_client_mod, modules.mc_server_mod },
    ) |name, root, mc_mod| {
        const play = b.addExecutable(.{
            .name = name,
            .root_module = b.createModule(.{
                .root_source_file = b.path(root),
                .target = target,
                .optimize = optimize,
                .imports = &.{
                    .{ .name = "gl", .module = modules.mc_client_mod.import_table.get("gl").? },
                    .{ .name = "java", .module = modules.java_mod },
                    .{ .name = "mc", .module = mc_mod },
                },
            }),
        });
        play_step.dependOn(&b.addInstallArtifact(play, .{}).step);
    }

    const parity_mod = b.createModule(.{
        .root_source_file = b.path("test/parity/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "java", .module = modules.java_mod },
            .{ .name = "mc", .module = modules.mc_client_mod },
        },
    });
    const parity_filter = b.option([]const u8, "parity-filter", "Only run parity tests whose name contains one of these (comma separated)");
    var filters: std.ArrayList([]const u8) = .empty;
    if (parity_filter) |list| {
        var it = std.mem.tokenizeScalar(u8, list, ',');
        while (it.next()) |f| filters.append(b.allocator, f) catch @panic("OOM");
    }
    const parity_test = b.addTest(.{ .root_module = parity_mod, .filters = filters.items });
    const parity_step = b.step("parity", "Run parity tests against fixtures from the real game (-Dparity-filter=Name)");
    parity_step.dependOn(&b.addRunArtifact(parity_test).step);

    const parity_server_mod = b.createModule(.{
        .root_source_file = b.path("test/parity/server.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "java", .module = modules.java_mod },
            .{ .name = "mc", .module = modules.mc_server_mod },
        },
    });
    const parity_server_test = b.addTest(.{ .name = "server", .root_module = parity_server_mod, .filters = filters.items });
    parity_step.dependOn(&b.addRunArtifact(parity_server_test).step);

    if (b.lazyDependency("zlib", .{ .target = target, .optimize = optimize })) |zlib| {
        const zlib_mod = b.createModule(.{
            .root_source_file = b.path("test/parity/zlib.zig"),
            .target = target,
            .optimize = optimize,
            .link_libc = true,
            .imports = &.{.{ .name = "java", .module = modules.java_mod }},
        });
        zlib_mod.linkLibrary(zlib.artifact("z"));
        const zlib_test = b.addTest(.{ .name = "zlib", .root_module = zlib_mod, .filters = filters.items });
        parity_step.dependOn(&b.addRunArtifact(zlib_test).step);
    }
}

fn gitOutput(b: *std.Build, argv: []const []const u8) []const u8 {
    return switch (b.runFallible(argv, .{ .stderr_behavior = .ignore })) {
        .success => |output| std.mem.trim(u8, output, " \r\n"),
        else => "dev",
    };
}

fn buildWeb(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.lang.Optimize) void {
    const sysroot = b.option([]const u8, "emscripten-sysroot", "Path to the Emscripten sysroot (pass the same path to --sysroot)") orelse {
        std.log.err("'-Demscripten-sysroot' and '--sysroot' are required when building for Emscripten", .{});
        std.process.exit(1);
    };
    const sysroot_include_path = b.graph.cwdRelativePath(b.pathJoin(&.{ sysroot, "include" }));
    const modules = setupModules(b, target, optimize, sysroot_include_path, true);

    const client_mod = clientModule(b, modules, target, optimize);
    client_mod.addSystemIncludePath(sysroot_include_path);
    const client_lib = b.addLibrary(.{
        .linkage = .static,
        .name = "rosebed",
        .root_module = client_mod,
    });
    client_lib.lto = ltoMode(target, optimize);
    client_lib.bundle_compiler_rt = true;

    const run_emcc = b.addSystemCommand(&.{"emcc"});

    for (client_lib.getCompileDependencies(false)) |artifact| {
        if (artifact.isStaticLibrary() or artifact.kind == .obj) {
            run_emcc.addArtifactArg2(artifact, .{});
        }
    }

    if (target.result.cpu.arch == .wasm64) {
        run_emcc.addArg("-m64");
    }

    run_emcc.addArgs(switch (optimize) {
        .debug => &.{
            "-O0",
            "-g",
            "-fsanitize=undefined",
        },
        .safe => &.{
            "-O3",
            "-fsanitize=undefined",
            "-fsanitize-minimal-runtime",
        },
        .fast => &.{
            "-O3",
        },
        .small => &.{
            "-Oz",
        },
    });

    if (optimize != .debug) {
        run_emcc.addArgs(&.{ "--closure", "1" });
    }
    run_emcc.addArg("-sFULL_ES3");
    run_emcc.addArg("-sSTACK_SIZE=4mb");
    run_emcc.addArg("-sALLOW_MEMORY_GROWTH=1");
    run_emcc.addArg("-lidbfs.js");
    run_emcc.addArg("-sEXPORTED_RUNTIME_METHODS=addRunDependency,removeRunDependency");
    run_emcc.addArg("--pre-js");
    run_emcc.addFileArg(b.addWriteFiles().add("pre.js", (
        \\Module['print'] ??= (text) => console.log(text);
        \\Module['printErr'] ??= (text) => console.error(text);
        \\Module['preRun'] = [].concat(Module['preRun'] ?? [], () => {
        \\    if (typeof ENV !== 'undefined') ENV['NO_COLOR'] = '1';
        \\    FS.mkdir('/rosebed');
        \\    FS.mount(IDBFS, { autoPersist: true }, '/rosebed');
        \\    Module['addRunDependency']('rosebed-idbfs');
        \\    FS.syncfs(true, (err) => {
        \\        if (err) console.error('rosebed: loading saved data failed', err);
        \\        Module['removeRunDependency']('rosebed-idbfs');
        \\    });
        \\});
    )));
    const revision = gitOutput(b, &.{ "git", "rev-parse", "--short", "HEAD" });
    run_emcc.addArg("--pre-js");
    run_emcc.addFileArg(b.addWriteFiles().add("cache.js", b.fmt(
        \\Module['locateFile'] = (path, prefix) => prefix + path + '?v={s}';
        \\
    , .{revision})));
    run_emcc.addArg("--shell-file");
    const shell = std.mem.replaceOwned(u8, b.allocator, @embedFile("web/shell.html"), "REVISION", revision) catch @panic("OOM");
    run_emcc.addFileArg(b.addWriteFiles().add("shell.html", shell));

    run_emcc.addArg("-o");

    const app_html = run_emcc.addOutputFileArg2("index.html", .{});

    b.getInstallStep().dependOn(&b.addInstallDirectory(.{
        .source_dir = app_html.dirname(),
        .install_dir = .{ .custom = "www" },
        .install_subdir = "",
    }).step);

    b.getInstallStep().dependOn(&b.addInstallDirectory(.{
        .source_dir = b.path("web"),
        .install_dir = .{ .custom = "www" },
        .install_subdir = "",
        .exclude_extensions = &.{".html"},
    }).step);
}

const android_min_api = 21;
const android_target_api = 35;
const android_sdl_root = "android/sdl";

fn androidAbiName(arch: std.Target.Cpu.Arch) []const u8 {
    return switch (arch) {
        .aarch64 => "arm64-v8a",
        .arm => "armeabi-v7a",
        .x86_64 => "x86_64",
        .x86 => "x86",
        else => {
            std.log.err("unsupported Android architecture: {t}", .{arch});
            std.process.exit(1);
        },
    };
}

fn androidTriple(arch: std.Target.Cpu.Arch) []const u8 {
    return switch (arch) {
        .aarch64 => "aarch64-linux-android",
        .arm => "arm-linux-androideabi",
        .x86_64 => "x86_64-linux-android",
        .x86 => "i686-linux-android",
        else => unreachable,
    };
}

fn androidHostTag(host: std.Target) []const u8 {
    return switch (host.os.tag) {
        .macos => "darwin-x86_64",
        .windows => "windows-x86_64",
        else => "linux-x86_64",
    };
}

fn androidPath(b: *std.Build, option_name: []const u8, description: []const u8, variables: []const []const u8) []const u8 {
    if (b.option([]const u8, option_name, description)) |value| return value;
    for (variables) |variable| {
        if (b.graph.environ_map.get(variable)) |value| return value;
    }
    std.log.err("'-D{s}' is required when building for Android (or set {s})", .{ option_name, variables[0] });
    std.process.exit(1);
}

fn androidLibC(b: *std.Build, ndk: []const u8, arch: std.Target.Cpu.Arch, api: u32) std.Build.LazyPath {
    const sysroot = b.pathJoin(&.{ ndk, "toolchains/llvm/prebuilt", androidHostTag(b.graph.host.result), "sysroot" });
    const contents = b.fmt(
        \\include_dir={s}/usr/include
        \\sys_include_dir={s}/usr/include/{s}
        \\crt_dir={s}/usr/lib/{s}/{d}
        \\msvc_lib_dir=
        \\kernel32_lib_dir=
        \\cc_dir={s}/usr/lib/{s}/{d}
        \\darwin_sdk_dir=
        \\
    , .{ sysroot, sysroot, androidTriple(arch), sysroot, androidTriple(arch), api, sysroot, androidTriple(arch), api });

    const name = b.fmt("android-libc-{s}-{d}.txt", .{ androidTriple(arch), api });
    return b.addWriteFiles().add(name, contents);
}

fn sdlTranslateRuns(module: *std.Build.Module) [2]?*std.Build.Step.Run {
    var runs: [2]?*std.Build.Step.Run = @splat(null);
    for (&runs, [_][]const u8{ "c", "sdl_main" }) |*run, import_name| {
        const c_module = module.import_table.get(import_name) orelse continue;
        const root = c_module.root_source_file orelse continue;
        const generated = switch (root) {
            .generated => |generated| generated,
            else => continue,
        };
        const step = module.owner.graph.generated_files.items[@backingInt(generated.index)];
        if (step.tag != .run) continue;
        run.* = @fieldParentPtr("step", step);
    }
    return runs;
}

fn androidPatchSdl(module: *std.Build.Module, libc_file: std.Build.LazyPath) void {
    module.addCMacro("_Nonnull", "");
    module.addCMacro("_Nullable", "");
    module.addCMacro("_Null_unspecified", "");

    for (sdlTranslateRuns(module)) |maybe_run| {
        const run = maybe_run orelse continue;
        const graph = module.owner.graph;
        run.argv.insert(graph.arena, 1, .{ .lazy_path = .{
            .prefix = "--libc=",
            .lazy_path = libc_file.dupe(graph),
            .suffix = "",
            .make_absolute = false,
        } }) catch @panic("OOM");
        libc_file.addStepDependencies(&run.step);
        run.addArgs(&.{ "-D_Nonnull=", "-D_Nullable=", "-D_Null_unspecified=" });
    }
}

fn systemLibsWithoutPkgConfig(module: *std.Build.Module) void {
    for (module.link_objects.items) |*object| switch (object.*) {
        .system_lib => |*system_lib| system_lib.use_pkg_config = .no,
        else => {},
    };
}

fn linkedLibrary(module: *std.Build.Module, name: []const u8) *std.Build.Step.Compile {
    for (module.link_objects.items) |object| switch (object) {
        .other_step => |compile| if (std.mem.eql(u8, compile.name, name)) return compile,
        else => {},
    };
    std.log.err("the sdl3 package no longer links {s}", .{name});
    std.process.exit(1);
}

// Zig computes floats in software on every ARM target whose ABI passes them in integer registers, as Android's does.
// So Zig only gives the LLVM IR, and its clang compiles that for the FPU.
fn armClientModule(
    b: *std.Build,
    client_mod: *std.Build.Module,
    modules: Modules,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    sdl_lib_dir: std.Build.LazyPath,
    libc_file: std.Build.LazyPath,
) *std.Build.Module {
    const soft = b.addObject(.{ .name = "main", .root_module = client_mod });
    soft.setLibCFile(libc_file);

    const patch = b.addRunArtifact(b.addExecutable(.{
        .name = "hard-float",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tools/hard_float.zig"),
            .target = b.graph.host,
        }),
    }));
    patch.addFileArg(soft.getEmittedLlvmIr());
    const ir = patch.addOutputFileArg2("main.ll", .{});

    const clang = b.addSystemCommand(&.{
        b.graph.zig_exe,        "clang",
        "-target",              "armv7a-linux-androideabi",
        "-mfloat-abi=softfp",   "-mfpu=neon",
        "-fPIC",                if (optimize == .debug) "-O0" else "-O2",
        "-Wno-override-module", "-c",
    });
    clang.addFileArg(ir);
    clang.addArg("-o");
    const object = clang.addOutputFileArg2("main.o", .{});

    const module = b.createModule(.{
        .target = target,
        .optimize = optimize,
        .strip = optimize != .debug,
        .link_libc = true,
    });
    module.addObjectFile(object);
    module.addLibraryPath(sdl_lib_dir);
    module.linkSystemLibrary("SDL3", .{ .use_pkg_config = .no });
    module.linkLibrary(linkedLibrary(modules.sdl3_mod, "SDL3_mixer"));
    return module;
}

fn hardFloatC(b: *std.Build, module: *std.Build.Module) void {
    // clang crashes on the NEON intrinsics of dr_libs for this target.
    const flags: []const []const u8 = &.{ "-mfloat-abi=softfp", "-DDR_FLAC_NO_SIMD", "-DDR_MP3_NO_SIMD" };
    for (module.link_objects.items) |object| switch (object) {
        .c_source_file => |file| file.flags = std.mem.concat(b.allocator, []const u8, &.{ file.flags, flags }) catch @panic("OOM"),
        .c_source_files => |files| files.flags = std.mem.concat(b.allocator, []const u8, &.{ files.flags, flags }) catch @panic("OOM"),
        else => {},
    };
}

fn buildAndroid(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.lang.Optimize) void {
    const arch = target.result.cpu.arch;
    const abi_name = androidAbiName(arch);
    const api = b.option(u32, "android-api", "Minimum Android API level (default: 21)") orelse android_min_api;
    const ndk = androidPath(b, "android-ndk", "Path to the Android NDK", &.{ "ANDROID_NDK_HOME", "ANDROID_NDK_ROOT" });
    const sdk = androidPath(b, "android-sdk", "Path to the Android SDK", &.{ "ANDROID_HOME", "ANDROID_SDK_ROOT" });
    const build_tools_version = b.option([]const u8, "android-build-tools", "Android build-tools version (default: 37.0.0)") orelse "37.0.0";
    const platform = b.option([]const u8, "android-platform", "Android platform to link against (default: android-35)") orelse b.fmt("android-{d}", .{android_target_api});

    const libc_file = androidLibC(b, ndk, arch, api);
    b.graph.system_integration_options.put(b.allocator, "sdl", .user_enabled) catch @panic("OOM");

    const sdl_lib_dir = b.path(b.fmt("{s}/lib/{s}", .{ android_sdl_root, abi_name }));
    const modules = setupModules(b, target, optimize, b.path(android_sdl_root ++ "/include"), true);

    const client_mod = clientModule(b, modules, target, optimize);
    client_mod.addLibraryPath(sdl_lib_dir);

    const client = b.addLibrary(.{
        .linkage = .dynamic,
        .name = "main",
        .root_module = if (arch == .arm) armClientModule(b, client_mod, modules, target, optimize, sdl_lib_dir, libc_file) else client_mod,
    });
    if (arch != .arm) client.lto = ltoMode(target, optimize);

    androidPatchSdl(modules.sdl3_mod, libc_file);

    systemLibsWithoutPkgConfig(modules.sdl3_mod);

    const mixer = linkedLibrary(modules.sdl3_mod, "SDL3_mixer");
    mixer.root_module.addLibraryPath(sdl_lib_dir);
    systemLibsWithoutPkgConfig(mixer.root_module);
    mixer.version = null;
    mixer.out_filename = "libSDL3_mixer.so";

    for (client.getCompileDependencies(true)) |compile| {
        compile.setLibCFile(libc_file);
        if (arch == .arm) hardFloatC(b, compile.root_module);
    }

    const apk = androidApk(b, .{
        .sdk = sdk,
        .build_tools = build_tools_version,
        .platform = platform,
        .api = api,
        .abi_name = abi_name,
        .client = client,
        .mixer = mixer,
    });

    b.getInstallStep().dependOn(&b.addInstallFileWithDir(apk, .prefix, "rosebed.apk").step);

    const run_step = b.step("run", "Install and launch the APK on a connected device");
    const install_apk = b.addSystemCommand(&.{ b.pathJoin(&.{ sdk, "platform-tools", "adb" }), "install", "-r" });
    install_apk.addFileArg(apk);
    const launch = b.addSystemCommand(&.{
        b.pathJoin(&.{ sdk, "platform-tools", "adb" }),
        "shell",
        "am",
        "start",
        "-n",
        "io.github.mdmrk.rosebed/org.libsdl.app.SDLActivity",
    });
    launch.step.dependOn(&install_apk.step);
    run_step.dependOn(&launch.step);

    addFetchAndroidSdl(b);
}

const AndroidApkOptions = struct {
    sdk: []const u8,
    build_tools: []const u8,
    platform: []const u8,
    api: u32,
    abi_name: []const u8,
    client: *std.Build.Step.Compile,
    mixer: *std.Build.Step.Compile,
};

fn androidApk(b: *std.Build, options: AndroidApkOptions) std.Build.LazyPath {
    const tools = b.pathJoin(&.{ options.sdk, "build-tools", options.build_tools });
    const aapt2 = b.pathJoin(&.{ tools, "aapt2" });
    const android_jar = b.pathJoin(&.{ options.sdk, "platforms", options.platform, "android.jar" });
    const min_api = b.fmt("{d}", .{options.api});

    const res = b.addWriteFiles();
    _ = res.addCopyFile(b.path("web/favicon-96x96.png"), "mipmap/icon.png");

    const compile_res = b.addSystemCommand(&.{ aapt2, "compile", "--dir" });
    compile_res.addDirectoryArg2(res.getDirectory(), .{});
    compile_res.addArg("-o");
    const compiled_res = compile_res.addOutputFileArg2("resources.zip", .{});

    const link_res = b.addSystemCommand(&.{ aapt2, "link", "--manifest" });
    link_res.addFileArg(b.path("android/AndroidManifest.xml"));
    link_res.addArgs(&.{
        "-I",                   android_jar,
        "--min-sdk-version",    min_api,
        "--target-sdk-version", b.fmt("{d}", .{android_target_api}),
        "--output-to-dir",      "-o",
    });
    const linked_res = link_res.addOutputDirectoryArg2("resources", .{});
    link_res.addFileArg(compiled_res);

    const dex = b.addSystemCommand(&.{ b.pathJoin(&.{ tools, "d8" }), "--min-api", min_api, "--lib", android_jar, "--output" });
    const dex_dir = dex.addOutputDirectoryArg2("dex", .{});
    dex.addFileArg(b.path(android_sdl_root ++ "/classes.jar"));

    const staging = b.addWriteFiles();
    _ = staging.addCopyDirectory(linked_res, "", .{});
    _ = staging.addCopyFile(dex_dir.path(b, "classes.dex"), "classes.dex");
    _ = staging.addCopyFile(options.client.getEmittedBin(), b.fmt("lib/{s}/libmain.so", .{options.abi_name}));
    _ = staging.addCopyFile(options.mixer.getEmittedBin(), b.fmt("lib/{s}/libSDL3_mixer.so", .{options.abi_name}));
    _ = staging.addCopyFile(
        b.path(b.fmt("{s}/lib/{s}/libSDL3.so", .{ android_sdl_root, options.abi_name })),
        b.fmt("lib/{s}/libSDL3.so", .{options.abi_name}),
    );

    const zip = b.addSystemCommand(&.{ "zip", "-q", "-X", "-r", "-n", ".arsc" });
    const unsigned = zip.addOutputFileArg2("unsigned.apk", .{});
    zip.addArg(".");
    zip.setCwd(staging.getDirectory());

    const aligned_step = b.addSystemCommand(&.{ b.pathJoin(&.{ tools, "zipalign" }), "-p", "-f", "4" });
    aligned_step.addFileArg(unsigned);
    const aligned = aligned_step.addOutputFileArg2("aligned.apk", .{});

    const keytool = b.addSystemCommand(&.{
        "keytool",    "-genkeypair", "-keyalg",  "RSA",     "-keysize",  "2048",
        "-validity",  "10000",       "-alias",   "rosebed", "-dname",    "CN=rosebed",
        "-storepass", "android",     "-keypass", "android", "-keystore",
    });
    const keystore = keytool.addOutputFileArg2("debug.keystore", .{});

    const sign = b.addSystemCommand(&.{ b.pathJoin(&.{ tools, "apksigner" }), "sign", "--ks" });
    sign.addFileArg(keystore);
    sign.addArgs(&.{ "--ks-pass", "pass:android", "--key-pass", "pass:android", "--out" });
    const signed = sign.addOutputFileArg2("rosebed.apk", .{});
    sign.addFileArg(aligned);

    return signed;
}

fn addFetchAndroidSdl(b: *std.Build) void {
    const fetch = b.addExecutable(.{
        .name = "fetch-android-sdl",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tools/fetch_android_sdl.zig"),
            .target = b.graph.host,
        }),
    });
    const run = b.addRunArtifact(fetch);
    run.addArg(android_sdl_root);
    const step = b.step("fetch-android-sdl", "Download the prebuilt SDL3 Android library and its Java glue");
    step.dependOn(&run.step);
}

const ios_sdl_root = "ios/sdl";
const ios_app_dir = "Payload/rosebed.app";

fn iosSdk(b: *std.Build) []const u8 {
    if (b.option([]const u8, "ios-sdk", "Path to the iPhoneOS SDK")) |value| return value;
    const output = switch (b.runFallible(&.{ "xcrun", "--sdk", "iphoneos", "--show-sdk-path" }, .{ .stderr_behavior = .ignore })) {
        .success => |stdout| stdout,
        else => {
            std.log.err("'-Dios-sdk' is required when 'xcrun' cannot locate the iPhoneOS SDK", .{});
            std.process.exit(1);
        },
    };
    return b.graph.dupeString(std.mem.trim(u8, output, " \r\n"));
}

fn iosLibC(b: *std.Build, sdk: []const u8) std.Build.LazyPath {
    const contents = b.fmt(
        \\include_dir={s}/usr/include
        \\sys_include_dir={s}/usr/include
        \\crt_dir={s}/usr/lib
        \\msvc_lib_dir=
        \\kernel32_lib_dir=
        \\cc_dir=
        \\darwin_sdk_dir={s}
        \\
    , .{ sdk, sdk, sdk, sdk });

    return b.addWriteFiles().add("ios-libc.txt", contents);
}

fn iosPatchSdl(module: *std.Build.Module, sdk_include: std.Build.LazyPath) void {
    for (sdlTranslateRuns(module)) |maybe_run| {
        const run = maybe_run orelse continue;
        run.addArg("-isystem");
        run.addDirectoryArg2(sdk_include, .{});
    }
}

fn buildIos(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.lang.Optimize) void {
    const sdk = iosSdk(b);
    const libc_file = iosLibC(b, sdk);

    b.graph.system_integration_options.put(b.allocator, "sdl", .user_enabled) catch @panic("OOM");

    const sdl_lib_dir = b.path(ios_sdl_root ++ "/lib");
    const modules = setupModules(b, target, optimize, b.path(ios_sdl_root ++ "/include"), true);

    const client_mod = clientModule(b, modules, target, optimize);
    client_mod.addLibraryPath(sdl_lib_dir);
    client_mod.addRPathSpecial("@executable_path/Frameworks");

    const client = b.addExecutable(.{
        .name = "rosebed",
        .root_module = client_mod,
    });
    client.setLibCFile(libc_file);

    iosPatchSdl(modules.sdl3_mod, b.graph.cwdRelativePath(b.pathJoin(&.{ sdk, "usr/include" })));

    systemLibsWithoutPkgConfig(modules.sdl3_mod);

    const mixer = linkedLibrary(modules.sdl3_mod, "SDL3_mixer");
    mixer.setLibCFile(libc_file);
    mixer.root_module.addLibraryPath(sdl_lib_dir);
    systemLibsWithoutPkgConfig(mixer.root_module);
    mixer.version = null;
    mixer.out_filename = "libSDL3_mixer.dylib";

    const ipa = iosIpa(b, client, mixer);

    b.getInstallStep().dependOn(&b.addInstallFileWithDir(ipa, .prefix, "rosebed.ipa").step);

    addFetchIosSdl(b);
}

fn iosIpa(b: *std.Build, client: *std.Build.Step.Compile, mixer: *std.Build.Step.Compile) std.Build.LazyPath {
    const staging = b.addWriteFiles();
    _ = staging.addCopyFile(client.getEmittedBin(), ios_app_dir ++ "/rosebed");
    _ = staging.addCopyFile(b.path("ios/Info.plist"), ios_app_dir ++ "/Info.plist");
    _ = staging.addCopyFile(mixer.getEmittedBin(), ios_app_dir ++ "/Frameworks/libSDL3_mixer.dylib");
    _ = staging.addCopyDirectory(
        b.path(ios_sdl_root ++ "/SDL3.framework"),
        ios_app_dir ++ "/Frameworks/SDL3.framework",
        .{},
    );

    const zip = b.addSystemCommand(&.{ "zip", "-q", "-X", "-r" });
    const ipa = zip.addOutputFileArg2("rosebed.ipa", .{});
    zip.addArg("Payload");
    zip.setCwd(staging.getDirectory());

    return ipa;
}

fn addFetchIosSdl(b: *std.Build) void {
    const fetch = b.addExecutable(.{
        .name = "fetch-ios-sdl",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tools/fetch_ios_sdl.zig"),
            .target = b.graph.host,
        }),
    });
    const run = b.addRunArtifact(fetch);
    run.addArg(ios_sdl_root);
    const step = b.step("fetch-ios-sdl", "Download the prebuilt SDL3 iOS framework from the official disk image");
    step.dependOn(&run.step);
}
