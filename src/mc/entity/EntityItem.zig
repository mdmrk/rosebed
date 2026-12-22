const std = @import("std");

const java = @import("java");

const ItemStack = @import("../item/ItemStack.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");

const EntityItem = @This();

pub const Base = Entity;

// TODO(port: entities-objects): only what Block.dropBlockAsItem_do reads so far.
base: Entity,
item: ItemStack,
delay_before_can_pickup: i32 = 0,

pub fn create(_: *World, x: f64, y: f64, z: f64, stack: ItemStack) *EntityItem {
    const self = std.heap.smp_allocator.create(EntityItem) catch @panic("OOM");
    self.* = .{ .base = .{ .kind = .item, .pos_x = x, .pos_y = y, .pos_z = z }, .item = stack };
    // The four Math.random() draws of the constructor (hover phase, yaw, motion x and z).
    for (0..4) |_| _ = java.Math.random();
    return self;
}
