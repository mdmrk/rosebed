const std = @import("std");

const StepSoundSand = @import("StepSoundSand.zig");
const StepSoundStone = @import("StepSoundStone.zig");

const StepSound = @This();

pub const Kind = enum {
    plain,
    sand,
    stone,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => StepSound,
            .sand => StepSoundSand,
            .stone => StepSoundStone,
        };
    }
};

pub const dir_buf_len = 64;

kind: Kind,
name: []const u8, // java: field_1678_a (client), field_1029_a (server)
volume: f32, // java: field_1677_b (client), field_1028_b (server)
pitch: f32, // java: field_1679_c (client), field_1030_c (server)

/// java: StepSound.<init>(Ljava/lang/String;FF)V
pub fn init(kind: Kind, name: []const u8, volume: f32, pitch: f32) StepSound {
    return .{ .kind = kind, .name = name, .volume = volume, .pitch = pitch };
}

/// java: StepSound.getVolume()F
pub fn getVolume(self: *StepSound) f32 {
    return self.volume;
}

/// java: StepSound.getPitch()F
pub fn getPitch(self: *StepSound) f32 {
    return self.pitch;
}

// "step." + name is built in the caller's buffer instead of a new String.
/// java: StepSound.stepSoundDir()Ljava/lang/String; (client only)
pub fn stepSoundDir(self: *StepSound, buf: *[dir_buf_len]u8) []const u8 {
    return std.fmt.bufPrint(buf, "step.{s}", .{self.name}) catch unreachable;
}

/// java: StepSound.func_1145_d()Ljava/lang/String; (client)
/// java: StepSound.func_737_c()Ljava/lang/String; (server)
pub fn placeSoundDir(self: *StepSound, buf: *[dir_buf_len]u8) []const u8 {
    return std.fmt.bufPrint(buf, "step.{s}", .{self.name}) catch unreachable;
}
