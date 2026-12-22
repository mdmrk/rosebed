const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityLiving = @import("EntityLiving.zig");

const EntityEgg = @This();

pub const Base = Entity;

// TODO(port: EntityEgg)
base: Entity = .{},

pub fn init(_: *World, _: *EntityLiving) *EntityEgg {
    @panic("TODO(port: EntityEgg)");
}
