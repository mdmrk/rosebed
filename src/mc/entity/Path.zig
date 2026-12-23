const std = @import("std");

const PathPoint = @import("PathPoint.zig");

const Path = @This();

path_points: []?*PathPoint,
count: i32 = 0,

/// java: Path.<init>()V
pub fn init(gpa: std.mem.Allocator) !Path {
    const points = try gpa.alloc(?*PathPoint, 1024);
    @memset(points, null);
    return .{ .path_points = points };
}

pub fn deinit(self: *Path, gpa: std.mem.Allocator) void {
    gpa.free(self.path_points);
}

fn at(self: *const Path, i: i32) *PathPoint {
    return self.path_points[@intCast(i)].?;
}

fn set(self: *Path, i: i32, point: ?*PathPoint) void {
    self.path_points[@intCast(i)] = point;
}

/// java: Path.addPoint(LPathPoint;)LPathPoint;
pub fn addPoint(self: *Path, gpa: std.mem.Allocator, point: *PathPoint) !*PathPoint {
    if (point.index >= 0) @panic("OW KNOWS!");
    if (self.count == @as(i32, @intCast(self.path_points.len))) {
        const next = try gpa.alloc(?*PathPoint, @intCast(self.count << 1));
        @memset(next, null);
        @memcpy(next[0..self.path_points.len], self.path_points);
        gpa.free(self.path_points);
        self.path_points = next;
    }
    self.set(self.count, point);
    point.index = self.count;
    const i = self.count;
    self.count += 1;
    self.sortBack(i);
    return point;
}

/// java: Path.clearPath()V
pub fn clearPath(self: *Path) void {
    self.count = 0;
}

/// java: Path.dequeue()LPathPoint;
pub fn dequeue(self: *Path) *PathPoint {
    const first = self.at(0);
    self.count -= 1;
    self.set(0, self.path_points[@intCast(self.count)]);
    self.set(self.count, null);
    if (self.count > 0) self.sortForward(0);
    first.index = -1;
    return first;
}

/// java: Path.changeDistance(LPathPoint;F)V
pub fn changeDistance(self: *Path, point: *PathPoint, distance: f32) void {
    const old = point.distance_to_target;
    point.distance_to_target = distance;
    if (distance < old) {
        self.sortBack(point.index);
    } else {
        self.sortForward(point.index);
    }
}

/// java: Path.sortBack(I)V
fn sortBack(self: *Path, index: i32) void {
    var i = index;
    const point = self.at(i);
    const distance = point.distance_to_target;
    while (i > 0) {
        const parent_index = (i - 1) >> 1;
        const parent = self.at(parent_index);
        if (!(distance < parent.distance_to_target)) break;
        self.set(i, parent);
        parent.index = i;
        i = parent_index;
    }
    self.set(i, point);
    point.index = i;
}

/// java: Path.sortForward(I)V
fn sortForward(self: *Path, index: i32) void {
    var i = index;
    const point = self.at(i);
    const distance = point.distance_to_target;
    while (true) {
        const left_index = 1 + (i << 1);
        const right_index = left_index + 1;
        if (left_index >= self.count) break;

        const left = self.at(left_index);
        const left_distance = left.distance_to_target;
        var right: ?*PathPoint = null;
        var right_distance = std.math.inf(f32);
        if (right_index < self.count) {
            right = self.at(right_index);
            right_distance = right.?.distance_to_target;
        }

        if (left_distance < right_distance) {
            if (!(left_distance < distance)) break;
            self.set(i, left);
            left.index = i;
            i = left_index;
        } else {
            if (!(right_distance < distance)) break;
            self.set(i, right);
            right.?.index = i;
            i = right_index;
        }
    }
    self.set(i, point);
    point.index = i;
}

/// java: Path.isPathEmpty()Z
pub fn isPathEmpty(self: *const Path) bool {
    return self.count == 0;
}
