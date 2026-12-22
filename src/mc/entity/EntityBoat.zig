const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");

const EntityBoat = @This();

pub const Base = Entity;

// TODO(port: entities-objects)
base: Entity = .{},

pub fn init(_: *World, _: f64, _: f64, _: f64) *EntityBoat {
    @panic("TODO(port: entities-objects)");
}
