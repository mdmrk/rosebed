const std = @import("std");

const java = @import("java");

const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");

const EntityTNTPrimed = @This();

pub const Base = Entity;

// TODO(port: EntityTNTPrimed): only what BlockTNT needs so far (no motion).
base: Entity,
fuse: i32,

pub fn create(_: *World, x: f64, y: f64, z: f64) *EntityTNTPrimed {
    const self = std.heap.smp_allocator.create(EntityTNTPrimed) catch @panic("OOM");
    self.* = .{ .base = .{ .kind = .tnt_primed, .pos_x = x, .pos_y = y, .pos_z = z }, .fuse = 80 };
    // The Math.random() draw of the constructor (direction of the initial motion).
    _ = java.Math.random();
    return self;
}
