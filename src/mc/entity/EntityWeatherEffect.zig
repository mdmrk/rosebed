const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");

const EntityWeatherEffect = @This();

pub const Base = Entity;

base: Entity,

/// java: EntityWeatherEffect.<init>(LWorld;)V
pub fn init(self: *EntityWeatherEffect, kind: Entity.Kind, world: ?*World) void {
    Entity.init(&self.base, kind, world);
}
