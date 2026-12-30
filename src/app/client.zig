const std = @import("std");
const builtin = @import("builtin");

const mc = @import("mc");
const sdl3 = @import("sdl3");
const Minecraft = mc.Minecraft;

const Sound = @import("Sound.zig");
const touch = @import("touch.zig");
const web = @import("web.zig");
const Window = @import("Window.zig");

const debug = builtin.mode == .debug and !web.active;

fn crashed(_: *Minecraft, throwable: Minecraft.UnexpectedThrowable) void {
    std.log.err("{s}: {t}", .{ throwable.description, throwable.cause });
    if (@errorReturnTrace()) |trace| std.debug.dumpErrorReturnTrace(trace);
}

fn installResources(minecraft: *Minecraft) void {
    Sound.installResources(minecraft) catch |err| std.log.warn("sounds: {t}", .{err});
}

fn createSoundSystem() anyerror!mc.SoundManager.SoundSystem {
    return Sound.create() catch |err| {
        std.log.warn("no sound: {t}", .{err});
        return .silent;
    };
}

fn utcOffset() i64 {
    const now = sdl3.time.Time.getCurrent() catch return 0;
    const date = sdl3.time.DateTime.fromTime(now, true) catch return 0;
    return date.utc_offset;
}

pub fn main(init: std.process.Init.Minimal) !u8 {
    var arena: std.heap.ArenaAllocator = .init(@import("java").allocator);
    defer arena.deinit();
    const args = try init.args.toSlice(arena.allocator());
    const argv = try arena.allocator().allocSentinel(?[*:0]u8, args.len, null);
    for (argv, args) |*to, from| to.* = @constCast(from.ptr);
    return sdl3.main_funcs.runApp(argv, run);
}

fn androidMain(argc: c_int, argv: [*:null]?[*:0]u8) callconv(.c) c_int {
    return sdl3.main_funcs.runApp(argv[0..@intCast(argc) :null], run);
}

comptime {
    if (builtin.abi.isAndroid()) @export(&androidMain, .{ .name = "SDL_main" });
}

fn platformDir() ![]const u8 {
    if (web.active) return "/rosebed";
    if (touch.phone) return sdl3.filesystem.getPrefPath("mdmrk", "rosebed");
    return sdl3.filesystem.getBasePath() catch ".";
}

fn run(init: sdl3.Init) !void {
    var debug_allocator: std.heap.DebugAllocator(.{ .stack_trace_frames = 0 }) = .init;
    defer if (debug) {
        _ = debug_allocator.deinit();
    };
    const gpa = if (debug) debug_allocator.allocator() else init.gpa;
    const io = if (web.active) web.withDirRead(init.io) else init.io;
    const arena = init.arena.allocator();
    const environment: sdl3.Environment = try .init(true);

    @import("java").Random.seedFromClock(io);
    mc.Items.clinit();
    mc.BiomeGenBase.clinit();
    mc.ChunkBlockMap.clinit();
    mc.StatList.init();
    mc.RenderEngine.clinit();
    mc.EntityRenderer.clinit();
    mc.TileEntityRenderer.clinit();
    mc.ScreenShotHelper.clinit();
    mc.Session.clinit();
    try Minecraft.clinit(gpa);
    Minecraft.utc_offset_seconds = utcOffset();
    mc.ScreenShotHelper.utc_offset_seconds = Minecraft.utc_offset_seconds;

    const base: []const u8 = if (environment.getVariable("ROSEBED_DIR")) |dir| dir else try platformDir();
    Minecraft.minecraft_dir = base;

    var plain: std.ArrayList([]const u8) = .empty;
    if (init.args.len > 1) for (init.args[1..]) |arg| try plain.append(arena, std.mem.span(arg));

    if (touch.phone) {
        try sdl3.hints.set(.orientations, "LandscapeLeft LandscapeRight");
        try sdl3.hints.set(.android_trap_back_button, "1");
    }
    Window.install();
    Minecraft.ThreadDownloadResources.install = installResources;
    mc.SoundManager.createSoundSystem = createSoundSystem;
    const minecraft = try Minecraft.main(gpa, io, plain.items);
    Window.minecraft = minecraft;
    minecraft.display_unexpected_throwable = crashed;
    if (web.active) web.run(minecraft) else minecraft.run();
}
