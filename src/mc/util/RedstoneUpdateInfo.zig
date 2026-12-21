const RedstoneUpdateInfo = @This();

x: i32,
y: i32,
z: i32,
update_time: i64,

/// java: RedstoneUpdateInfo.<init>(IIIJ)V
pub fn init(x: i32, y: i32, z: i32, update_time: i64) RedstoneUpdateInfo {
    return .{ .x = x, .y = y, .z = z, .update_time = update_time };
}
