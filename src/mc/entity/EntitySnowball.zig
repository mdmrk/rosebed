const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityLiving = @import("EntityLiving.zig");

const EntitySnowball = @This();

pub const Base = Entity;

// TODO(port: entities-thrown)
base: Entity = .{},

pub fn init(_: *World, _: *EntityLiving) *EntitySnowball {
    @panic("TODO(port: entities-thrown)");
}
