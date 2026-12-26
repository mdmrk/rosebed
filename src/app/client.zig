const std = @import("std");

const mc = @import("mc");
const c = @import("sdl3").c;
const Minecraft = mc.Minecraft;

const Sound = @import("Sound.zig");
const Window = @import("Window.zig");

fn crashed(_: *Minecraft, throwable: Minecraft.UnexpectedThrowable) void {
    std.log.err("{s}: {t}", .{ throwable.description, throwable.cause });
    if (@errorReturnTrace()) |trace| std.debug.dumpErrorReturnTrace(trace);
}

fn installResources(minecraft: *Minecraft) void {
    Sound.installResources(minecraft) catch |err| std.log.warn("sounds: {t}", .{err});
}

// Without a device paulscode does not fail: it goes on in silence.
fn createSoundSystem() anyerror!mc.SoundManager.SoundSystem {
    return Sound.create() catch |err| {
        std.log.warn("no sound: {t}", .{err});
        return .silent;
    };
}

fn utcOffset() i64 {
    var now: c.SDL_Time = 0;
    var date: c.SDL_DateTime = undefined;
    if (!c.SDL_GetCurrentTime(&now) or !c.SDL_TimeToDateTime(now, &date, true)) return 0;
    return date.utc_offset;
}

// rosebed [username [session id]]; the game's folder is the program's own.
pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const io = init.io;
    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);

    @import("java").Random.seedFromClock(init.io);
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

    const base: []const u8 = if (init.environ_map.get("ROSEBED_DIR")) |dir| dir else if (c.SDL_GetBasePath()) |path| std.mem.span(path) else ".";
    Minecraft.minecraft_dir = base;

    var plain: std.ArrayList([]const u8) = .empty;
    if (args.len > 1) for (args[1..]) |arg| try plain.append(arena, arg);

    Window.install();
    Minecraft.ThreadDownloadResources.install = installResources;
    mc.SoundManager.createSoundSystem = createSoundSystem;
    const minecraft = try Minecraft.main(gpa, io, plain.items);
    Window.minecraft = minecraft;
    minecraft.display_unexpected_throwable = crashed;
    minecraft.run();
}
