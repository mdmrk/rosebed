const java = @import("java");
const int = java.int;

const Tessellator = @import("../client/Tessellator.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityFX = @import("EntityFX.zig");

const EntityFlameFX = @This();

pub const Base = EntityFX;

base: EntityFX,
field_672_a: f32 = 0,

/// java: EntityFlameFX.<init>(LWorld;DDDDDD)V
pub fn init(world: *World, x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64) *EntityFlameFX {
    const self = world.gpa.create(EntityFlameFX) catch @panic("OOM");
    self.* = .{ .base = undefined };
    EntityFX.construct(&self.base, .flame_fx, world, x, y, z, vx, vy, vz);
    const e = &self.base.base;
    e.motion_x = e.motion_x * @as(f32, 0.01) + vx;
    e.motion_y = e.motion_y * @as(f32, 0.01) + vy;
    e.motion_z = e.motion_z * @as(f32, 0.01) + vz;
    // Java computes a jittered position here and drops it; the draws remain.
    for (0..6) |_| _ = e.rand.nextFloat();
    self.field_672_a = self.base.particle_scale;
    self.base.particle_blue = 1.0;
    self.base.particle_green = 1.0;
    self.base.particle_red = 1.0;
    self.base.particle_max_age = int.d2i(8.0 / (java.Math.random() * 0.8 + 0.2)) +% 4;
    e.no_clip = true;
    self.base.particle_texture_index = 48;
    return self;
}

/// java: EntityFlameFX.renderParticle(LTessellator;FFFFFF)V
pub fn renderParticle(self: *EntityFlameFX, t: *Tessellator, partial: f32, rx: f32, rxz: f32, rz: f32, ryz: f32, rxy: f32) void {
    const f = (@as(f32, @floatFromInt(self.base.particle_age)) + partial) / @as(f32, @floatFromInt(self.base.particle_max_age));
    self.base.particle_scale = self.field_672_a * (1.0 - f * f * 0.5);
    EntityFX.renderParticle(&self.base, t, partial, rx, rxz, rz, ryz, rxy);
}

/// java: EntityFlameFX.getEntityBrightness(F)F
pub fn getEntityBrightness(self: *EntityFlameFX, partial: f32) f32 {
    var f = (@as(f32, @floatFromInt(self.base.particle_age)) + partial) / @as(f32, @floatFromInt(self.base.particle_max_age));
    if (f < 0.0) {
        f = 0.0;
    }

    if (f > 1.0) {
        f = 1.0;
    }

    const light = Entity.getEntityBrightness(&self.base.base, partial);
    return light * f + (1.0 - f);
}

/// java: EntityFlameFX.onUpdate()V
pub fn onUpdate(self: *EntityFlameFX) void {
    const e = &self.base.base;
    e.prev_pos_x = e.pos_x;
    e.prev_pos_y = e.pos_y;
    e.prev_pos_z = e.pos_z;
    const age = self.base.particle_age;
    self.base.particle_age = age +% 1;
    if (age >= self.base.particle_max_age) {
        e.setEntityDead();
    }

    e.moveEntity(e.motion_x, e.motion_y, e.motion_z);
    e.motion_x *= @as(f32, 0.96);
    e.motion_y *= @as(f32, 0.96);
    e.motion_z *= @as(f32, 0.96);
    if (e.on_ground) {
        e.motion_x *= @as(f32, 0.7);
        e.motion_z *= @as(f32, 0.7);
    }
}
