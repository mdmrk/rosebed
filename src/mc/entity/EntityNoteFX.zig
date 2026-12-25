const java = @import("java");

const Tessellator = @import("../client/Tessellator.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const EntityFX = @import("EntityFX.zig");

const EntityNoteFX = @This();

pub const Base = EntityFX;

const pi: f32 = @floatCast(java.Math.PI);

base: EntityFX,
field_21065_a: f32 = 0,

/// java: EntityNoteFX.<init>(LWorld;DDDDDD)V
pub fn init(world: *World, x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64) *EntityNoteFX {
    return initScaled(world, x, y, z, vx, vy, vz, 2.0);
}

/// java: EntityNoteFX.<init>(LWorld;DDDDDDF)V
pub fn initScaled(world: *World, x: f64, y: f64, z: f64, vx: f64, _: f64, _: f64, scale: f32) *EntityNoteFX {
    const self = world.gpa.create(EntityNoteFX) catch @panic("OOM");
    self.* = .{ .base = undefined };
    EntityFX.construct(&self.base, .note_fx, world, x, y, z, 0.0, 0.0, 0.0);
    const e = &self.base.base;
    e.motion_x *= @as(f32, 0.01);
    e.motion_y *= @as(f32, 0.01);
    e.motion_z *= @as(f32, 0.01);
    e.motion_y += 0.2;
    const note: f32 = @floatCast(vx);
    self.base.particle_red = MathHelper.sin((note + 0.0) * pi * 2.0) * 0.65 + 0.35;
    self.base.particle_green = MathHelper.sin((note + @as(f32, 1.0) / 3.0) * pi * 2.0) * 0.65 + 0.35;
    self.base.particle_blue = MathHelper.sin((note + @as(f32, 2.0) / 3.0) * pi * 2.0) * 0.65 + 0.35;
    self.base.particle_scale *= 12.0 / 16.0;
    self.base.particle_scale *= scale;
    self.field_21065_a = self.base.particle_scale;
    self.base.particle_max_age = 6;
    e.no_clip = false;
    self.base.particle_texture_index = 64;
    return self;
}

/// java: EntityNoteFX.renderParticle(LTessellator;FFFFFF)V
pub fn renderParticle(self: *EntityNoteFX, t: *Tessellator, partial: f32, rx: f32, rxz: f32, rz: f32, ryz: f32, rxy: f32) void {
    var f = (@as(f32, @floatFromInt(self.base.particle_age)) + partial) / @as(f32, @floatFromInt(self.base.particle_max_age)) * 32.0;
    if (f < 0.0) {
        f = 0.0;
    }

    if (f > 1.0) {
        f = 1.0;
    }

    self.base.particle_scale = self.field_21065_a * f;
    EntityFX.renderParticle(&self.base, t, partial, rx, rxz, rz, ryz, rxy);
}

/// java: EntityNoteFX.onUpdate()V
pub fn onUpdate(self: *EntityNoteFX) void {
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
    if (e.pos_y == e.prev_pos_y) {
        e.motion_x *= 1.1;
        e.motion_z *= 1.1;
    }

    e.motion_x *= @as(f32, 0.66);
    e.motion_y *= @as(f32, 0.66);
    e.motion_z *= @as(f32, 0.66);
    if (e.on_ground) {
        e.motion_x *= @as(f32, 0.7);
        e.motion_z *= @as(f32, 0.7);
    }
}
