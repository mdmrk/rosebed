const ItemStack = @import("../item/ItemStack.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");

const EntityItem = @This();

pub const Base = Entity;

// TODO(port: EntityItem): only what Block.dropBlockAsItem_do reads so far.
base: Entity,
delay_before_can_pickup: i32 = 0,

pub fn create(_: *World, _: f64, _: f64, _: f64, _: ItemStack) *EntityItem {
    @panic("TODO(port: EntityItem)");
}
