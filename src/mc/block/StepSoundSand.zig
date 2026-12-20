const StepSound = @import("StepSound.zig");

const StepSoundSand = @This();

pub const Base = StepSound;

base: StepSound,

/// java: StepSoundSand.<init>(Ljava/lang/String;FF)V
pub fn init(name: []const u8, volume: f32, pitch: f32) StepSoundSand {
    return .{ .base = .init(.sand, name, volume, pitch) };
}

/// java: StepSoundSand.stepSoundDir()Ljava/lang/String; (client only)
pub fn stepSoundDir(_: *StepSoundSand, _: *[StepSound.dir_buf_len]u8) []const u8 {
    return "step.gravel";
}
