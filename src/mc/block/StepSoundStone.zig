const StepSound = @import("StepSound.zig");

const StepSoundStone = @This();

pub const Base = StepSound;

base: StepSound,

/// java: StepSoundStone.<init>(Ljava/lang/String;FF)V
pub fn init(name: []const u8, volume: f32, pitch: f32) StepSoundStone {
    return .{ .base = .init(.stone, name, volume, pitch) };
}

/// java: StepSoundStone.stepSoundDir()Ljava/lang/String; (client only)
pub fn stepSoundDir(_: *StepSoundStone, _: *[StepSound.dir_buf_len]u8) []const u8 {
    return "random.glass";
}
