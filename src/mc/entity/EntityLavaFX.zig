const java = @import("java");
const int = java.int;

const Tessellator = @import("../client/Tessellator.zig");
const World = @import("../world/World.zig");
const EntityFX = @import("EntityFX.zig");

const EntityLavaFX = @This();

pub const Base = EntityFX;

base: EntityFX,
field_674_a: f32 = 0,

/// java: EntityLavaFX.<init>(LWorld;DDD)V
pub fn init(world: *World, x: f64, y: f64, z: f64) *EntityLavaFX {
    const self = world.gpa.create(EntityLavaFX) catch @panic("OOM");
    self.* = .{ .base = undefined };
    EntityFX.construct(&self.base, .lava_fx, world, x, y, z, 0.0, 0.0, 0.0);
    const e = &self.base.base;
    e.motion_x *= @as(f32, 0.8);
    e.motion_y *= @as(f32, 0.8);
    e.motion_z *= @as(f32, 0.8);
    e.motion_y = e.rand.nextFloat() * 0.4 + 0.05;
    self.base.particle_blue = 1.0;
    self.base.particle_green = 1.0;
    self.base.particle_red = 1.0;
    self.base.particle_scale *= e.rand.nextFloat() * 2.0 + 0.2;
    self.field_674_a = self.base.particle_scale;
    self.base.particle_max_age = int.d2i(16.0 / (java.Math.random() * 0.8 + 0.2));
    e.no_clip = false;
    self.base.particle_texture_index = 49;
    return self;
}

/// java: EntityLavaFX.getEntityBrightness(F)F
pub fn getEntityBrightness(_: *EntityLavaFX, _: f32) f32 {
    return 1.0;
}

/// java: EntityLavaFX.renderParticle(LTessellator;FFFFFF)V
pub fn renderParticle(self: *EntityLavaFX, t: *Tessellator, partial: f32, rx: f32, rxz: f32, rz: f32, ryz: f32, rxy: f32) void {
    const f = (@as(f32, @floatFromInt(self.base.particle_age)) + partial) / @as(f32, @floatFromInt(self.base.particle_max_age));
    self.base.particle_scale = self.field_674_a * (1.0 - f * f);
    EntityFX.renderParticle(&self.base, t, partial, rx, rxz, rz, ryz, rxy);
}

/// java: EntityLavaFX.onUpdate()V
pub fn onUpdate(self: *EntityLavaFX) void {
    const e = &self.base.base;
    e.prev_pos_x = e.pos_x;
    e.prev_pos_y = e.pos_y;
    e.prev_pos_z = e.pos_z;
    const age = self.base.particle_age;
    self.base.particle_age = age +% 1;
    if (age >= self.base.particle_max_age) {
        e.setEntityDead();
    }

    const f = @as(f32, @floatFromInt(self.base.particle_age)) / @as(f32, @floatFromInt(self.base.particle_max_age));
    if (e.rand.nextFloat() > f) {
        e.world_obj.?.spawnParticle("smoke", e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z);
    }

    e.motion_y -= 0.03;
    e.moveEntity(e.motion_x, e.motion_y, e.motion_z);
    e.motion_x *= @as(f32, 0.999);
    e.motion_y *= @as(f32, 0.999);
    e.motion_z *= @as(f32, 0.999);
    if (e.on_ground) {
        e.motion_x *= @as(f32, 0.7);
        e.motion_z *= @as(f32, 0.7);
    }
}
