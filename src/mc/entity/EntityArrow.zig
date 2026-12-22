const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityLiving = @import("EntityLiving.zig");

const EntityArrow = @This();

pub const Base = Entity;

// TODO(port: entities-arrows)
base: Entity = .{},

pub fn init(_: *World, _: *EntityLiving) *EntityArrow {
    @panic("TODO(port: entities-arrows)");
}
