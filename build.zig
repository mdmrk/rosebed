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
) *std.Build.Module {
    // The game draws with the fixed-function pipeline.
    const gl_mod = zigglgen.generateModule(b, .{ .api = .gl, .version = .@"2.1" });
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

fn setupModules(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.lang.Optimize) Modules {
    const debug = optimize == .debug;
    const sdl3_dep = b.dependency("sdl3", .{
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
        .mc_client_mod = mcModule(b, target, optimize, java_mod, assets_mod, .client),
        .mc_server_mod = mcModule(b, target, optimize, java_mod, assets_mod, .server),
        .assets_mod = assets_mod,
    };
}

fn ltoMode(target: std.Build.ResolvedTarget, optimize: std.lang.Optimize) std.zig.LtoMode {
    return if (optimize != .debug and target.result.os.tag == .linux) .full else .none;
}

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const debug = optimize == .debug;
    const lto = ltoMode(target, optimize);

    switch (target.result.os.tag) {
        .emscripten, .ios => std.process.fatal("the client needs desktop OpenGL; it does not run on {t}", .{target.result.os.tag}),
        else => if (target.result.abi.isAndroid()) std.process.fatal("the client needs desktop OpenGL; it does not run on Android", .{}),
    }

    const modules = setupModules(b, target, optimize);

    const client = b.addExecutable(.{
        .name = "rosebed",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/app/client.zig"),
            .target = target,
            .optimize = optimize,
            .strip = !debug,
            .imports = &.{
                .{ .name = "gl", .module = modules.mc_client_mod.import_table.get("gl").? },
                .{ .name = "sdl3", .module = modules.sdl3_mod },
                .{ .name = "assets", .module = modules.assets_mod },
                .{ .name = "mc", .module = modules.mc_client_mod },
                .{ .name = "java", .module = modules.java_mod },
            },
        }),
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

    const test_step = b.step("test", "Run unit tests");
    for ([_]*std.Build.Module{ modules.java_mod, modules.mc_client_mod, modules.mc_server_mod, client.root_module, server.root_module }) |module| {
        test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = module })).step);
    }

    // Play again what the real game played (../oracle/play.sh and game.sh), and compare.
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

    // Parity: fixtures recorded from the real b1.7.3 code (see port/PORTING.md).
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

    // What the dedicated server does apart, over the port built for it.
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

    // The compressor of `java`, against zlib's own.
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
