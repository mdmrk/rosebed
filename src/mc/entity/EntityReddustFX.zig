const java = @import("java");
const int = java.int;

const Tessellator = @import("../client/Tessellator.zig");
const World = @import("../world/World.zig");
const EntityFX = @import("EntityFX.zig");

const EntityReddustFX = @This();

pub const Base = EntityFX;

base: EntityFX,
field_673_a: f32 = 0,

/// java: EntityReddustFX.<init>(LWorld;DDDFFF)V
pub fn init(world: *World, x: f64, y: f64, z: f64, red: f32, green: f32, blue: f32) *EntityReddustFX {
    return initScaled(world, x, y, z, 1.0, red, green, blue);
}

/// java: EntityReddustFX.<init>(LWorld;DDDFFFF)V
pub fn initScaled(world: *World, x: f64, y: f64, z: f64, scale: f32, red_in: f32, green: f32, blue: f32) *EntityReddustFX {
    const self = world.gpa.create(EntityReddustFX) catch @panic("OOM");
    self.* = .{ .base = undefined };
    EntityFX.construct(&self.base, .reddust_fx, world, x, y, z, 0.0, 0.0, 0.0);
    const e = &self.base.base;
    e.motion_x *= @as(f32, 0.1);
    e.motion_y *= @as(f32, 0.1);
    e.motion_z *= @as(f32, 0.1);
    var red = red_in;
    if (red == 0.0) {
        red = 1.0;
    }

    const shade = @as(f32, @floatCast(java.Math.random())) * 0.4 + 0.6;
    self.base.particle_red = (@as(f32, @floatCast(java.Math.random() * @as(f64, @as(f32, 0.2)))) + 0.8) * red * shade;
    self.base.particle_green = (@as(f32, @floatCast(java.Math.random() * @as(f64, @as(f32, 0.2)))) + 0.8) * green * shade;
    self.base.particle_blue = (@as(f32, @floatCast(java.Math.random() * @as(f64, @as(f32, 0.2)))) + 0.8) * blue * shade;
    self.base.particle_scale *= 12.0 / 16.0;
    self.base.particle_scale *= scale;
    self.field_673_a = self.base.particle_scale;
    self.base.particle_max_age = int.d2i(8.0 / (java.Math.random() * 0.8 + 0.2));
    self.base.particle_max_age = int.f2i(@as(f32, @floatFromInt(self.base.particle_max_age)) * scale);
    e.no_clip = false;
    return self;
}

/// java: EntityReddustFX.renderParticle(LTessellator;FFFFFF)V
pub fn renderParticle(self: *EntityReddustFX, t: *Tessellator, partial: f32, rx: f32, rxz: f32, rz: f32, ryz: f32, rxy: f32) void {
    var f = (@as(f32, @floatFromInt(self.base.particle_age)) + partial) / @as(f32, @floatFromInt(self.base.particle_max_age)) * 32.0;
    if (f < 0.0) {
        f = 0.0;
    }

    if (f > 1.0) {
        f = 1.0;
    }

    self.base.particle_scale = self.field_673_a * f;
    EntityFX.renderParticle(&self.base, t, partial, rx, rxz, rz, ryz, rxy);
}

/// java: EntityReddustFX.onUpdate()V
pub fn onUpdate(self: *EntityReddustFX) void {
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
