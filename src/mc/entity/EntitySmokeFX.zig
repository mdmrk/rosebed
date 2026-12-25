const java = @import("java");
const int = java.int;

const Tessellator = @import("../client/Tessellator.zig");
const World = @import("../world/World.zig");
const EntityFX = @import("EntityFX.zig");

const EntitySmokeFX = @This();

pub const Base = EntityFX;

base: EntityFX,
field_671_a: f32 = 0,

/// java: EntitySmokeFX.<init>(LWorld;DDDDDD)V
pub fn init(world: *World, x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64) *EntitySmokeFX {
    return initScaled(world, x, y, z, vx, vy, vz, 1.0);
}

/// java: EntitySmokeFX.<init>(LWorld;DDDDDDF)V
pub fn initScaled(world: *World, x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64, scale: f32) *EntitySmokeFX {
    const self = world.gpa.create(EntitySmokeFX) catch @panic("OOM");
    self.* = .{ .base = undefined };
    EntityFX.construct(&self.base, .smoke_fx, world, x, y, z, 0.0, 0.0, 0.0);
    const e = &self.base.base;
    e.motion_x *= @as(f32, 0.1);
    e.motion_y *= @as(f32, 0.1);
    e.motion_z *= @as(f32, 0.1);
    e.motion_x += vx;
    e.motion_y += vy;
    e.motion_z += vz;
    const shade: f32 = @floatCast(java.Math.random() * @as(f64, @as(f32, 0.3)));
    self.base.particle_blue = shade;
    self.base.particle_green = shade;
    self.base.particle_red = shade;
    self.base.particle_scale *= 12.0 / 16.0;
    self.base.particle_scale *= scale;
    self.field_671_a = self.base.particle_scale;
    self.base.particle_max_age = int.d2i(8.0 / (java.Math.random() * 0.8 + 0.2));
    self.base.particle_max_age = int.f2i(@as(f32, @floatFromInt(self.base.particle_max_age)) * scale);
    e.no_clip = false;
    return self;
}

/// java: EntitySmokeFX.renderParticle(LTessellator;FFFFFF)V
pub fn renderParticle(self: *EntitySmokeFX, t: *Tessellator, partial: f32, rx: f32, rxz: f32, rz: f32, ryz: f32, rxy: f32) void {
    var f = (@as(f32, @floatFromInt(self.base.particle_age)) + partial) / @as(f32, @floatFromInt(self.base.particle_max_age)) * 32.0;
    if (f < 0.0) {
        f = 0.0;
    }

    if (f > 1.0) {
        f = 1.0;
    }

    self.base.particle_scale = self.field_671_a * f;
    EntityFX.renderParticle(&self.base, t, partial, rx, rxz, rz, ryz, rxy);
}

/// java: EntitySmokeFX.onUpdate()V
pub fn onUpdate(self: *EntitySmokeFX) void {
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
    if (e.pos_y == e.prev_pos_y) {
        e.motion_x *= 1.1;
        e.motion_z *= 1.1;
    }

    e.motion_x *= @as(f32, 0.96);
    e.motion_y *= @as(f32, 0.96);
    e.motion_z *= @as(f32, 0.96);
    if (e.on_ground) {
        e.motion_x *= @as(f32, 0.7);
        e.motion_z *= @as(f32, 0.7);
    }
}
