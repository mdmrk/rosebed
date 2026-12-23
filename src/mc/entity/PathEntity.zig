const std = @import("std");

const java = @import("java");

const Vec3D = @import("../util/Vec3D.zig");
const Entity = @import("Entity.zig");
const PathPoint = @import("PathPoint.zig");

const PathEntity = @This();

gpa: std.mem.Allocator,
// Copies: the path outlives the finder that owns the originals, and only coordinates are read.
points: []PathPoint,
path_length: i32,
path_index: i32 = 0,

/// java: PathEntity.<init>([LPathPoint;)V
pub fn create(gpa: std.mem.Allocator, points: []const *PathPoint) !*PathEntity {
    const copies = try gpa.alloc(PathPoint, points.len);
    errdefer gpa.free(copies);
    for (copies, points) |*copy, point| {
        copy.* = point.*;
        copy.previous = null;
    }
    const self = try gpa.create(PathEntity);
    self.* = .{ .gpa = gpa, .points = copies, .path_length = @intCast(points.len) };
    return self;
}

pub fn destroy(self: *PathEntity) void {
    const gpa = self.gpa;
    gpa.free(self.points);
    gpa.destroy(self);
}

/// java: PathEntity.incrementPathIndex()V
pub fn incrementPathIndex(self: *PathEntity) void {
    self.path_index +%= 1;
}

/// java: PathEntity.isFinished()Z
pub fn isFinished(self: *const PathEntity) bool {
    return self.path_index >= @as(i32, @intCast(self.points.len));
}

/// java: PathEntity.func_22328_c()LPathPoint;
pub fn func_22328_c(self: *const PathEntity) ?*const PathPoint {
    return if (self.path_length > 0) &self.points[@intCast(self.path_length - 1)] else null;
}

/// java: PathEntity.getPosition(LEntity;)LVec3D;
pub fn getPosition(self: *const PathEntity, entity: *const Entity) Vec3D {
    const point = &self.points[@intCast(self.path_index)];
    const half = @as(f64, @floatFromInt(java.int.f2i(entity.width + 1.0))) * 0.5;
    const x = @as(f64, @floatFromInt(point.x_coord)) + half;
    const y: f64 = @floatFromInt(point.y_coord);
    const z = @as(f64, @floatFromInt(point.z_coord)) + half;
    return Vec3D.createVector(x, y, z);
}
