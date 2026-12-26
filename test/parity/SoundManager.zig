const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Manager = mc.SoundManager;
const System = Manager.SoundSystem;

/// Checks each call on the sound system against the next record.
const Checker = struct {
    records: *fixture.Iterator,
    cov: *fixture.Coverage,
    bg_music: bool = false,
    streaming: bool = false,
    failed: bool = false,

    fn next(ptr: *anyopaque, method: []const u8) ?fixture.Record {
        const self: *Checker = @ptrCast(@alignCast(ptr));
        const r = self.records.next() orelse return self.fail(method);
        self.cov.handled(std.testing.allocator, &r) catch return self.fail(method);
        if (!r.is(method)) return self.fail(method);
        return r;
    }

    fn fail(self: *Checker, method: []const u8) ?fixture.Record {
        if (!self.failed) std.debug.print("unexpected call {s}\n", .{method});
        self.failed = true;
        return null;
    }

    fn check(ptr: *anyopaque, r: fixture.Record, comptime T: type, i: usize, actual: T) void {
        const self: *Checker = @ptrCast(@alignCast(ptr));
        const expected = r.arg(T, i);
        const ok = if (T == []const u8)
            std.mem.eql(u8, expected, actual)
        else if (T == f32)
            @as(u32, @bitCast(expected)) == @as(u32, @bitCast(actual)) or (std.math.isNan(actual) and std.math.isNan(expected))
        else
            expected == actual;
        if (!ok) {
            if (!self.failed) std.debug.print("argument {d} differs\n", .{i});
            self.failed = true;
        }
    }

    fn backgroundMusic(ptr: *anyopaque, name: []const u8, _: []const u8, identifier: []const u8, to_loop: bool) void {
        const r = next(ptr, "sys.backgroundMusic") orelse return;
        check(ptr, r, []const u8, 0, name);
        check(ptr, r, []const u8, 1, identifier);
        check(ptr, r, bool, 2, to_loop);
    }

    fn source(ptr: *anyopaque, method: []const u8, s: System.Source) void {
        const r = next(ptr, method) orelse return;
        check(ptr, r, bool, 0, s.priority);
        check(ptr, r, []const u8, 1, s.name);
        check(ptr, r, []const u8, 2, s.identifier);
        check(ptr, r, bool, 3, s.to_loop);
        check(ptr, r, f32, 4, s.x);
        check(ptr, r, f32, 5, s.y);
        check(ptr, r, f32, 6, s.z);
        check(ptr, r, i32, 7, s.att_model);
        check(ptr, r, f32, 8, s.dist_or_roll);
    }

    fn newSource(ptr: *anyopaque, s: System.Source) void {
        source(ptr, "sys.newSource", s);
    }

    fn newStreamingSource(ptr: *anyopaque, s: System.Source) void {
        source(ptr, "sys.newStreamingSource", s);
    }

    fn named(ptr: *anyopaque, method: []const u8, name: []const u8) void {
        const r = next(ptr, method) orelse return;
        check(ptr, r, []const u8, 0, name);
    }

    fn play(ptr: *anyopaque, name: []const u8) void {
        named(ptr, "sys.play", name);
    }

    fn stop(ptr: *anyopaque, name: []const u8) void {
        named(ptr, "sys.stop", name);
    }

    fn playing(ptr: *anyopaque, name: []const u8) bool {
        const self: *Checker = @ptrCast(@alignCast(ptr));
        return if (std.mem.eql(u8, name, "BgMusic")) self.bg_music else self.streaming;
    }

    fn value(ptr: *anyopaque, method: []const u8, name: []const u8, v: f32) void {
        const r = next(ptr, method) orelse return;
        check(ptr, r, []const u8, 0, name);
        check(ptr, r, f32, 1, v);
    }

    fn setVolume(ptr: *anyopaque, name: []const u8, v: f32) void {
        value(ptr, "sys.setVolume", name, v);
    }

    fn setPitch(ptr: *anyopaque, name: []const u8, v: f32) void {
        value(ptr, "sys.setPitch", name, v);
    }

    fn setListenerPosition(ptr: *anyopaque, x: f32, y: f32, z: f32) void {
        const r = next(ptr, "sys.setListenerPosition") orelse return;
        for ([_]f32{ x, y, z }, 0..) |v, i| check(ptr, r, f32, i, v);
    }

    fn setListenerOrientation(ptr: *anyopaque, a: f32, b: f32, c: f32, d: f32, e: f32, f: f32) void {
        const r = next(ptr, "sys.setListenerOrientation") orelse return;
        for ([_]f32{ a, b, c, d, e, f }, 0..) |v, i| check(ptr, r, f32, i, v);
    }

    fn cleanup(ptr: *anyopaque) void {
        _ = next(ptr, "sys.cleanup");
    }

    const vtable: System.VTable = .{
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
    };
};

fn entryName(entry: ?*mc.SoundPoolEntry) []const u8 {
    return if (entry) |e| e.sound_name else "-";
}

test "sound pools and the calls on the sound system are those of b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/SoundManager.tsv"));
    var checker: Checker = .{ .records = &it, .cov = &cov };

    Manager.clinit();
    Manager.loaded = true;
    Manager.snd_system = .{ .ptr = &checker, .vtable = &Checker.vtable };
    defer {
        Manager.snd_system = null;
        Manager.loaded = false;
    }
    var options: mc.GameSettings = .{};
    var manager: Manager = .init(gpa);
    defer manager.deinit();
    manager.loadSoundSettings(&options);
    const pools = [_]*mc.SoundPool{ &manager.sound_pool_sounds, &manager.sound_pool_streaming, &manager.sound_pool_music };
    var pig: mc.EntityLiving = .{};

    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("seed")) {
            pools[@intCast(r.arg(i32, 0))].rand = .init(r.arg(i64, 1));
        } else if (r.is("music")) {
            manager.rand = .init(r.arg(i64, 0));
            manager.ticks_before_music = r.arg(i32, 1);
        } else if (r.is("add")) {
            const file = r.arg([]const u8, 0);
            if (r.arg(bool, 1)) try manager.addSound(file, file);
            try manager.addStreaming(file, file);
            try manager.addMusic(r.arg([]const u8, 2), file);
        } else if (r.is("counts")) {
            try r.expect(i32, 0, pools[0].number_of_sound_pool_entries);
            try r.expect(i32, 1, pools[1].number_of_sound_pool_entries);
        } else if (r.is("getRandomSoundFromSoundPool")) {
            const found = pools[@intCast(r.arg(i32, 0))].getRandomSoundFromSoundPool(r.arg([]const u8, 1));
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), entryName(found));
        } else if (r.is("getRandomSound")) {
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), entryName(pools[@intCast(r.arg(i32, 0))].getRandomSound()));
        } else if (r.is("volumes")) {
            options.sound_volume = r.arg(f32, 0);
            options.music_volume = r.arg(f32, 1);
        } else if (r.is("playing")) {
            checker.bg_music = r.arg(bool, 0);
            checker.streaming = r.arg(bool, 1);
        } else if (r.is("ticks")) {
            manager.ticks_before_music = r.arg(i32, 0);
        } else if (r.is("playRandomMusicIfReady")) {
            manager.playRandomMusicIfReady();
        } else if (r.is("ticksBeforeMusic")) {
            try r.expect(i32, 0, manager.ticks_before_music);
        } else if (r.is("playSound")) {
            manager.playSound(r.arg([]const u8, 0), r.arg(f32, 1), r.arg(f32, 2), r.arg(f32, 3), r.arg(f32, 4), r.arg(f32, 5));
        } else if (r.is("playSoundFX")) {
            manager.playSoundFX(r.arg([]const u8, 0), r.arg(f32, 1), r.arg(f32, 2));
        } else if (r.is("playStreaming")) {
            const name = r.arg([]const u8, 0);
            manager.playStreaming(if (std.mem.eql(u8, name, "-")) null else name, r.arg(f32, 1), r.arg(f32, 2), r.arg(f32, 3), r.arg(f32, 4), r.arg(f32, 5));
        } else if (r.is("onSoundOptionsChanged")) {
            try manager.onSoundOptionsChanged();
        } else if (r.is("func_338_a")) {
            const e = &pig.base;
            e.rotation_yaw = r.arg(f32, 2);
            e.prev_rotation_yaw = r.arg(f32, 3);
            e.pos_x = r.arg(f64, 4);
            e.pos_y = r.arg(f64, 5);
            e.pos_z = r.arg(f64, 6);
            e.prev_pos_x = r.arg(f64, 7);
            e.prev_pos_y = r.arg(f64, 8);
            e.prev_pos_z = r.arg(f64, 9);
            manager.setListener(if (r.arg(bool, 0)) null else &pig, r.arg(f32, 1));
        } else if (r.is("closeMinecraft")) {
            try manager.closeMinecraft();
        } else if (r.is("loadSoundSettings")) {
            // Without options: it fails, and is not tried again.
            Manager.loaded = r.arg(bool, 0);
            Manager.snd_system = null;
            manager.loadSoundSettings(null);
            try r.expect(bool, 0, Manager.loaded);
            try r.expect(bool, 1, Manager.snd_system != null);
        } else try cov.skip(gpa, &rec);
    }
    try std.testing.expect(!checker.failed);
    try cov.finish();
}
