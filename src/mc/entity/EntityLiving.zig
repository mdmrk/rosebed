const Entity = @import("Entity.zig");

const EntityLiving = @This();

pub const Base = Entity;

// TODO(port: EntityLiving)
base: Entity = .{},

pub fn getCanSpawnHere(_: *EntityLiving) bool {
    @panic("TODO(port: EntityLiving)");
}

pub fn spawnExplosionParticle(_: *EntityLiving) void {
    @panic("TODO(port: EntityLiving)");
}
