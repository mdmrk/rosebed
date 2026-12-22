const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");

const EntityPainting = @This();

pub const Base = Entity;

// TODO(port: EntityPainting)
base: Entity = .{},

pub fn init(_: *World, _: i32, _: i32, _: i32, _: i32) *EntityPainting {
    @panic("TODO(port: EntityPainting)");
}

pub fn func_410_i(_: *EntityPainting) bool {
    @panic("TODO(port: EntityPainting)");
}
