const std = @import("std");

const java = @import("java");

const MovingObjectPosition = @import("MovingObjectPosition.zig");
const Vec3D = @import("Vec3D.zig");

const AxisAlignedBB = @This();

// Pooled boxes keep their identity: callers mutate them (setBounds, offset) and alias them.
var bounding_boxes: std.ArrayList(*AxisAlignedBB) = .empty;
var num_bounding_boxes_in_use: i32 = 0;

min_x: f64,
min_y: f64,
min_z: f64,
max_x: f64,
max_y: f64,
max_z: f64,

/// java: AxisAlignedBB.getBoundingBox(DDDDDD)LAxisAlignedBB;
/// java: AxisAlignedBB.<init>(DDDDDD)V
// A value: callers that need an identity (entity or block boxes) heap-allocate their own copy.
pub fn getBoundingBox(x0: f64, y0: f64, z0: f64, x1: f64, y1: f64, z1: f64) AxisAlignedBB {
    return .{ .min_x = x0, .min_y = y0, .min_z = z0, .max_x = x1, .max_y = y1, .max_z = z1 };
}

/// java: AxisAlignedBB.func_28196_a()V
pub fn clearPoolStorage() void {
    for (bounding_boxes.items) |box| std.heap.smp_allocator.destroy(box);
    bounding_boxes.clearRetainingCapacity();
    num_bounding_boxes_in_use = 0;
}

/// java: AxisAlignedBB.clearBoundingBoxPool()V
pub fn clearBoundingBoxPool() void {
    num_bounding_boxes_in_use = 0;
}

/// java: AxisAlignedBB.getBoundingBoxFromPool(DDDDDD)LAxisAlignedBB;
pub fn getBoundingBoxFromPool(x0: f64, y0: f64, z0: f64, x1: f64, y1: f64, z1: f64) *AxisAlignedBB {
    if (num_bounding_boxes_in_use >= bounding_boxes.items.len) {
        const box = std.heap.smp_allocator.create(AxisAlignedBB) catch @panic("out of memory");
        box.* = getBoundingBox(0.0, 0.0, 0.0, 0.0, 0.0, 0.0);
        bounding_boxes.append(std.heap.smp_allocator, box) catch @panic("out of memory");
    }
    const box = bounding_boxes.items[@intCast(num_bounding_boxes_in_use)];
    num_bounding_boxes_in_use +%= 1;
    return box.setBounds(x0, y0, z0, x1, y1, z1);
}

/// java: AxisAlignedBB.setBounds(DDDDDD)LAxisAlignedBB;
pub fn setBounds(self: *AxisAlignedBB, x0: f64, y0: f64, z0: f64, x1: f64, y1: f64, z1: f64) *AxisAlignedBB {
    self.min_x = x0;
    self.min_y = y0;
    self.min_z = z0;
    self.max_x = x1;
    self.max_y = y1;
    self.max_z = z1;
    return self;
}

/// java: AxisAlignedBB.addCoord(DDD)LAxisAlignedBB;
pub fn addCoord(self: *const AxisAlignedBB, x: f64, y: f64, z: f64) *AxisAlignedBB {
    var v7 = self.min_x;
    var v9 = self.min_y;
    var v11 = self.min_z;
    var v13 = self.max_x;
    var v15 = self.max_y;
    var v17 = self.max_z;
    if (x < 0.0) v7 += x;
    if (x > 0.0) v13 += x;
    if (y < 0.0) v9 += y;
    if (y > 0.0) v15 += y;
    if (z < 0.0) v11 += z;
    if (z > 0.0) v17 += z;
    return getBoundingBoxFromPool(v7, v9, v11, v13, v15, v17);
}

/// java: AxisAlignedBB.expand(DDD)LAxisAlignedBB;
pub fn expand(self: *const AxisAlignedBB, x: f64, y: f64, z: f64) *AxisAlignedBB {
    const v7 = self.min_x - x;
    const v9 = self.min_y - y;
    const v11 = self.min_z - z;
    const v13 = self.max_x + x;
    const v15 = self.max_y + y;
    const v17 = self.max_z + z;
    return getBoundingBoxFromPool(v7, v9, v11, v13, v15, v17);
}

/// java: AxisAlignedBB.getOffsetBoundingBox(DDD)LAxisAlignedBB;
pub fn getOffsetBoundingBox(self: *const AxisAlignedBB, x: f64, y: f64, z: f64) *AxisAlignedBB {
    return getBoundingBoxFromPool(self.min_x + x, self.min_y + y, self.min_z + z, self.max_x + x, self.max_y + y, self.max_z + z);
}

/// java: AxisAlignedBB.calculateXOffset(LAxisAlignedBB;D)D
pub fn calculateXOffset(self: *const AxisAlignedBB, other: *const AxisAlignedBB, offset_in: f64) f64 {
    var d = offset_in;
    if (!(other.max_y <= self.min_y) and !(other.min_y >= self.max_y)) {
        if (!(other.max_z <= self.min_z) and !(other.min_z >= self.max_z)) {
            if (d > 0.0 and other.max_x <= self.min_x) {
                const v4 = self.min_x - other.max_x;
                if (v4 < d) d = v4;
            }
            if (d < 0.0 and other.min_x >= self.max_x) {
                const v4 = self.max_x - other.min_x;
                if (v4 > d) d = v4;
            }
            return d;
        } else {
            return d;
        }
    } else {
        return d;
    }
}

/// java: AxisAlignedBB.calculateYOffset(LAxisAlignedBB;D)D
pub fn calculateYOffset(self: *const AxisAlignedBB, other: *const AxisAlignedBB, offset_in: f64) f64 {
    var d = offset_in;
    if (!(other.max_x <= self.min_x) and !(other.min_x >= self.max_x)) {
        if (!(other.max_z <= self.min_z) and !(other.min_z >= self.max_z)) {
            if (d > 0.0 and other.max_y <= self.min_y) {
                const v4 = self.min_y - other.max_y;
                if (v4 < d) d = v4;
            }
            if (d < 0.0 and other.min_y >= self.max_y) {
                const v4 = self.max_y - other.min_y;
                if (v4 > d) d = v4;
            }
            return d;
        } else {
            return d;
        }
    } else {
        return d;
    }
}

/// java: AxisAlignedBB.calculateZOffset(LAxisAlignedBB;D)D
pub fn calculateZOffset(self: *const AxisAlignedBB, other: *const AxisAlignedBB, offset_in: f64) f64 {
    var d = offset_in;
    if (!(other.max_x <= self.min_x) and !(other.min_x >= self.max_x)) {
        if (!(other.max_y <= self.min_y) and !(other.min_y >= self.max_y)) {
            if (d > 0.0 and other.max_z <= self.min_z) {
                const v4 = self.min_z - other.max_z;
                if (v4 < d) d = v4;
            }
            if (d < 0.0 and other.min_z >= self.max_z) {
                const v4 = self.max_z - other.min_z;
                if (v4 > d) d = v4;
            }
            return d;
        } else {
            return d;
        }
    } else {
        return d;
    }
}

/// java: AxisAlignedBB.intersectsWith(LAxisAlignedBB;)Z
pub fn intersectsWith(self: *const AxisAlignedBB, other: *const AxisAlignedBB) bool {
    return if (!(other.max_x <= self.min_x) and !(other.min_x >= self.max_x))
        (if (!(other.max_y <= self.min_y) and !(other.min_y >= self.max_y))
            !(other.max_z <= self.min_z) and !(other.min_z >= self.max_z)
        else
            false)
    else
        false;
}

/// java: AxisAlignedBB.offset(DDD)LAxisAlignedBB;
pub fn offset(self: *AxisAlignedBB, x: f64, y: f64, z: f64) *AxisAlignedBB {
    self.min_x += x;
    self.min_y += y;
    self.min_z += z;
    self.max_x += x;
    self.max_y += y;
    self.max_z += z;
    return self;
}

/// java: AxisAlignedBB.isVecInside(LVec3D;)Z
pub fn isVecInside(self: *const AxisAlignedBB, v: Vec3D) bool {
    return if (!(v.x_coord <= self.min_x) and !(v.x_coord >= self.max_x))
        (if (!(v.y_coord <= self.min_y) and !(v.y_coord >= self.max_y))
            !(v.z_coord <= self.min_z) and !(v.z_coord >= self.max_z)
        else
            false)
    else
        false;
}

/// java: AxisAlignedBB.getAverageEdgeLength()D
pub fn getAverageEdgeLength(self: *const AxisAlignedBB) f64 {
    const v1 = self.max_x - self.min_x;
    const v3 = self.max_y - self.min_y;
    const v5 = self.max_z - self.min_z;
    return (v1 + v3 + v5) / 3.0;
}

/// java: AxisAlignedBB.func_28195_e(DDD)LAxisAlignedBB;
pub fn getInsetBoundingBox(self: *const AxisAlignedBB, x: f64, y: f64, z: f64) *AxisAlignedBB {
    const v7 = self.min_x + x;
    const v9 = self.min_y + y;
    const v11 = self.min_z + z;
    const v13 = self.max_x - x;
    const v15 = self.max_y - y;
    const v17 = self.max_z - z;
    return getBoundingBoxFromPool(v7, v9, v11, v13, v15, v17);
}

/// java: AxisAlignedBB.copy()LAxisAlignedBB;
pub fn copy(self: *const AxisAlignedBB) *AxisAlignedBB {
    return getBoundingBoxFromPool(self.min_x, self.min_y, self.min_z, self.max_x, self.max_y, self.max_z);
}

/// java: AxisAlignedBB.func_1169_a(LVec3D;LVec3D;)LMovingObjectPosition;
pub fn calculateIntercept(self: *const AxisAlignedBB, from: Vec3D, to: Vec3D) ?MovingObjectPosition {
    var v3 = from.getIntermediateWithXValue(to, self.min_x);
    var v4 = from.getIntermediateWithXValue(to, self.max_x);
    var v5 = from.getIntermediateWithYValue(to, self.min_y);
    var v6 = from.getIntermediateWithYValue(to, self.max_y);
    var v7 = from.getIntermediateWithZValue(to, self.min_z);
    var v8 = from.getIntermediateWithZValue(to, self.max_z);
    if (!self.isVecInYZ(v3)) v3 = null;
    if (!self.isVecInYZ(v4)) v4 = null;
    if (!self.isVecInXZ(v5)) v5 = null;
    if (!self.isVecInXZ(v6)) v6 = null;
    if (!self.isVecInXY(v7)) v7 = null;
    if (!self.isVecInXY(v8)) v8 = null;

    // The Java compares references (var9 == var3, ...). Each candidate is a distinct object, so
    // the index of the winner stands in for the identity: x-min, x-max, y-min, y-max, z-min, z-max.
    const candidates = [6]?Vec3D{ v3, v4, v5, v6, v7, v8 };
    const sides = [6]i32{ 4, 5, 0, 1, 2, 3 };
    var v9: ?Vec3D = null;
    var winner: usize = 0;
    for (candidates, 0..) |candidate, k| {
        if (candidate != null and (v9 == null or from.squareDistanceTo(candidate.?) < from.squareDistanceTo(v9.?))) {
            v9 = candidate;
            winner = k;
        }
    }

    if (v9 == null) {
        return null;
    } else {
        return MovingObjectPosition.initTile(0, 0, 0, sides[winner], v9.?);
    }
}

/// java: AxisAlignedBB.isVecInYZ(LVec3D;)Z
fn isVecInYZ(self: *const AxisAlignedBB, v: ?Vec3D) bool {
    const p = v orelse return false;
    return p.y_coord >= self.min_y and p.y_coord <= self.max_y and p.z_coord >= self.min_z and p.z_coord <= self.max_z;
}

/// java: AxisAlignedBB.isVecInXZ(LVec3D;)Z
fn isVecInXZ(self: *const AxisAlignedBB, v: ?Vec3D) bool {
    const p = v orelse return false;
    return p.x_coord >= self.min_x and p.x_coord <= self.max_x and p.z_coord >= self.min_z and p.z_coord <= self.max_z;
}

/// java: AxisAlignedBB.isVecInXY(LVec3D;)Z
fn isVecInXY(self: *const AxisAlignedBB, v: ?Vec3D) bool {
    const p = v orelse return false;
    return p.x_coord >= self.min_x and p.x_coord <= self.max_x and p.y_coord >= self.min_y and p.y_coord <= self.max_y;
}

/// java: AxisAlignedBB.setBB(LAxisAlignedBB;)V
pub fn setBB(self: *AxisAlignedBB, other: *const AxisAlignedBB) void {
    self.min_x = other.min_x;
    self.min_y = other.min_y;
    self.min_z = other.min_z;
    self.max_x = other.max_x;
    self.max_y = other.max_y;
    self.max_z = other.max_z;
}

/// java: AxisAlignedBB.toString()Ljava/lang/String;
pub fn toString(self: *const AxisAlignedBB, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(gpa);
    const parts = .{ self.min_x, self.min_y, self.min_z, self.max_x, self.max_y, self.max_z };
    const texts = .{ "box[", ", ", ", ", " -> ", ", ", ", " };
    inline for (parts, texts) |value, text| {
        const digits = try java.FloatingDecimal.toString(gpa, value);
        defer gpa.free(digits);
        try out.print(gpa, "{s}{s}", .{ text, digits });
    }
    try out.append(gpa, ']');
    return out.toOwnedSlice(gpa);
}
