const std = @import("std");

const java = @import("java");

const EntityLiving = @import("../entity/EntityLiving.zig");
const MathHelper = @import("../util/MathHelper.zig");
const GameSettings = @import("GameSettings.zig");
const SoundPool = @import("SoundPool.zig");

const SoundManager = @This();

/// The calls made on paulscode.sound.SoundSystem, which the audio backend provides.
pub const SoundSystem = struct {
    ptr: *anyopaque,
    vtable: *const VTable,

    pub const Source = struct {
        priority: bool,
        name: []const u8,
        url: []const u8,
        identifier: []const u8,
        to_loop: bool,
        x: f32,
        y: f32,
        z: f32,
        att_model: i32,
        dist_or_roll: f32,
    };

    pub const VTable = struct {
        backgroundMusic: *const fn (ptr: *anyopaque, name: []const u8, url: []const u8, identifier: []const u8, to_loop: bool) void,
        newSource: *const fn (ptr: *anyopaque, source: Source) void,
        newStreamingSource: *const fn (ptr: *anyopaque, source: Source) void,
        play: *const fn (ptr: *anyopaque, name: []const u8) void,
        stop: *const fn (ptr: *anyopaque, name: []const u8) void,
        playing: *const fn (ptr: *anyopaque, name: []const u8) bool,
        setVolume: *const fn (ptr: *anyopaque, name: []const u8, value: f32) void,
        setPitch: *const fn (ptr: *anyopaque, name: []const u8, value: f32) void,
        setListenerPosition: *const fn (ptr: *anyopaque, x: f32, y: f32, z: f32) void,
        setListenerOrientation: *const fn (ptr: *anyopaque, look_x: f32, look_y: f32, look_z: f32, up_x: f32, up_y: f32, up_z: f32) void,
        cleanup: *const fn (ptr: *anyopaque) void,
    };

    // What paulscode does when no audio library works: every call is accepted and nothing plays.
    pub const silent: SoundSystem = .{ .ptr = undefined, .vtable = &.{
        .backgroundMusic = Silent.backgroundMusic,
        .newSource = Silent.newSource,
        .newStreamingSource = Silent.newSource,
        .play = Silent.name,
        .stop = Silent.name,
        .playing = Silent.playing,
        .setVolume = Silent.value,
        .setPitch = Silent.value,
        .setListenerPosition = Silent.position,
        .setListenerOrientation = Silent.orientation,
        .cleanup = Silent.cleanup,
    } };

    const Silent = struct {
        fn backgroundMusic(_: *anyopaque, _: []const u8, _: []const u8, _: []const u8, _: bool) void {}
        fn newSource(_: *anyopaque, _: Source) void {}
        fn name(_: *anyopaque, _: []const u8) void {}
        fn playing(_: *anyopaque, _: []const u8) bool {
            return false;
        }
        fn value(_: *anyopaque, _: []const u8, _: f32) void {}
        fn position(_: *anyopaque, _: f32, _: f32, _: f32) void {}
        fn orientation(_: *anyopaque, _: f32, _: f32, _: f32, _: f32, _: f32, _: f32) void {}
        fn cleanup(_: *anyopaque) void {}
    };

    fn createSilent() anyerror!SoundSystem {
        return silent;
    }
};

/// Stands for the library and codec registration followed by `new SoundSystem()`.
pub var createSoundSystem: *const fn () anyerror!SoundSystem = SoundSystem.createSilent;

pub var snd_system: ?SoundSystem = null;
pub var loaded: bool = false;

// Lets a test stand in for the two positional sounds, as a Java subclass would.
pub const Positional = struct { name: ?[]const u8, x: f32, y: f32, z: f32, volume: f32, pitch: f32, streaming: bool };
pub var stand_in: ?*const fn (Positional) void = null;

sound_pool_sounds: SoundPool,
sound_pool_streaming: SoundPool,
sound_pool_music: SoundPool,
field_587_e: i32 = 0,
options: ?*GameSettings = null,
rand: java.Random,
ticks_before_music: i32,

/// java: SoundManager.<clinit>()V
pub fn clinit() void {
    loaded = false;
}

/// java: SoundManager.<init>()V
pub fn init(gpa: std.mem.Allocator) SoundManager {
    const sounds: SoundPool = .init(gpa);
    const streaming: SoundPool = .init(gpa);
    const music: SoundPool = .init(gpa);
    var rand: java.Random = .initUnseeded();
    const ticks_before_music = rand.nextIntBound(12000);
    return .{
        .sound_pool_sounds = sounds,
        .sound_pool_streaming = streaming,
        .sound_pool_music = music,
        .rand = rand,
        .ticks_before_music = ticks_before_music,
    };
}

pub fn deinit(self: *SoundManager) void {
    self.sound_pool_sounds.deinit();
    self.sound_pool_streaming.deinit();
    self.sound_pool_music.deinit();
}

/// java: SoundManager.loadSoundSettings(LGameSettings;)V
pub fn loadSoundSettings(self: *SoundManager, options: ?*GameSettings) void {
    self.sound_pool_streaming.field_1657_b = false;
    self.options = options;
    if (!loaded and (options == null or options.?.sound_volume != 0.0 or options.?.music_volume != 0.0)) {
        self.tryToSetLibraryAndCodecs();
    }
}

/// java: SoundManager.tryToSetLibraryAndCodecs()V
fn tryToSetLibraryAndCodecs(self: *SoundManager) void {
    self.setLibraryAndCodecs() catch |err| {
        std.log.scoped(.stack_trace).warn("{t}: error linking with the LibraryJavaSound plug-in", .{err});
    };
    loaded = true;
}

// The body of the Java try block: a failure leaves both volumes at 0.
fn setLibraryAndCodecs(self: *SoundManager) !void {
    const options = self.options orelse return error.NullPointer;
    const sound_volume = options.sound_volume;
    const music_volume = options.music_volume;
    options.sound_volume = 0.0;
    options.music_volume = 0.0;
    options.saveOptions();
    snd_system = try createSoundSystem();
    options.sound_volume = sound_volume;
    options.music_volume = music_volume;
    options.saveOptions();
}

/// java: SoundManager.onSoundOptionsChanged()V
pub fn onSoundOptionsChanged(self: *SoundManager) error{NullPointer}!void {
    if (!loaded and (self.options.?.sound_volume != 0.0 or self.options.?.music_volume != 0.0)) {
        self.tryToSetLibraryAndCodecs();
    }

    if (loaded) {
        // There is none if it could not be made.
        const snd = snd_system orelse return error.NullPointer;
        if (self.options.?.music_volume == 0.0) {
            snd.vtable.stop(snd.ptr, "BgMusic");
        } else {
            snd.vtable.setVolume(snd.ptr, "BgMusic", self.options.?.music_volume);
        }
    }
}

/// java: SoundManager.closeMinecraft()V
pub fn closeMinecraft(_: *SoundManager) error{NullPointer}!void {
    if (loaded) {
        const snd = snd_system orelse return error.NullPointer;
        snd.vtable.cleanup(snd.ptr);
    }
}

/// java: SoundManager.addSound(Ljava/lang/String;Ljava/io/File;)V
pub fn addSound(self: *SoundManager, name: []const u8, file: []const u8) !void {
    _ = try self.sound_pool_sounds.addSound(name, file);
}

/// java: SoundManager.addStreaming(Ljava/lang/String;Ljava/io/File;)V
pub fn addStreaming(self: *SoundManager, name: []const u8, file: []const u8) !void {
    _ = try self.sound_pool_streaming.addSound(name, file);
}

/// java: SoundManager.addMusic(Ljava/lang/String;Ljava/io/File;)V
pub fn addMusic(self: *SoundManager, name: []const u8, file: []const u8) !void {
    _ = try self.sound_pool_music.addSound(name, file);
}

/// java: SoundManager.playRandomMusicIfReady()V
pub fn playRandomMusicIfReady(self: *SoundManager) void {
    if (loaded and self.options.?.music_volume != 0.0) {
        const snd = snd_system.?;
        if (!snd.vtable.playing(snd.ptr, "BgMusic") and !snd.vtable.playing(snd.ptr, "streaming")) {
            if (self.ticks_before_music > 0) {
                self.ticks_before_music -%= 1;
                return;
            }

            if (self.sound_pool_music.getRandomSound()) |entry| {
                self.ticks_before_music = self.rand.nextIntBound(12000) +% 12000;
                snd.vtable.backgroundMusic(snd.ptr, "BgMusic", entry.sound_url, entry.sound_name, false);
                snd.vtable.setVolume(snd.ptr, "BgMusic", self.options.?.music_volume);
                snd.vtable.play(snd.ptr, "BgMusic");
            }
        }
    }
}

/// java: SoundManager.func_338_a(LEntityLiving;F)V
pub fn setListener(self: *SoundManager, living: ?*EntityLiving, partial: f32) void {
    if (loaded and self.options.?.sound_volume != 0.0) {
        if (living) |l| {
            const e = &l.base;
            const yaw: f32 = e.prev_rotation_yaw + (e.rotation_yaw - e.prev_rotation_yaw) * partial;
            const x: f64 = e.prev_pos_x + (e.pos_x - e.prev_pos_x) * @as(f64, partial);
            const y: f64 = e.prev_pos_y + (e.pos_y - e.prev_pos_y) * @as(f64, partial);
            const z: f64 = e.prev_pos_z + (e.pos_z - e.prev_pos_z) * @as(f64, partial);
            const pi: f32 = std.math.pi;
            const cos = MathHelper.cos(-yaw * (pi / @as(f32, 180.0)) - pi);
            const sin = MathHelper.sin(-yaw * (pi / @as(f32, 180.0)) - pi);
            const look_x: f32 = -sin;
            const look_z: f32 = -cos;
            const snd = snd_system.?;
            snd.vtable.setListenerPosition(snd.ptr, @floatCast(x), @floatCast(y), @floatCast(z));
            snd.vtable.setListenerOrientation(snd.ptr, look_x, 0.0, look_z, 0.0, 1.0, 0.0);
        }
    }
}

/// java: SoundManager.playStreaming(Ljava/lang/String;FFFFF)V
pub fn playStreaming(self: *SoundManager, name: ?[]const u8, x: f32, y: f32, z: f32, volume: f32, pitch: f32) void {
    if (stand_in) |f| return f(.{ .name = name, .x = x, .y = y, .z = z, .volume = volume, .pitch = pitch, .streaming = true });
    if (loaded and self.options.?.sound_volume != 0.0) {
        const source_name = "streaming";
        const snd = snd_system.?;
        if (snd.vtable.playing(snd.ptr, "streaming")) {
            snd.vtable.stop(snd.ptr, "streaming");
        }

        if (name) |n| {
            const found = self.sound_pool_streaming.getRandomSoundFromSoundPool(n);
            if (found) |entry| {
                if (volume > 0.0) {
                    if (snd.vtable.playing(snd.ptr, "BgMusic")) {
                        snd.vtable.stop(snd.ptr, "BgMusic");
                    }

                    const range: f32 = 16.0;
                    snd.vtable.newStreamingSource(snd.ptr, .{ .priority = true, .name = source_name, .url = entry.sound_url, .identifier = entry.sound_name, .to_loop = false, .x = x, .y = y, .z = z, .att_model = 2, .dist_or_roll = range * 4.0 });
                    snd.vtable.setVolume(snd.ptr, source_name, 0.5 * self.options.?.sound_volume);
                    snd.vtable.play(snd.ptr, source_name);
                }
            }
        }
    }
}

/// java: SoundManager.playSound(Ljava/lang/String;FFFFF)V
pub fn playSound(self: *SoundManager, name: []const u8, x: f32, y: f32, z: f32, volume_in: f32, pitch: f32) void {
    if (stand_in) |f| return f(.{ .name = name, .x = x, .y = y, .z = z, .volume = volume_in, .pitch = pitch, .streaming = false });
    var volume = volume_in;
    if (loaded and self.options.?.sound_volume != 0.0) {
        const found = self.sound_pool_sounds.getRandomSoundFromSoundPool(name);
        if (found) |entry| {
            if (volume > 0.0) {
                self.field_587_e = java.int.irem(self.field_587_e +% 1, 256);
                var buf: [16]u8 = undefined;
                const source_name = sourceName(&buf, self.field_587_e);
                var range: f32 = 16.0;
                if (volume > 1.0) {
                    range *= volume;
                }

                const snd = snd_system.?;
                snd.vtable.newSource(snd.ptr, .{ .priority = volume > 1.0, .name = source_name, .url = entry.sound_url, .identifier = entry.sound_name, .to_loop = false, .x = x, .y = y, .z = z, .att_model = 2, .dist_or_roll = range });
                snd.vtable.setPitch(snd.ptr, source_name, pitch);
                if (volume > 1.0) {
                    volume = 1.0;
                }

                snd.vtable.setVolume(snd.ptr, source_name, volume * self.options.?.sound_volume);
                snd.vtable.play(snd.ptr, source_name);
            }
        }
    }
}

/// java: SoundManager.playSoundFX(Ljava/lang/String;FF)V
pub fn playSoundFX(self: *SoundManager, name: []const u8, volume_in: f32, pitch: f32) void {
    var volume = volume_in;
    if (loaded and self.options.?.sound_volume != 0.0) {
        if (self.sound_pool_sounds.getRandomSoundFromSoundPool(name)) |entry| {
            self.field_587_e = java.int.irem(self.field_587_e +% 1, 256);
            var buf: [16]u8 = undefined;
            const source_name = sourceName(&buf, self.field_587_e);
            const snd = snd_system.?;
            snd.vtable.newSource(snd.ptr, .{ .priority = false, .name = source_name, .url = entry.sound_url, .identifier = entry.sound_name, .to_loop = false, .x = 0.0, .y = 0.0, .z = 0.0, .att_model = 0, .dist_or_roll = 0.0 });
            if (volume > 1.0) {
                volume = 1.0;
            }

            volume *= 0.25;
            snd.vtable.setPitch(snd.ptr, source_name, pitch);
            snd.vtable.setVolume(snd.ptr, source_name, volume * self.options.?.sound_volume);
            snd.vtable.play(snd.ptr, source_name);
        }
    }
}

// The backend copies the name if it keeps it.
fn sourceName(buf: *[16]u8, n: i32) []const u8 {
    return std.fmt.bufPrint(buf, "sound_{d}", .{n}) catch unreachable;
}
