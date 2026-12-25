const java = @import("java");
const int = java.int;

const Tessellator = @import("../client/Tessellator.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityFX = @import("EntityFX.zig");

const EntityPortalFX = @This();

pub const Base = EntityFX;

base: EntityFX,
field_4083_a: f32 = 0,
field_4086_p: f64 = 0,
field_4085_q: f64 = 0,
field_4084_r: f64 = 0,

/// java: EntityPortalFX.<init>(LWorld;DDDDDD)V
pub fn init(world: *World, x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64) *EntityPortalFX {
    const self = world.gpa.create(EntityPortalFX) catch @panic("OOM");
    self.* = .{ .base = undefined };
    EntityFX.construct(&self.base, .portal_fx, world, x, y, z, vx, vy, vz);
    const e = &self.base.base;
    e.motion_x = vx;
    e.motion_y = vy;
    e.motion_z = vz;
    e.pos_x = x;
    self.field_4086_p = x;
    e.pos_y = y;
    self.field_4085_q = y;
    e.pos_z = z;
    self.field_4084_r = z;
    const shade = e.rand.nextFloat() * 0.6 + 0.4;
    self.base.particle_scale = e.rand.nextFloat() * 0.2 + 0.5;
    self.field_4083_a = self.base.particle_scale;
    self.base.particle_blue = 1.0 * shade;
    self.base.particle_green = 1.0 * shade;
    self.base.particle_red = 1.0 * shade;
    self.base.particle_green *= 0.3;
    self.base.particle_red *= 0.9;
    self.base.particle_max_age = int.d2i(java.Math.random() * 10.0) +% 40;
    e.no_clip = true;
    self.base.particle_texture_index = int.d2i(java.Math.random() * 8.0);
    return self;
}

/// java: EntityPortalFX.renderParticle(LTessellator;FFFFFF)V
pub fn renderParticle(self: *EntityPortalFX, t: *Tessellator, partial: f32, rx: f32, rxz: f32, rz: f32, ryz: f32, rxy: f32) void {
    var f = (@as(f32, @floatFromInt(self.base.particle_age)) + partial) / @as(f32, @floatFromInt(self.base.particle_max_age));
    f = 1.0 - f;
    f *= f;
    f = 1.0 - f;
    self.base.particle_scale = self.field_4083_a * f;
    EntityFX.renderParticle(&self.base, t, partial, rx, rxz, rz, ryz, rxy);
}

/// java: EntityPortalFX.getEntityBrightness(F)F
pub fn getEntityBrightness(self: *EntityPortalFX, partial: f32) f32 {
    const light = Entity.getEntityBrightness(&self.base.base, partial);
    var f = @as(f32, @floatFromInt(self.base.particle_age)) / @as(f32, @floatFromInt(self.base.particle_max_age));
    f *= f;
    f *= f;
    return light * (1.0 - f) + f;
}

/// java: EntityPortalFX.onUpdate()V
pub fn onUpdate(self: *EntityPortalFX) void {
    const e = &self.base.base;
    e.prev_pos_x = e.pos_x;
    e.prev_pos_y = e.pos_y;
    e.prev_pos_z = e.pos_z;
    var f = @as(f32, @floatFromInt(self.base.particle_age)) / @as(f32, @floatFromInt(self.base.particle_max_age));
    const start = f;
    f = -f + f * f * 2.0;
    f = 1.0 - f;
    e.pos_x = self.field_4086_p + e.motion_x * @as(f64, f);
    e.pos_y = self.field_4085_q + e.motion_y * @as(f64, f) + @as(f64, 1.0 - start);
    e.pos_z = self.field_4084_r + e.motion_z * @as(f64, f);
    const age = self.base.particle_age;
    self.base.particle_age = age +% 1;
    if (age >= self.base.particle_max_age) {
        e.setEntityDead();
    }
}
