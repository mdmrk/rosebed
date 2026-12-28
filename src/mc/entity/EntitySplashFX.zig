const java = @import("java");
const oop = java.oop;

const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityRainFX = @import("EntityRainFX.zig");

const EntitySplashFX = @This();

pub const Base = EntityRainFX;

base: EntityRainFX,

/// java: EntitySplashFX.<init>(LWorld;DDDDDD)V
pub fn init(world: *World, x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64) *EntitySplashFX {
    const self = world.gpa.create(EntitySplashFX) catch @panic("OOM");
    self.* = .{ .base = undefined };
    EntityRainFX.construct(&self.base, .splash_fx, world, x, y, z);
    const e = oop.cast(Entity, self);
    self.base.base.particle_gravity = 0.04;
    self.base.base.particle_texture_index +%= 1;
    if (vy == 0.0 and (vx != 0.0 or vz != 0.0)) {
        e.motion_x = vx;
        e.motion_y = vy + 0.1;
        e.motion_z = vz;
    }

    return self;
}
