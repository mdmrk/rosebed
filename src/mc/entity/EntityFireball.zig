const java = @import("java");
const oop = java.oop;

const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const MathHelper = @import("../util/MathHelper.zig");
const MovingObjectPosition = @import("../util/MovingObjectPosition.zig");
const Vec3D = @import("../util/Vec3D.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityLiving = @import("EntityLiving.zig");

const EntityFireball = @This();

pub const Base = Entity;

const pi_f: f32 = @floatCast(java.Math.PI);

base: Entity,
field_9402_e: i32 = -1,
field_9401_f: i32 = -1,
field_9400_g: i32 = -1,
field_9399_h: i32 = 0,
field_9398_i: bool = false,
field_9406_a: i32 = 0,
field_9397_j: ?*EntityLiving = null,
field_9396_k: i32 = 0,
field_9395_l: i32 = 0,
field_9405_b: f64 = 0,
field_9404_c: f64 = 0,
field_9403_d: f64 = 0,

fn alloc(world: *World) *EntityFireball {
    const self = world.gpa.create(EntityFireball) catch @panic("OOM");
    self.* = .{ .base = undefined };
    Entity.init(&self.base, .fireball, world);
    return self;
}

pub fn destroy(self: *EntityFireball) void {
    const gpa = self.base.gpa;
    self.base.deinit();
    gpa.destroy(self);
}

/// java: EntityFireball.<init>(LWorld;)V
pub fn initWorld(world: *World) *EntityFireball {
    const self = alloc(world);
    self.base.setSize(1.0, 1.0);
    return self;
}

/// java: EntityFireball.entityInit()V
pub fn entityInit(_: *EntityFireball) void {}

/// java: EntityFireball.isInRangeToRenderDist(D)Z
pub fn isInRangeToRenderDist(self: *EntityFireball, distance: f64) bool {
    var range = self.base.bounding_box.getAverageEdgeLength() * 4.0;
    range *= 64.0;
    return distance < range * range;
}

fn setAcceleration(self: *EntityFireball, x: f64, y: f64, z: f64) void {
    const length: f64 = MathHelper.sqrtDouble(x * x + y * y + z * z);
    self.field_9405_b = x / length * 0.1;
    self.field_9404_c = y / length * 0.1;
    self.field_9403_d = z / length * 0.1;
}

/// java: EntityFireball.<init>(LWorld;DDDDDD)V
pub fn initAt(world: *World, x: f64, y: f64, z: f64, ax: f64, ay: f64, az: f64) *EntityFireball {
    const self = initWorld(world);
    const e = &self.base;
    e.setLocationAndAngles(x, y, z, e.rotation_yaw, e.rotation_pitch);
    e.setPosition(x, y, z);
    self.setAcceleration(ax, ay, az);
    return self;
}

/// java: EntityFireball.<init>(LWorld;LEntityLiving;DDD)V
pub fn init(world: *World, shooter: *EntityLiving, ax: f64, ay: f64, az: f64) *EntityFireball {
    const self = alloc(world);
    const e = &self.base;
    self.field_9397_j = shooter;
    e.setSize(1.0, 1.0);
    const s = &shooter.base;
    e.setLocationAndAngles(s.pos_x, s.pos_y, s.pos_z, s.rotation_yaw, s.rotation_pitch);
    e.setPosition(e.pos_x, e.pos_y, e.pos_z);
    e.y_offset = 0.0;
    e.motion_z = 0.0;
    e.motion_y = 0.0;
    e.motion_x = 0.0;
    const x = ax + e.rand.nextGaussian() * 0.4;
    const y = ay + e.rand.nextGaussian() * 0.4;
    const z = az + e.rand.nextGaussian() * 0.4;
    self.setAcceleration(x, y, z);
    return self;
}

fn degrees(y: f64, x: f64) f32 {
    return @floatCast(java.StrictMath.atan2(y, x) * 180.0 / @as(f64, pi_f));
}

/// java: EntityFireball.onUpdate()V
pub fn onUpdate(self: *EntityFireball) void {
    const e = &self.base;
    oop.super(EntityFireball, "onUpdate", self, .{});
    const world = e.world_obj.?;
    e.fire = 10;
    if (self.field_9406_a > 0) {
        self.field_9406_a -= 1;
    }

    if (self.field_9398_i) {
        const id = world.getBlockId(self.field_9402_e, self.field_9401_f, self.field_9400_g);
        if (id == self.field_9399_h) {
            self.field_9396_k +%= 1;
            if (self.field_9396_k == 1200) {
                oop.virtual(Entity, "setEntityDead", e, .{});
            }

            return;
        }

        self.field_9398_i = false;
        e.motion_x *= @as(f64, e.rand.nextFloat() * 0.2);
        e.motion_y *= @as(f64, e.rand.nextFloat() * 0.2);
        e.motion_z *= @as(f64, e.rand.nextFloat() * 0.2);
        self.field_9396_k = 0;
        self.field_9395_l = 0;
    } else {
        self.field_9395_l +%= 1;
    }

    var from = Vec3D.createVector(e.pos_x, e.pos_y, e.pos_z);
    var to = Vec3D.createVector(e.pos_x + e.motion_x, e.pos_y + e.motion_y, e.pos_z + e.motion_z);
    var hit = world.rayTraceBlocks(from, to);
    from = Vec3D.createVector(e.pos_x, e.pos_y, e.pos_z);
    to = Vec3D.createVector(e.pos_x + e.motion_x, e.pos_y + e.motion_y, e.pos_z + e.motion_z);
    if (hit) |h| {
        to = Vec3D.createVector(h.hit_vec.x_coord, h.hit_vec.y_coord, h.hit_vec.z_coord);
    }

    var struck: ?*Entity = null;
    const nearby = world.getEntitiesWithinAABBExcludingEntity(e, e.bounding_box.addCoord(e.motion_x, e.motion_y, e.motion_z).expand(1.0, 1.0, 1.0));
    var best: f64 = 0.0;
    const owner: ?*Entity = if (self.field_9397_j) |o| &o.base else null;
    for (nearby) |other| {
        if (oop.virtual(Entity, "canBeCollidedWith", other, .{}) and (other != owner or self.field_9395_l >= 25)) {
            const border: f32 = 0.3;
            const box = other.bounding_box.expand(border, border, border);
            if (box.calculateIntercept(from, to)) |intercept| {
                const distance = from.distanceTo(intercept.hit_vec);
                if (distance < best or best == 0.0) {
                    struck = other;
                    best = distance;
                }
            }
        }
    }

    if (struck) |other| {
        hit = MovingObjectPosition.initEntity(other);
    }

    if (hit) |h| {
        if (!world.multiplayer_world) {
            if (h.entity_hit) |target| {
                _ = oop.virtual(Entity, "attackEntityFrom", target, .{ owner, 0 });
            }

            oop.virtual(World, "newExplosion", world, .{ null, e.pos_x, e.pos_y, e.pos_z, 1.0, true });
        }

        oop.virtual(Entity, "setEntityDead", e, .{});
    }

    e.pos_x += e.motion_x;
    e.pos_y += e.motion_y;
    e.pos_z += e.motion_z;
    const flat = MathHelper.sqrtDouble(e.motion_x * e.motion_x + e.motion_z * e.motion_z);
    e.rotation_yaw = degrees(e.motion_x, e.motion_z);

    e.rotation_pitch = degrees(e.motion_y, flat);
    while (e.rotation_pitch - e.prev_rotation_pitch < -180.0) : (e.prev_rotation_pitch -= 360.0) {}

    while (e.rotation_pitch - e.prev_rotation_pitch >= 180.0) {
        e.prev_rotation_pitch += 360.0;
    }

    while (e.rotation_yaw - e.prev_rotation_yaw < -180.0) {
        e.prev_rotation_yaw -= 360.0;
    }

    while (e.rotation_yaw - e.prev_rotation_yaw >= 180.0) {
        e.prev_rotation_yaw += 360.0;
    }

    e.rotation_pitch = e.prev_rotation_pitch + (e.rotation_pitch - e.prev_rotation_pitch) * 0.2;
    e.rotation_yaw = e.prev_rotation_yaw + (e.rotation_yaw - e.prev_rotation_yaw) * 0.2;
    var drag: f32 = 0.95;
    if (oop.virtual(Entity, "isInWater", e, .{})) {
        for (0..4) |_| {
            const back: f64 = 0.25;
            world.spawnParticle("bubble", e.pos_x - e.motion_x * back, e.pos_y - e.motion_y * back, e.pos_z - e.motion_z * back, e.motion_x, e.motion_y, e.motion_z);
        }

        drag = 0.8;
    }

    e.motion_x += self.field_9405_b;
    e.motion_y += self.field_9404_c;
    e.motion_z += self.field_9403_d;
    e.motion_x *= @as(f64, drag);
    e.motion_y *= @as(f64, drag);
    e.motion_z *= @as(f64, drag);
    world.spawnParticle("smoke", e.pos_x, e.pos_y + 0.5, e.pos_z, 0.0, 0.0, 0.0);
    e.setPosition(e.pos_x, e.pos_y, e.pos_z);
}

/// java: EntityFireball.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityFireball, tag: *NBTTagCompound) void {
    tag.setShort("xTile", java.int.i2s(self.field_9402_e)) catch @panic("OOM");
    tag.setShort("yTile", java.int.i2s(self.field_9401_f)) catch @panic("OOM");
    tag.setShort("zTile", java.int.i2s(self.field_9400_g)) catch @panic("OOM");
    tag.setByte("inTile", java.int.i2b(self.field_9399_h)) catch @panic("OOM");
    tag.setByte("shake", java.int.i2b(self.field_9406_a)) catch @panic("OOM");
    tag.setByte("inGround", @intFromBool(self.field_9398_i)) catch @panic("OOM");
}

/// java: EntityFireball.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityFireball, tag: *NBTTagCompound) void {
    self.field_9402_e = tag.getShort("xTile");
    self.field_9401_f = tag.getShort("yTile");
    self.field_9400_g = tag.getShort("zTile");
    self.field_9399_h = @as(i32, tag.getByte("inTile")) & 255;
    self.field_9406_a = @as(i32, tag.getByte("shake")) & 255;
    self.field_9398_i = tag.getByte("inGround") == 1;
}

/// java: EntityFireball.canBeCollidedWith()Z
pub fn canBeCollidedWith(_: *EntityFireball) bool {
    return true;
}

/// java: EntityFireball.getCollisionBorderSize()F
pub fn getCollisionBorderSize(_: *EntityFireball) f32 {
    return 1.0;
}

/// java: EntityFireball.attackEntityFrom(LEntity;I)Z
pub fn attackEntityFrom(self: *EntityFireball, attacker: ?*Entity, _: i32) bool {
    const e = &self.base;
    oop.virtual(Entity, "setBeenAttacked", e, .{});
    if (attacker) |by| {
        if (oop.virtual(Entity, "getLookVec", by, .{})) |look| {
            e.motion_x = look.x_coord;
            e.motion_y = look.y_coord;
            e.motion_z = look.z_coord;
            self.field_9405_b = e.motion_x * 0.1;
            self.field_9404_c = e.motion_y * 0.1;
            self.field_9403_d = e.motion_z * 0.1;
        }

        return true;
    } else {
        return false;
    }
}

/// java: EntityFireball.getShadowSize()F
pub fn getShadowSize(_: *EntityFireball) f32 {
    return 0.0;
}
