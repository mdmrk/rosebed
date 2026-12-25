const java = @import("java");
const int = java.int;
const oop = java.oop;

const EffectRenderer = @import("../client/EffectRenderer.zig");
const Tessellator = @import("../client/Tessellator.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");

const EntityFX = @This();

pub const Base = Entity;

pub var interp_pos_x: f64 = 0;
pub var interp_pos_y: f64 = 0;
pub var interp_pos_z: f64 = 0;

base: Entity,
particle_texture_index: i32 = 0,
particle_texture_jitter_x: f32 = 0,
particle_texture_jitter_y: f32 = 0,
particle_age: i32 = 0,
particle_max_age: i32 = 0,
particle_scale: f32 = 0,
particle_gravity: f32 = 0,
particle_red: f32 = 0,
particle_green: f32 = 0,
particle_blue: f32 = 0,

/// java: EntityFX.<init>(LWorld;DDDDDD)V
pub fn init(world: *World, x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64) *EntityFX {
    const self = world.gpa.create(EntityFX) catch @panic("OOM");
    construct(self, .fx, world, x, y, z, vx, vy, vz);
    return self;
}

pub fn construct(self: *EntityFX, kind: Entity.Kind, world: *World, x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64) void {
    self.* = .{ .base = undefined };
    const e = &self.base;
    Entity.init(e, kind, world);
    e.setSize(0.2, 0.2);
    e.y_offset = e.height / 2.0;
    e.setPosition(x, y, z);
    self.particle_blue = 1.0;
    self.particle_green = 1.0;
    self.particle_red = 1.0;
    e.motion_x = vx + @as(f64, @as(f32, @floatCast(java.Math.random() * 2.0 - 1.0)) * 0.4);
    e.motion_y = vy + @as(f64, @as(f32, @floatCast(java.Math.random() * 2.0 - 1.0)) * 0.4);
    e.motion_z = vz + @as(f64, @as(f32, @floatCast(java.Math.random() * 2.0 - 1.0)) * 0.4);
    const first = java.Math.random();
    const second = java.Math.random();
    const speed = @as(f32, @floatCast(first + second + 1.0)) * 0.15;
    const length = MathHelper.sqrtDouble(e.motion_x * e.motion_x + e.motion_y * e.motion_y + e.motion_z * e.motion_z);
    e.motion_x = e.motion_x / @as(f64, length) * @as(f64, speed) * @as(f64, @as(f32, 0.4));
    e.motion_y = e.motion_y / @as(f64, length) * @as(f64, speed) * @as(f64, @as(f32, 0.4)) + @as(f64, @as(f32, 0.1));
    e.motion_z = e.motion_z / @as(f64, length) * @as(f64, speed) * @as(f64, @as(f32, 0.4));
    self.particle_texture_jitter_x = e.rand.nextFloat() * 3.0;
    self.particle_texture_jitter_y = e.rand.nextFloat() * 3.0;
    self.particle_scale = (e.rand.nextFloat() * 0.5 + 0.5) * 2.0;
    self.particle_max_age = int.f2i(4.0 / (e.rand.nextFloat() * 0.9 + 0.1));
    self.particle_age = 0;
}

/// java: EntityFX.func_407_b(F)LEntityFX;
pub fn func_407_b(self: *EntityFX, f: f32) *EntityFX {
    const e = &self.base;
    e.motion_x *= f;
    e.motion_y = (e.motion_y - @as(f32, 0.1)) * @as(f64, f) + @as(f64, @as(f32, 0.1));
    e.motion_z *= f;
    return self;
}

/// java: EntityFX.func_405_d(F)LEntityFX;
pub fn func_405_d(self: *EntityFX, f: f32) *EntityFX {
    self.base.setSize(0.2 * f, 0.2 * f);
    self.particle_scale *= f;
    return self;
}

/// java: EntityFX.canTriggerWalking()Z
pub fn canTriggerWalking(_: *EntityFX) bool {
    return false;
}

/// java: EntityFX.entityInit()V
pub fn entityInit(_: *EntityFX) void {}

/// java: EntityFX.onUpdate()V
pub fn onUpdate(self: *EntityFX) void {
    const e = &self.base;
    e.prev_pos_x = e.pos_x;
    e.prev_pos_y = e.pos_y;
    e.prev_pos_z = e.pos_z;
    const age = self.particle_age;
    self.particle_age = age +% 1;
    if (age >= self.particle_max_age) {
        e.setEntityDead();
    }

    e.motion_y -= 0.04 * @as(f64, self.particle_gravity);
    e.moveEntity(e.motion_x, e.motion_y, e.motion_z);
    e.motion_x *= @as(f32, 0.98);
    e.motion_y *= @as(f32, 0.98);
    e.motion_z *= @as(f32, 0.98);
    if (e.on_ground) {
        e.motion_x *= @as(f32, 0.7);
        e.motion_z *= @as(f32, 0.7);
    }
}

/// java: EntityFX.renderParticle(LTessellator;FFFFFF)V
pub fn renderParticle(self: *EntityFX, t: *Tessellator, partial: f32, rx: f32, rxz: f32, rz: f32, ryz: f32, rxy: f32) void {
    const e = &self.base;
    const left = @as(f32, @floatFromInt(int.irem(self.particle_texture_index, 16))) / 16.0;
    const right = left + @as(f32, 0.999) / 16.0;
    const top = @as(f32, @floatFromInt(int.idiv(self.particle_texture_index, 16))) / 16.0;
    const bottom = top + @as(f32, 0.999) / 16.0;
    const s = @as(f32, 0.1) * self.particle_scale;
    const x: f32 = @floatCast(e.prev_pos_x + (e.pos_x - e.prev_pos_x) * @as(f64, partial) - interp_pos_x);
    const y: f32 = @floatCast(e.prev_pos_y + (e.pos_y - e.prev_pos_y) * @as(f64, partial) - interp_pos_y);
    const z: f32 = @floatCast(e.prev_pos_z + (e.pos_z - e.prev_pos_z) * @as(f64, partial) - interp_pos_z);
    const light = oop.virtual(Entity, "getEntityBrightness", e, .{partial});
    t.setColorOpaque_F(self.particle_red * light, self.particle_green * light, self.particle_blue * light);
    t.addVertexWithUV(x - rx * s - ryz * s, y - rxz * s, z - rz * s - rxy * s, right, bottom);
    t.addVertexWithUV(x - rx * s + ryz * s, y + rxz * s, z - rz * s + rxy * s, right, top);
    t.addVertexWithUV(x + rx * s + ryz * s, y + rxz * s, z + rz * s + rxy * s, left, top);
    t.addVertexWithUV(x + rx * s - ryz * s, y - rxz * s, z + rz * s - rxy * s, left, bottom);
}

/// java: EntityFX.getFXLayer()I
pub fn getFXLayer(_: *EntityFX) i32 {
    return 0;
}

/// java: EntityFX.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(_: *EntityFX, _: *NBTTagCompound) void {}

/// java: EntityFX.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(_: *EntityFX, _: *NBTTagCompound) void {}

// What EffectRenderer keeps in its layers.
pub fn handle(self: *EntityFX) EffectRenderer.Fx {
    return .{ .ptr = self, .vtable = &handle_vtable };
}

const handle_vtable: EffectRenderer.Fx.VTable = .{
    .getFXLayer = handleLayer,
    .onUpdate = handleUpdate,
    .isDead = handleDead,
    .renderParticle = handleRender,
    .destroy = handleDestroy,
};

fn of(ptr: *anyopaque) *EntityFX {
    return @ptrCast(@alignCast(ptr));
}

fn handleLayer(ptr: *anyopaque) i32 {
    return oop.virtual(EntityFX, "getFXLayer", of(ptr), .{});
}

fn handleUpdate(ptr: *anyopaque) void {
    oop.virtual(EntityFX, "onUpdate", of(ptr), .{});
}

fn handleDead(ptr: *anyopaque) bool {
    return of(ptr).base.is_dead;
}

fn handleRender(ptr: *anyopaque, t: *Tessellator, partial: f32, rx: f32, rxz: f32, rz: f32, ryz: f32, rxy: f32) void {
    oop.virtual(EntityFX, "renderParticle", of(ptr), .{ t, partial, rx, rxz, rz, ryz, rxy });
}

fn handleDestroy(ptr: *anyopaque) void {
    const e = &of(ptr).base;
    const gpa = e.gpa;
    switch (e.kind) {
        inline else => |k| {
            const T = k.Type();
            if (comptime !oop.isAncestor(EntityFX, T)) unreachable;
            const whole = oop.cast(T, e);
            e.deinit();
            gpa.destroy(whole);
        },
    }
}
