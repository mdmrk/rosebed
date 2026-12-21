const std = @import("std");

const zigglgen = @import("zigglgen");

const Modules = struct {
    gl_bindings: *std.Build.Module,
    sdl3_dep: *std.Build.Dependency,
    sdl3_mod: *std.Build.Module,
    java_mod: *std.Build.Module,
    mc_client_mod: *std.Build.Module,
    mc_server_mod: *std.Build.Module,
    math_mod: *std.Build.Module,
    core_mod: *std.Build.Module,
    net_mod: *std.Build.Module,
    remote_mod: *std.Build.Module,
    server_mod: *std.Build.Module,
    world_mod: *std.Build.Module,
    assets_mod: *std.Build.Module,
    audio_mod: *std.Build.Module,
    game_mod: *std.Build.Module,
    render_mod: *std.Build.Module,
};

const McSide = enum { client, server };

fn mcModule(
    b: *std.Build,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    java_mod: *std.Build.Module,
    assets_mod: *std.Build.Module,
    side: McSide,
) *std.Build.Module {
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
        },
    });
}

pub fn setupModules(
    b: *std.Build,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    sysroot_include_path: ?std.Build.LazyPath,
) Modules {
    const debug = optimize == .debug;
    const linux = target.result.os.tag == .linux;
    const emscripten = target.result.os.tag == .emscripten;
    const android = androidTarget(target);
    const ios = iosTarget(target);
    const lto: std.zig.LtoMode = if (!debug and linux) .full else .none;

    const gl_bindings =
        if (emscripten or android or ios) zigglgen.generateModule(b, .{
            .api = .gles,
            .version = .@"3.0",
        }) else zigglgen.generateModule(b, .{
            .api = .gl,
            .version = .@"3.3",
            .profile = .core,
        });

    const sdl3_dep = if (sysroot_include_path) |include_path| b.dependency("sdl3", .{
        .target = target,
        .optimize = optimize,
        .c_sdl_strip = !debug,
        .c_sdl_lto = lto,
        .c_sdl_sanitize_c = .off,
        .ext_mixer = true,
        .sdl_system_include_path = include_path,
    }) else b.dependency("sdl3", .{
        .target = target,
        .optimize = optimize,
        .c_sdl_strip = !debug,
        .c_sdl_lto = lto,
        .c_sdl_sanitize_c = .off,
        .ext_mixer = true,
    });
    const sdl3_mod = sdl3_dep.module("sdl3");

    const java_mod = b.createModule(.{
        .root_source_file = b.path("src/java/root.zig"),
        .target = target,
        .optimize = optimize,
    });
    const math_mod = b.createModule(.{
        .root_source_file = b.path("src/math/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    const core_mod = b.createModule(.{
        .root_source_file = b.path("src/core/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    const assets_mod = b.createModule(.{
        .root_source_file = b.path("src/assets/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    const world_mod = b.createModule(.{
        .root_source_file = b.path("src/world/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "java", .module = java_mod },
            .{ .name = "math", .module = math_mod },
            .{ .name = "assets", .module = assets_mod },
        },
    });

    const net_mod = b.createModule(.{
        .root_source_file = b.path("src/net/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    const audio_mod = b.createModule(.{
        .root_source_file = b.path("src/audio/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "sdl3", .module = sdl3_mod },
            .{ .name = "math", .module = math_mod },
            .{ .name = "assets", .module = assets_mod },
        },
    });

    const game_mod = b.createModule(.{
        .root_source_file = b.path("src/game/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "math", .module = math_mod },
            .{ .name = "world", .module = world_mod },
            .{ .name = "assets", .module = assets_mod },
            .{ .name = "net", .module = net_mod },
        },
    });

    const remote_mod = b.createModule(.{
        .root_source_file = b.path("src/remote/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "math", .module = math_mod },
            .{ .name = "world", .module = world_mod },
            .{ .name = "game", .module = game_mod },
            .{ .name = "net", .module = net_mod },
            .{ .name = "assets", .module = assets_mod },
        },
    });

    const render_mod = b.createModule(.{
        .root_source_file = b.path("src/render/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "gl", .module = gl_bindings },
            .{ .name = "sdl3", .module = sdl3_mod },
            .{ .name = "math", .module = math_mod },
            .{ .name = "world", .module = world_mod },
            .{ .name = "game", .module = game_mod },
            .{ .name = "assets", .module = assets_mod },
        },
    });

    const server_mod = b.createModule(.{
        .root_source_file = b.path("src/server/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "math", .module = math_mod },
            .{ .name = "world", .module = world_mod },
            .{ .name = "game", .module = game_mod },
            .{ .name = "net", .module = net_mod },
            .{ .name = "remote", .module = remote_mod },
        },
    });

    return .{
        .gl_bindings = gl_bindings,
        .sdl3_dep = sdl3_dep,
        .sdl3_mod = sdl3_mod,
        .java_mod = java_mod,
        .mc_client_mod = mcModule(b, target, optimize, java_mod, assets_mod, .client),
        .mc_server_mod = mcModule(b, target, optimize, java_mod, assets_mod, .server),
        .math_mod = math_mod,
        .core_mod = core_mod,
        .net_mod = net_mod,
        .remote_mod = remote_mod,
        .server_mod = server_mod,
        .world_mod = world_mod,
        .assets_mod = assets_mod,
        .audio_mod = audio_mod,
        .game_mod = game_mod,
        .render_mod = render_mod,
    };
}

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const debug = optimize == .debug;
    const linux = target.result.os.tag == .linux;
    const lto: std.zig.LtoMode = if (!debug and linux) .full else .none;

    if (target.result.os.tag == .emscripten) return buildWeb(b, target, optimize);
    if (androidTarget(target)) return buildAndroid(b, target, optimize);
    if (iosTarget(target)) return buildIos(b, target, optimize);

    const modules = setupModules(b, target, optimize, null);

    const client = b.addExecutable(.{
        .name = "rosebed",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/client/main.zig"),
            .target = target,
            .optimize = optimize,
            .strip = !debug,
            .imports = &.{
                .{ .name = "gl", .module = modules.gl_bindings },
                .{ .name = "sdl3", .module = modules.sdl3_mod },
                .{ .name = "math", .module = modules.math_mod },
                .{ .name = "core", .module = modules.core_mod },
                .{ .name = "world", .module = modules.world_mod },
                .{ .name = "render", .module = modules.render_mod },
                .{ .name = "game", .module = modules.game_mod },
                .{ .name = "assets", .module = modules.assets_mod },
                .{ .name = "audio", .module = modules.audio_mod },
                .{ .name = "net", .module = modules.net_mod },
                .{ .name = "remote", .module = modules.remote_mod },
            },
        }),
    });
    client.root_module.addAnonymousImport("icon_png", .{
        .root_source_file = b.path("web/favicon-96x96.png"),
    });
    client.root_module.addAnonymousImport("github_png", .{
        .root_source_file = b.path("web/github.png"),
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
            .root_source_file = b.path("src/server/main.zig"),
            .target = target,
            .optimize = optimize,
            .strip = !debug,
            .imports = &.{
                .{ .name = "math", .module = modules.math_mod },
                .{ .name = "core", .module = modules.core_mod },
                .{ .name = "world", .module = modules.world_mod },
                .{ .name = "game", .module = modules.game_mod },
                .{ .name = "net", .module = modules.net_mod },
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

    const bench = b.addExecutable(.{
        .name = "bench",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tools/bench.zig"),
            .target = target,
            .optimize = if (debug) .ReleaseFast else optimize,
            .imports = &.{
                .{ .name = "math", .module = modules.math_mod },
                .{ .name = "world", .module = modules.world_mod },
                .{ .name = "game", .module = modules.game_mod },
                .{ .name = "render", .module = modules.render_mod },
            },
        }),
    });
    const bench_step = b.step("bench", "Time world generation, chunk meshing and level ticks");
    const bench_cmd = b.addRunArtifact(bench);
    bench_cmd.addPassthruArgs();
    bench_step.dependOn(&bench_cmd.step);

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
    const port_step = b.step("port", "Porting tracker: check | report | next | show <unit> | mark (see port/PORTING.md)");
    port_step.dependOn(&port_run.step);

    addFetchAndroidSdl(b);
    addFetchIosSdl(b);

    const client_test_mod = b.createModule(.{
        .root_source_file = b.path("src/client/app.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "gl", .module = modules.gl_bindings },
            .{ .name = "sdl3", .module = modules.sdl3_mod },
            .{ .name = "math", .module = modules.math_mod },
            .{ .name = "core", .module = modules.core_mod },
            .{ .name = "world", .module = modules.world_mod },
            .{ .name = "render", .module = modules.render_mod },
            .{ .name = "game", .module = modules.game_mod },
            .{ .name = "assets", .module = modules.assets_mod },
            .{ .name = "audio", .module = modules.audio_mod },
            .{ .name = "net", .module = modules.net_mod },
            .{ .name = "remote", .module = modules.remote_mod },
        },
    });
    client_test_mod.addAnonymousImport("icon_png", .{
        .root_source_file = b.path("web/favicon-96x96.png"),
    });
    client_test_mod.addAnonymousImport("github_png", .{
        .root_source_file = b.path("web/github.png"),
    });

    const test_step = b.step("test", "Run unit tests");
    test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = modules.java_mod })).step);
    test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = modules.mc_client_mod })).step);
    test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = modules.mc_server_mod })).step);
    test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = modules.math_mod })).step);
    test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = modules.core_mod })).step);
    test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = modules.net_mod })).step);
    test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = modules.server_mod })).step);
    test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = modules.remote_mod })).step);
    test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = server.root_module })).step);
    test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = client_test_mod })).step);
    test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = modules.world_mod })).step);
    test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = modules.render_mod })).step);
    test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = modules.audio_mod })).step);
    test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = modules.game_mod })).step);

    // Parity: fixtures recorded from the real b1.7.3 code (see port/PORTING.md).
    // TODO(port): add to `test` once the legacy failures are ported away.
    const parity_mod = b.createModule(.{
        .root_source_file = b.path("test/parity/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "java", .module = modules.java_mod },
            .{ .name = "math", .module = modules.math_mod },
            .{ .name = "mc", .module = modules.mc_client_mod },
            .{ .name = "world", .module = modules.world_mod },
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
}

fn webBuildId(b: *std.Build) []const u8 {
    return switch (b.runFallible(&.{ "git", "rev-parse", "--short", "HEAD" }, .{ .stderr_behavior = .ignore })) {
        .success => |revision| std.mem.trim(u8, revision, " \r\n"),
        else => "dev",
    };
}

fn buildWeb(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.lang.Optimize) void {
    const debug = optimize == .debug;
    const lto: std.zig.LtoMode = if (!debug) .full else .none;

    const sysroot = b.option([]const u8, "emscripten-sysroot", "Path to the Emscripten sysroot (pass the same path to --sysroot)") orelse {
        std.log.err("'-Demscripten-sysroot' and '--sysroot' are required when building for Emscripten", .{});
        std.process.exit(1);
    };
    const sysroot_include_path = b.graph.cwdRelativePath(b.pathJoin(&.{ sysroot, "include" }));
    const modules = setupModules(b, target, optimize, sysroot_include_path);

    const client_mod = b.createModule(.{
        .root_source_file = b.path("src/client/main.zig"),
        .target = target,
        .optimize = optimize,
        .strip = !debug,
        .link_libc = true,
        .imports = &.{
            .{ .name = "gl", .module = modules.gl_bindings },
            .{ .name = "sdl3", .module = modules.sdl3_mod },
            .{ .name = "math", .module = modules.math_mod },
            .{ .name = "core", .module = modules.core_mod },
            .{ .name = "world", .module = modules.world_mod },
            .{ .name = "render", .module = modules.render_mod },
            .{ .name = "game", .module = modules.game_mod },
            .{ .name = "assets", .module = modules.assets_mod },
            .{ .name = "audio", .module = modules.audio_mod },
            .{ .name = "net", .module = modules.net_mod },
            .{ .name = "remote", .module = modules.remote_mod },
        },
    });
    client_mod.addAnonymousImport("icon_png", .{
        .root_source_file = b.path("web/favicon-96x96.png"),
    });
    client_mod.addAnonymousImport("github_png", .{
        .root_source_file = b.path("web/github.png"),
    });
    client_mod.addSystemIncludePath(sysroot_include_path);
    const client_lib = b.addLibrary(.{
        .linkage = .static,
        .name = "rosebed",
        .root_module = client_mod,
    });
    client_lib.lto = lto;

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
    run_emcc.addArg("-lwebsocket.js");
    run_emcc.addArg("-sEXPORTED_RUNTIME_METHODS=addRunDependency,removeRunDependency");
    run_emcc.addArg("--pre-js");
    run_emcc.addFileArg(b.addWriteFiles().add("pre.js", (
        \\Module['print'] ??= (text) => console.log(text);
        \\Module['printErr'] ??= (text) => console.error(text);
        \\Module['preRun'] = [].concat(Module['preRun'] ?? [], () => {
        \\    if (typeof ENV !== 'undefined') ENV['NO_COLOR'] = '1';
        \\    FS.mkdir('/rosebed');
        \\    FS.mount(IDBFS, {}, '/rosebed');
        \\    Module['addRunDependency']('rosebed-idbfs');
        \\    FS.syncfs(true, (err) => {
        \\        if (err) console.error('rosebed: loading saved data failed', err);
        \\        Module['removeRunDependency']('rosebed-idbfs');
        \\    });
        \\});
    )));
    run_emcc.addArg("--pre-js");
    run_emcc.addFileArg(b.addWriteFiles().add("cache.js", b.fmt(
        \\Module['locateFile'] = (path, prefix) => prefix + path + '?v={s}';
        \\
    , .{webBuildId(b)})));
    run_emcc.addArg("--js-library");
    run_emcc.addFileArg(b.addWriteFiles().add("persist.js", (
        \\addToLibrary({
        \\    rosebed_persist: () => {
        \\        FS.syncfs(false, (err) => {
        \\            if (err) console.error('rosebed: saving to browser storage failed', err);
        \\        });
        \\    },
        \\    rosebed_page_is_secure: () => (typeof location !== 'undefined' && location.protocol === 'https:') ? 1 : 0,
        \\});
    )));
    run_emcc.addArg("--shell-file");
    run_emcc.addFileArg(b.path("web/shell.html"));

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

fn androidTarget(target: std.Build.ResolvedTarget) bool {
    return target.result.abi == .android or target.result.abi == .androideabi;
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

fn buildAndroid(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.lang.Optimize) void {
    const debug = optimize == .debug;
    const arch = target.result.cpu.arch;
    const abi_name = androidAbiName(arch);
    const api = b.option(u32, "android-api", "Minimum Android API level (default: 21)") orelse android_min_api;
    const ndk = androidPath(b, "android-ndk", "Path to the Android NDK", &.{ "ANDROID_NDK_HOME", "ANDROID_NDK_ROOT" });
    const sdk = androidPath(b, "android-sdk", "Path to the Android SDK", &.{ "ANDROID_HOME", "ANDROID_SDK_ROOT" });
    const build_tools_version = b.option([]const u8, "android-build-tools", "Android build-tools version (default: 35.0.0)") orelse "35.0.0";
    const platform = b.option([]const u8, "android-platform", "Android platform to link against (default: android-35)") orelse b.fmt("android-{d}", .{android_target_api});

    const libc_file = androidLibC(b, ndk, arch, api);
    b.graph.system_integration_options.put(b.allocator, "sdl", .user_enabled) catch @panic("OOM");

    const sdl_lib_dir = b.path(b.fmt("{s}/lib/{s}", .{ android_sdl_root, abi_name }));
    const modules = setupModules(b, target, optimize, b.path(android_sdl_root ++ "/include"));

    const client_mod = b.createModule(.{
        .root_source_file = b.path("src/client/main.zig"),
        .target = target,
        .optimize = optimize,
        .strip = !debug,
        .link_libc = true,
        .imports = &.{
            .{ .name = "gl", .module = modules.gl_bindings },
            .{ .name = "sdl3", .module = modules.sdl3_mod },
            .{ .name = "math", .module = modules.math_mod },
            .{ .name = "core", .module = modules.core_mod },
            .{ .name = "world", .module = modules.world_mod },
            .{ .name = "render", .module = modules.render_mod },
            .{ .name = "game", .module = modules.game_mod },
            .{ .name = "assets", .module = modules.assets_mod },
            .{ .name = "audio", .module = modules.audio_mod },
            .{ .name = "net", .module = modules.net_mod },
            .{ .name = "remote", .module = modules.remote_mod },
        },
    });
    client_mod.addAnonymousImport("icon_png", .{
        .root_source_file = b.path("web/favicon-96x96.png"),
    });
    client_mod.addAnonymousImport("github_png", .{
        .root_source_file = b.path("web/github.png"),
    });
    client_mod.addAnonymousImport("touch_png", .{
        .root_source_file = b.path("android/hud.png"),
    });
    client_mod.addLibraryPath(sdl_lib_dir);

    const client = b.addLibrary(.{
        .linkage = .dynamic,
        .name = "main",
        .root_module = client_mod,
    });

    androidPatchSdl(modules.sdl3_mod, libc_file);

    systemLibsWithoutPkgConfig(modules.sdl3_mod);

    const mixer = linkedLibrary(modules.sdl3_mod, "SDL3_mixer");
    mixer.root_module.addLibraryPath(sdl_lib_dir);
    systemLibsWithoutPkgConfig(mixer.root_module);
    mixer.version = null;
    mixer.out_filename = "libSDL3_mixer.so";

    for (client.getCompileDependencies(true)) |compile| compile.setLibCFile(libc_file);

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

fn iosTarget(target: std.Build.ResolvedTarget) bool {
    return target.result.os.tag == .ios;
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
    const debug = optimize == .debug;
    const sdk = iosSdk(b);
    const libc_file = iosLibC(b, sdk);

    b.graph.system_integration_options.put(b.allocator, "sdl", .user_enabled) catch @panic("OOM");

    const sdl_lib_dir = b.path(ios_sdl_root ++ "/lib");
    const modules = setupModules(b, target, optimize, b.path(ios_sdl_root ++ "/include"));

    const client_mod = b.createModule(.{
        .root_source_file = b.path("src/client/main.zig"),
        .target = target,
        .optimize = optimize,
        .strip = !debug,
        .link_libc = true,
        .imports = &.{
            .{ .name = "gl", .module = modules.gl_bindings },
            .{ .name = "sdl3", .module = modules.sdl3_mod },
            .{ .name = "math", .module = modules.math_mod },
            .{ .name = "core", .module = modules.core_mod },
            .{ .name = "world", .module = modules.world_mod },
            .{ .name = "render", .module = modules.render_mod },
            .{ .name = "game", .module = modules.game_mod },
            .{ .name = "assets", .module = modules.assets_mod },
            .{ .name = "audio", .module = modules.audio_mod },
            .{ .name = "net", .module = modules.net_mod },
            .{ .name = "remote", .module = modules.remote_mod },
        },
    });
    client_mod.addAnonymousImport("icon_png", .{
        .root_source_file = b.path("web/favicon-96x96.png"),
    });
    client_mod.addAnonymousImport("github_png", .{
        .root_source_file = b.path("web/github.png"),
    });
    client_mod.addAnonymousImport("touch_png", .{
        .root_source_file = b.path("android/hud.png"),
    });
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
