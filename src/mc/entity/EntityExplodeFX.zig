const java = @import("java");
const int = java.int;

const Tessellator = @import("../client/Tessellator.zig");
const World = @import("../world/World.zig");
const EntityFX = @import("EntityFX.zig");

const EntityExplodeFX = @This();

pub const Base = EntityFX;

base: EntityFX,

/// java: EntityExplodeFX.<init>(LWorld;DDDDDD)V
pub fn init(world: *World, x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64) *EntityExplodeFX {
    const self = world.gpa.create(EntityExplodeFX) catch @panic("OOM");
    self.* = .{ .base = undefined };
    EntityFX.construct(&self.base, .explode_fx, world, x, y, z, vx, vy, vz);
    const e = &self.base.base;
    e.motion_x = vx + @as(f64, @as(f32, @floatCast(java.Math.random() * 2.0 - 1.0)) * 0.05);
    e.motion_y = vy + @as(f64, @as(f32, @floatCast(java.Math.random() * 2.0 - 1.0)) * 0.05);
    e.motion_z = vz + @as(f64, @as(f32, @floatCast(java.Math.random() * 2.0 - 1.0)) * 0.05);
    const shade = e.rand.nextFloat() * 0.3 + 0.7;
    self.base.particle_blue = shade;
    self.base.particle_green = shade;
    self.base.particle_red = shade;
    const first = e.rand.nextFloat();
    const second = e.rand.nextFloat();
    self.base.particle_scale = first * second * 6.0 + 1.0;
    self.base.particle_max_age = int.d2i(16.0 / (@as(f64, e.rand.nextFloat()) * 0.8 + 0.2)) +% 2;
    return self;
}

/// java: EntityExplodeFX.renderParticle(LTessellator;FFFFFF)V
pub fn renderParticle(self: *EntityExplodeFX, t: *Tessellator, partial: f32, rx: f32, rxz: f32, rz: f32, ryz: f32, rxy: f32) void {
    EntityFX.renderParticle(&self.base, t, partial, rx, rxz, rz, ryz, rxy);
}

/// java: EntityExplodeFX.onUpdate()V
pub fn onUpdate(self: *EntityExplodeFX) void {
    const e = &self.base.base;
    e.prev_pos_x = e.pos_x;
    e.prev_pos_y = e.pos_y;
    e.prev_pos_z = e.pos_z;
    const age = self.base.particle_age;
    self.base.particle_age = age +% 1;
    if (age >= self.base.particle_max_age) {
        e.setEntityDead();
    }

    self.base.particle_texture_index = 7 -% int.idiv(self.base.particle_age *% 8, self.base.particle_max_age);
    e.motion_y += 0.004;
    e.moveEntity(e.motion_x, e.motion_y, e.motion_z);
    e.motion_x *= @as(f32, 0.9);
    e.motion_y *= @as(f32, 0.9);
    e.motion_z *= @as(f32, 0.9);
    if (e.on_ground) {
        e.motion_x *= @as(f32, 0.7);
        e.motion_z *= @as(f32, 0.7);
    }
}
