const std = @import("std");

const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");

const EntityFallingSand = @This();

pub const Base = Entity;

// TODO(port: EntityFallingSand): only what BlockSand.tryToFall needs so far.
base: Entity,
block_id: i32,

pub fn create(_: *World, x: f64, y: f64, z: f64, block_id: i32) *EntityFallingSand {
    const self = std.heap.smp_allocator.create(EntityFallingSand) catch @panic("OOM");
    self.* = .{ .base = .{ .kind = .falling_sand, .pos_x = x, .pos_y = y, .pos_z = z }, .block_id = block_id };
    return self;
}
