//! The paulscode SoundSystem that SoundManager drives, on SDL_mixer.

const std = @import("std");

const assets = @import("assets");
const mc = @import("mc");
const mixer = @import("sdl3").mixer;
const Stream = @import("sdl3").io_stream.Stream;
const SoundSystem = mc.SoundManager.SoundSystem;

const Sound = @This();

const embedded_prefix = "embedded:";
const Vec = [3]f32;

const Voice = struct {
    track: mixer.Track,
    name: [16]u8 = undefined,
    name_len: usize = 0,
    priority: bool = false,
    // null: the sound does not depend on the listener (ATTENUATION_NONE).
    at: ?Vec = null,
    fade: f32 = 0,
    volume: f32 = 1,

    fn is(self: *const Voice, name: []const u8) bool {
        return std.mem.eql(u8, self.name[0..self.name_len], name);
    }
    fn rename(self: *Voice, name: []const u8) void {
        self.name_len = @min(name.len, self.name.len);
        @memcpy(self.name[0..self.name_len], name[0..self.name_len]);
    }
};

// paulscode mixes 28 normal channels and 4 streaming ones; the game streams two.
const normal_voices = 28;

device: mixer.Mixer,
voices: [normal_voices + 2]Voice,
decoded: [embedded.len]?mixer.Audio = @splat(null),
next: usize = 0,
listener: Vec = .{ 0, 0, 0 },
look: Vec = .{ 0, 0, -1 },
up: Vec = .{ 0, 1, 0 },

var instance: Sound = undefined;

pub fn create() anyerror!SoundSystem {
    if (instance_ready) return system;
    try mixer.init();
    errdefer mixer.quit();
    instance = .{ .device = try .initDevice(@import("sdl3").audio.Device.default_playback, null), .voices = undefined };
    for (&instance.voices) |*voice| voice.* = .{ .track = try .init(instance.device) };
    instance.voices[normal_voices].rename("BgMusic");
    instance.voices[normal_voices + 1].rename("streaming");
    instance_ready = true;
    return system;
}
var instance_ready = false;

const system: SoundSystem = .{ .ptr = &instance, .vtable = &.{
    .backgroundMusic = backgroundMusic,
    .newSource = newSource,
    .newStreamingSource = newStreamingSource,
    .play = play,
    .stop = stop,
    .playing = playing,
    .setVolume = setVolume,
    .setPitch = setPitch,
    .setListenerPosition = setListenerPosition,
    .setListenerOrientation = setListenerOrientation,
    .cleanup = cleanup,
} };

const Embedded = struct { resource: []const u8, bytes: []const u8 };

const embedded = blk: {
    @setEvalBranchQuota(400_000);
    break :blk collect(assets.sounds);
};

fn collect(comptime namespace: type) []const Embedded {
    comptime {
        var found: []const Embedded = &.{};
        for (@typeInfo(namespace).@"struct".decl_names) |decl_name| {
            const entry = @field(namespace, decl_name);
            if (@TypeOf(entry) == assets.Sound) {
                for (entry.variants) |variant| found = found ++ [1]Embedded{.{ .resource = variant.path, .bytes = variant.bytes }};
            } else if (@TypeOf(entry) == type) {
                found = found ++ collect(entry);
            }
        }
        return found;
    }
}

/// Tells the game about its sounds, as ThreadDownloadResources does: the embedded ones and the
/// music and records that `zig build fetch-assets` puts in the resources folder.
pub fn installResources(minecraft: *mc.Minecraft) !void {
    const gpa = minecraft.gpa;
    const io = minecraft.io;
    for (embedded, 0..) |sound, i| {
        var url: [32]u8 = undefined;
        var name: [256]u8 = undefined;
        const path = if (std.mem.startsWith(u8, sound.resource, "sounds/")) sound.resource["sounds/".len..] else sound.resource;
        try minecraft.installResource(
            try std.fmt.bufPrint(&name, "sound/{s}", .{path}),
            try std.fmt.bufPrint(&url, embedded_prefix ++ "{d}", .{i}),
        );
    }

    const root = try std.Io.Dir.path.join(gpa, &.{ minecraft.mc_data_dir, "resources" });
    defer gpa.free(root);
    var dir = std.Io.Dir.cwd().openDir(io, root, .{ .iterate = true }) catch return;
    defer dir.close(io);
    var walker = try dir.walk(gpa);
    defer walker.deinit();
    while (try walker.next(io)) |entry| {
        if (entry.kind != .file or std.mem.findScalar(u8, entry.path, std.Io.Dir.path.sep) == null) continue;
        const resource = try gpa.dupe(u8, entry.path);
        defer gpa.free(resource);
        std.mem.replaceScalar(u8, resource, std.Io.Dir.path.sep, '/');
        const path = try std.Io.Dir.path.join(gpa, &.{ root, entry.path });
        defer gpa.free(path);
        try minecraft.installResource(resource, path);
    }
}

fn of(ptr: *anyopaque) *Sound {
    return @ptrCast(@alignCast(ptr));
}

fn find(s: *Sound, name: []const u8) ?*Voice {
    for (&s.voices) |*voice| if (voice.is(name)) return voice;
    return null;
}

// A sound that is still playing gives way only when no channel is free, and never if it is a priority one.
fn claim(s: *Sound) ?*Voice {
    for ([_]bool{ true, false }) |only_free| {
        for (0..normal_voices) |offset| {
            const i = (s.next + offset) % normal_voices;
            const voice = &s.voices[i];
            if (if (only_free) voice.track.isPlaying() else voice.priority) continue;
            s.next = (i + 1) % normal_voices;
            return voice;
        }
    }
    return null;
}

fn load(s: *Sound, voice: *Voice, url: []const u8) !void {
    try voice.track.stop(0);
    if (std.mem.startsWith(u8, url, embedded_prefix)) {
        const i = try std.fmt.parseInt(usize, url[embedded_prefix.len..], 10);
        const audio = s.decoded[i] orelse audio: {
            const audio = try mixer.Audio.initIo(s.device, try Stream.initFromConstMem(embedded[i].bytes), true, true);
            s.decoded[i] = audio;
            break :audio audio;
        };
        try voice.track.setAudio(audio);
    } else {
        var buffer: [4096]u8 = undefined;
        try voice.track.setIoStream(try Stream.initFromFile(try std.fmt.bufPrintSentinel(&buffer, "{s}", .{url}, 0), .read_binary), true);
    }
    try voice.track.setFrequencyRatio(1);
}

fn prepare(s: *Sound, voice: *Voice, url: []const u8) void {
    s.load(voice, url) catch |err| std.log.warn("sound {s}: {t}", .{ url, err });
}

fn dot(a: Vec, b: Vec) f32 {
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}

// Linear fade, with the direction seen from the listener (SDL: +x right, +y up, -z ahead).
fn place(s: *const Sound, voice: *Voice) void {
    const at = voice.at orelse {
        voice.track.set3dPosition(null) catch {};
        voice.track.setGain(voice.volume) catch {};
        return;
    };
    const delta: Vec = .{ at[0] - s.listener[0], at[1] - s.listener[1], at[2] - s.listener[2] };
    const distance = @sqrt(dot(delta, delta));
    const gain = std.math.clamp(1 - distance / voice.fade, 0, 1);
    const f = s.look;
    const u = s.up;
    const right: Vec = .{ f[1] * u[2] - f[2] * u[1], f[2] * u[0] - f[0] * u[2], f[0] * u[1] - f[1] * u[0] };
    const scale = if (distance > 0) 1 / distance else 0;
    voice.track.set3dPosition(.{ .x = dot(delta, right) * scale, .y = dot(delta, u) * scale, .z = -dot(delta, f) * scale }) catch {};
    voice.track.setGain(gain * voice.volume) catch {};
}

fn placeAll(s: *Sound) void {
    for (&s.voices) |*voice| if (voice.at != null) s.place(voice);
}

fn backgroundMusic(ptr: *anyopaque, name: []const u8, url: []const u8, _: []const u8, _: bool) void {
    const s = of(ptr);
    const voice = s.find(name) orelse return;
    voice.at = null;
    voice.volume = 1;
    s.prepare(voice, url);
}

fn configure(s: *Sound, voice: *Voice, source: SoundSystem.Source) void {
    voice.priority = source.priority;
    voice.at = if (source.att_model == 0) null else .{ source.x, source.y, source.z };
    voice.fade = source.dist_or_roll;
    voice.volume = 1;
    s.prepare(voice, source.url);
}

fn newSource(ptr: *anyopaque, source: SoundSystem.Source) void {
    const s = of(ptr);
    const voice = s.find(source.name) orelse s.claim() orelse return;
    voice.rename(source.name);
    s.configure(voice, source);
}

fn newStreamingSource(ptr: *anyopaque, source: SoundSystem.Source) void {
    const s = of(ptr);
    s.configure(s.find(source.name) orelse return, source);
}

fn play(ptr: *anyopaque, name: []const u8) void {
    const s = of(ptr);
    const voice = s.find(name) orelse return;
    s.place(voice);
    voice.track.play(null) catch {};
}

fn stop(ptr: *anyopaque, name: []const u8) void {
    const voice = of(ptr).find(name) orelse return;
    voice.track.stop(0) catch {};
}

fn playing(ptr: *anyopaque, name: []const u8) bool {
    const voice = of(ptr).find(name) orelse return false;
    return voice.track.isPlaying();
}

fn setVolume(ptr: *anyopaque, name: []const u8, value: f32) void {
    const s = of(ptr);
    const voice = s.find(name) orelse return;
    voice.volume = value;
    s.place(voice);
}

fn setPitch(ptr: *anyopaque, name: []const u8, value: f32) void {
    const voice = of(ptr).find(name) orelse return;
    // paulscode clamps it so.
    voice.track.setFrequencyRatio(std.math.clamp(value, 0.5, 2.0)) catch {};
}

fn setListenerPosition(ptr: *anyopaque, x: f32, y: f32, z: f32) void {
    const s = of(ptr);
    s.listener = .{ x, y, z };
    s.placeAll();
}

fn setListenerOrientation(ptr: *anyopaque, look_x: f32, look_y: f32, look_z: f32, up_x: f32, up_y: f32, up_z: f32) void {
    const s = of(ptr);
    s.look = .{ look_x, look_y, look_z };
    s.up = .{ up_x, up_y, up_z };
    s.placeAll();
}

fn cleanup(ptr: *anyopaque) void {
    const s = of(ptr);
    if (!instance_ready) return;
    instance_ready = false;
    for (s.voices) |voice| voice.track.deinit();
    for (s.decoded) |audio| if (audio) |a| a.deinit();
    s.device.deinit();
    mixer.quit();
}
