const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");

const EntityMinecart = @This();

pub const Base = Entity;

// TODO(port: EntityMinecart)
base: Entity = .{},

pub fn init(_: *World, _: f64, _: f64, _: f64, _: i32) *EntityMinecart {
    @panic("TODO(port: EntityMinecart)");
}
