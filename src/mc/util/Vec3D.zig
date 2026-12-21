const std = @import("std");

const java = @import("java");

const MathHelper = @import("MathHelper.zig");

const Vec3D = @This();

x_coord: f64,
y_coord: f64,
z_coord: f64,

/// java: Vec3D.createVectorHelper(DDD)LVec3D;
pub fn createVectorHelper(x: f64, y: f64, z: f64) Vec3D {
    return init(x, y, z);
}

/// java: Vec3D.func_28215_a()V
pub fn clearPool() void {
    // Vec3D is a value here (PORTING.md §3.7); the pool only recycled storage.
}

/// java: Vec3D.initialize()V
pub fn initialize() void {}

/// java: Vec3D.createVector(DDD)LVec3D;
/// java: Vec3D.setComponents(DDD)LVec3D; (inlined)
pub fn createVector(x: f64, y: f64, z: f64) Vec3D {
    // Kept: pooled vectors skip the constructor, so unlike createVectorHelper they keep -0.0.
    return .{ .x_coord = x, .y_coord = y, .z_coord = z };
}

/// java: Vec3D.<init>(DDD)V
fn init(x_in: f64, y_in: f64, z_in: f64) Vec3D {
    var x = x_in;
    var y = y_in;
    var z = z_in;
    if (x == -0.0) x = 0.0;
    if (y == -0.0) y = 0.0;
    if (z == -0.0) z = 0.0;
    return .{ .x_coord = x, .y_coord = y, .z_coord = z };
}

/// java: Vec3D.subtract(LVec3D;)LVec3D;
pub fn subtract(self: Vec3D, other: Vec3D) Vec3D {
    return createVector(other.x_coord - self.x_coord, other.y_coord - self.y_coord, other.z_coord - self.z_coord);
}

/// java: Vec3D.normalize()LVec3D;
pub fn normalize(self: Vec3D) Vec3D {
    const length: f64 = MathHelper.sqrtDouble(self.x_coord * self.x_coord + self.y_coord * self.y_coord + self.z_coord * self.z_coord);
    return if (length < 1.0e-4) createVector(0.0, 0.0, 0.0) else createVector(self.x_coord / length, self.y_coord / length, self.z_coord / length);
}

/// java: Vec3D.crossProduct(LVec3D;)LVec3D;
pub fn crossProduct(self: Vec3D, other: Vec3D) Vec3D {
    return createVector(
        self.y_coord * other.z_coord - self.z_coord * other.y_coord,
        self.z_coord * other.x_coord - self.x_coord * other.z_coord,
        self.x_coord * other.y_coord - self.y_coord * other.x_coord,
    );
}

/// java: Vec3D.addVector(DDD)LVec3D;
pub fn addVector(self: Vec3D, x: f64, y: f64, z: f64) Vec3D {
    return createVector(self.x_coord + x, self.y_coord + y, self.z_coord + z);
}

/// java: Vec3D.distanceTo(LVec3D;)D
pub fn distanceTo(self: Vec3D, other: Vec3D) f64 {
    const dx = other.x_coord - self.x_coord;
    const dy = other.y_coord - self.y_coord;
    const dz = other.z_coord - self.z_coord;
    return MathHelper.sqrtDouble(dx * dx + dy * dy + dz * dz);
}

/// java: Vec3D.squareDistanceTo(LVec3D;)D
pub fn squareDistanceTo(self: Vec3D, other: Vec3D) f64 {
    const dx = other.x_coord - self.x_coord;
    const dy = other.y_coord - self.y_coord;
    const dz = other.z_coord - self.z_coord;
    return dx * dx + dy * dy + dz * dz;
}

/// java: Vec3D.squareDistanceTo(DDD)D
pub fn squareDistanceToPoint(self: Vec3D, x: f64, y: f64, z: f64) f64 {
    const dx = x - self.x_coord;
    const dy = y - self.y_coord;
    const dz = z - self.z_coord;
    return dx * dx + dy * dy + dz * dz;
}

/// java: Vec3D.lengthVector()D
pub fn lengthVector(self: Vec3D) f64 {
    return MathHelper.sqrtDouble(self.x_coord * self.x_coord + self.y_coord * self.y_coord + self.z_coord * self.z_coord);
}

const min_step: f64 = @as(f32, 1.0e-7);

/// java: Vec3D.getIntermediateWithXValue(LVec3D;D)LVec3D;
pub fn getIntermediateWithXValue(self: Vec3D, other: Vec3D, x: f64) ?Vec3D {
    const dx = other.x_coord - self.x_coord;
    const dy = other.y_coord - self.y_coord;
    const dz = other.z_coord - self.z_coord;
    if (dx * dx < min_step) return null;
    const t = (x - self.x_coord) / dx;
    if (t < 0.0 or t > 1.0) return null;
    return createVector(self.x_coord + dx * t, self.y_coord + dy * t, self.z_coord + dz * t);
}

/// java: Vec3D.getIntermediateWithYValue(LVec3D;D)LVec3D;
pub fn getIntermediateWithYValue(self: Vec3D, other: Vec3D, y: f64) ?Vec3D {
    const dx = other.x_coord - self.x_coord;
    const dy = other.y_coord - self.y_coord;
    const dz = other.z_coord - self.z_coord;
    if (dy * dy < min_step) return null;
    const t = (y - self.y_coord) / dy;
    if (t < 0.0 or t > 1.0) return null;
    return createVector(self.x_coord + dx * t, self.y_coord + dy * t, self.z_coord + dz * t);
}

/// java: Vec3D.getIntermediateWithZValue(LVec3D;D)LVec3D;
pub fn getIntermediateWithZValue(self: Vec3D, other: Vec3D, z: f64) ?Vec3D {
    const dx = other.x_coord - self.x_coord;
    const dy = other.y_coord - self.y_coord;
    const dz = other.z_coord - self.z_coord;
    if (dz * dz < min_step) return null;
    const t = (z - self.z_coord) / dz;
    if (t < 0.0 or t > 1.0) return null;
    return createVector(self.x_coord + dx * t, self.y_coord + dy * t, self.z_coord + dz * t);
}

/// java: Vec3D.rotateAroundX(F)V
pub fn rotateAroundX(self: *Vec3D, angle: f32) void {
    const c = MathHelper.cos(angle);
    const s = MathHelper.sin(angle);
    const x = self.x_coord;
    const y = self.y_coord * c + self.z_coord * s;
    const z = self.z_coord * c - self.y_coord * s;
    self.x_coord = x;
    self.y_coord = y;
    self.z_coord = z;
}

/// java: Vec3D.rotateAroundY(F)V
pub fn rotateAroundY(self: *Vec3D, angle: f32) void {
    const c = MathHelper.cos(angle);
    const s = MathHelper.sin(angle);
    const x = self.x_coord * c + self.z_coord * s;
    const y = self.y_coord;
    const z = self.z_coord * c - self.x_coord * s;
    self.x_coord = x;
    self.y_coord = y;
    self.z_coord = z;
}

/// java: Vec3D.toString()Ljava/lang/String;
pub fn toString(self: Vec3D, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(gpa);
    const parts = .{ self.x_coord, self.y_coord, self.z_coord };
    const texts = .{ "(", ", ", ", " };
    inline for (parts, texts) |value, text| {
        const digits = try java.FloatingDecimal.toString(gpa, value);
        defer gpa.free(digits);
        try out.print(gpa, "{s}{s}", .{ text, digits });
    }
    try out.append(gpa, ')');
    return out.toOwnedSlice(gpa);
}
