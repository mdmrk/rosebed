const std = @import("std");

const java = @import("java");
const int = java.int;

const MathHelper = @import("../util/MathHelper.zig");

const PathPoint = @This();

x_coord: i32,
y_coord: i32,
z_coord: i32,
hash: i32,
index: i32 = -1,
total_path_distance: f32 = 0,
distance_to_next: f32 = 0,
distance_to_target: f32 = 0,
previous: ?*PathPoint = null,
is_first: bool = false,

/// java: PathPoint.<init>(III)V
pub fn init(x: i32, y: i32, z: i32) PathPoint {
    return .{ .x_coord = x, .y_coord = y, .z_coord = z, .hash = func_22329_a(x, y, z) };
}

/// java: PathPoint.func_22329_a(III)I
pub fn func_22329_a(x: i32, y: i32, z: i32) i32 {
    const x_sign: i32 = if (x < 0) std.math.minInt(i32) else 0;
    const z_sign: i32 = if (z < 0) 32768 else 0;
    return (y & 255) | int.ishl(x & 32767, 8) | int.ishl(z & 32767, 24) | x_sign | z_sign;
}

/// java: PathPoint.distanceTo(LPathPoint;)F
pub fn distanceTo(self: *const PathPoint, other: *const PathPoint) f32 {
    const dx: f32 = @floatFromInt(other.x_coord -% self.x_coord);
    const dy: f32 = @floatFromInt(other.y_coord -% self.y_coord);
    const dz: f32 = @floatFromInt(other.z_coord -% self.z_coord);
    return MathHelper.sqrtFloat(dx * dx + dy * dy + dz * dz);
}

/// java: PathPoint.equals(Ljava/lang/Object;)Z
pub fn equals(self: *const PathPoint, other: *const PathPoint) bool {
    return self.hash == other.hash and self.x_coord == other.x_coord and self.y_coord == other.y_coord and self.z_coord == other.z_coord;
}

/// java: PathPoint.hashCode()I
pub fn hashCode(self: *const PathPoint) i32 {
    return self.hash;
}

/// java: PathPoint.isAssigned()Z
pub fn isAssigned(self: *const PathPoint) bool {
    return self.index >= 0;
}

/// java: PathPoint.toString()Ljava/lang/String;
pub fn toString(self: *const PathPoint, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    return std.fmt.allocPrint(gpa, "{d}, {d}, {d}", .{ self.x_coord, self.y_coord, self.z_coord });
}
