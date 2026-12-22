const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityPlayer = @import("EntityPlayer.zig");

const EntityFish = @This();

pub const Base = Entity;

// TODO(port: EntityFish)
base: Entity = .{},

pub fn init(_: *World, _: *EntityPlayer) *EntityFish {
    @panic("TODO(port: EntityFish)");
}

pub fn catchFish(_: *EntityFish) i32 {
    @panic("TODO(port: EntityFish)");
}
