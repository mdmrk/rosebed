const java = @import("java");
const oop = java.oop;

const Items = @import("../item/Items.zig");
const ItemStack = @import("../item/ItemStack.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const MathHelper = @import("../util/MathHelper.zig");
const MovingObjectPosition = @import("../util/MovingObjectPosition.zig");
const Vec3D = @import("../util/Vec3D.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityPlayer = @import("EntityPlayer.zig");

const EntityEgg = @This();

pub const Base = Entity;

const pi_f: f32 = @floatCast(java.Math.PI);

// TODO(port: entities-2): stands in for `new EntityChicken(world)`.
pub var new_chicken: ?*const fn (*World) *Entity = null;

base: Entity,
field_20056_b: i32 = -1,
field_20055_c: i32 = -1,
field_20054_d: i32 = -1,
field_20053_e: i32 = 0,
field_20052_f: bool = false,
field_20057_a: i32 = 0,
field_20051_g: ?*EntityLiving = null,
field_20050_h: i32 = 0,
field_20049_i: i32 = 0,

fn alloc(world: *World) *EntityEgg {
    const self = world.gpa.create(EntityEgg) catch @panic("OOM");
    self.* = .{ .base = undefined };
    Entity.init(&self.base, .egg, world);
    return self;
}

pub fn destroy(self: *EntityEgg) void {
    const gpa = self.base.gpa;
    self.base.deinit();
    gpa.destroy(self);
}

/// java: EntityEgg.<init>(LWorld;)V
pub fn initWorld(world: *World) *EntityEgg {
    const self = alloc(world);
    self.base.setSize(0.25, 0.25);
    return self;
}

/// java: EntityEgg.entityInit()V
pub fn entityInit(_: *EntityEgg) void {}

/// java: EntityEgg.isInRangeToRenderDist(D)Z
pub fn isInRangeToRenderDist(self: *EntityEgg, distance: f64) bool {
    var range = self.base.bounding_box.getAverageEdgeLength() * 4.0;
    range *= 64.0;
    return distance < range * range;
}

/// java: EntityEgg.<init>(LWorld;LEntityLiving;)V
pub fn init(world: *World, shooter: *EntityLiving) *EntityEgg {
    const self = alloc(world);
    const e = &self.base;
    self.field_20051_g = shooter;
    e.setSize(0.25, 0.25);
    const s = &shooter.base;
    e.setLocationAndAngles(s.pos_x, s.pos_y + @as(f64, oop.virtual(Entity, "getEyeHeight", s, .{})), s.pos_z, s.rotation_yaw, s.rotation_pitch);
    e.pos_x -= @as(f64, MathHelper.cos(e.rotation_yaw / 180.0 * pi_f) * 0.16);
    e.pos_y -= @as(f64, @as(f32, 0.1));
    e.pos_z -= @as(f64, MathHelper.sin(e.rotation_yaw / 180.0 * pi_f) * 0.16);
    e.setPosition(e.pos_x, e.pos_y, e.pos_z);
    e.y_offset = 0.0;
    const power: f32 = 0.4;
    e.motion_x = -MathHelper.sin(e.rotation_yaw / 180.0 * pi_f) * MathHelper.cos(e.rotation_pitch / 180.0 * pi_f) * power;
    e.motion_z = MathHelper.cos(e.rotation_yaw / 180.0 * pi_f) * MathHelper.cos(e.rotation_pitch / 180.0 * pi_f) * power;
    e.motion_y = -MathHelper.sin(e.rotation_pitch / 180.0 * pi_f) * power;
    self.setEggHeading(e.motion_x, e.motion_y, e.motion_z, 1.5, 1.0);
    return self;
}

/// java: EntityEgg.<init>(LWorld;DDD)V
pub fn initAt(world: *World, x: f64, y: f64, z: f64) *EntityEgg {
    const self = alloc(world);
    self.field_20050_h = 0;
    self.base.setSize(0.25, 0.25);
    self.base.setPosition(x, y, z);
    self.base.y_offset = 0.0;
    return self;
}

fn degrees(y: f64, x: f64) f32 {
    return @floatCast(java.StrictMath.atan2(y, x) * 180.0 / @as(f64, pi_f));
}

/// java: EntityEgg.setEggHeading(DDDFF)V
pub fn setEggHeading(self: *EntityEgg, x_in: f64, y_in: f64, z_in: f64, speed: f32, spread: f32) void {
    const e = &self.base;
    var x = x_in;
    var y = y_in;
    var z = z_in;
    const length = MathHelper.sqrtDouble(x * x + y * y + z * z);
    x /= @as(f64, length);
    y /= @as(f64, length);
    z /= @as(f64, length);
    const noise: f64 = @as(f32, 0.0075);
    x += e.rand.nextGaussian() * noise * @as(f64, spread);
    y += e.rand.nextGaussian() * noise * @as(f64, spread);
    z += e.rand.nextGaussian() * noise * @as(f64, spread);
    x *= @as(f64, speed);
    y *= @as(f64, speed);
    z *= @as(f64, speed);
    e.motion_x = x;
    e.motion_y = y;
    e.motion_z = z;
    const flat = MathHelper.sqrtDouble(x * x + z * z);
    e.rotation_yaw = degrees(x, z);
    e.prev_rotation_yaw = e.rotation_yaw;
    e.rotation_pitch = degrees(y, flat);
    e.prev_rotation_pitch = e.rotation_pitch;
    self.field_20050_h = 0;
}

/// java: EntityEgg.setVelocity(DDD)V
pub fn setVelocity(self: *EntityEgg, x: f64, y: f64, z: f64) void {
    const e = &self.base;
    e.motion_x = x;
    e.motion_y = y;
    e.motion_z = z;
    if (e.prev_rotation_pitch == 0.0 and e.prev_rotation_yaw == 0.0) {
        const flat = MathHelper.sqrtDouble(x * x + z * z);
        e.rotation_yaw = degrees(x, z);
        e.prev_rotation_yaw = e.rotation_yaw;
        e.rotation_pitch = degrees(y, flat);
        e.prev_rotation_pitch = e.rotation_pitch;
    }
}

/// java: EntityEgg.onUpdate()V
pub fn onUpdate(self: *EntityEgg) void {
    const e = &self.base;
    e.last_tick_pos_x = e.pos_x;
    e.last_tick_pos_y = e.pos_y;
    e.last_tick_pos_z = e.pos_z;
    oop.super(EntityEgg, "onUpdate", self, .{});
    const world = e.world_obj.?;
    if (self.field_20057_a > 0) {
        self.field_20057_a -= 1;
    }

    if (self.field_20052_f) {
        const id = world.getBlockId(self.field_20056_b, self.field_20055_c, self.field_20054_d);
        if (id == self.field_20053_e) {
            self.field_20050_h +%= 1;
            if (self.field_20050_h == 1200) {
                oop.virtual(Entity, "setEntityDead", e, .{});
            }

            return;
        }

        self.field_20052_f = false;
        e.motion_x *= @as(f64, e.rand.nextFloat() * 0.2);
        e.motion_y *= @as(f64, e.rand.nextFloat() * 0.2);
        e.motion_z *= @as(f64, e.rand.nextFloat() * 0.2);
        self.field_20050_h = 0;
        self.field_20049_i = 0;
    } else {
        self.field_20049_i +%= 1;
    }

    var from = Vec3D.createVector(e.pos_x, e.pos_y, e.pos_z);
    var to = Vec3D.createVector(e.pos_x + e.motion_x, e.pos_y + e.motion_y, e.pos_z + e.motion_z);
    var hit = world.rayTraceBlocks(from, to);
    from = Vec3D.createVector(e.pos_x, e.pos_y, e.pos_z);
    to = Vec3D.createVector(e.pos_x + e.motion_x, e.pos_y + e.motion_y, e.pos_z + e.motion_z);
    if (hit) |h| {
        to = Vec3D.createVector(h.hit_vec.x_coord, h.hit_vec.y_coord, h.hit_vec.z_coord);
    }

    const thrower: ?*Entity = if (self.field_20051_g) |t| &t.base else null;
    if (!world.multiplayer_world) {
        var struck: ?*Entity = null;
        const nearby = world.getEntitiesWithinAABBExcludingEntity(e, e.bounding_box.addCoord(e.motion_x, e.motion_y, e.motion_z).expand(1.0, 1.0, 1.0));
        var best: f64 = 0.0;
        for (nearby) |other| {
            if (oop.virtual(Entity, "canBeCollidedWith", other, .{}) and (other != thrower or self.field_20049_i >= 5)) {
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
    }

    if (hit) |h| {
        if (h.entity_hit) |target| {
            _ = oop.virtual(Entity, "attackEntityFrom", target, .{ thrower, 0 });
        }

        if (!world.multiplayer_world and e.rand.nextIntBound(8) == 0) {
            var count: i32 = 1;
            if (e.rand.nextIntBound(32) == 0) {
                count = 4;
            }

            var i: i32 = 0;
            while (i < count) : (i += 1) {
                const chicken = (new_chicken orelse @panic("TODO(port: entities-2)"))(world);
                chicken.setLocationAndAngles(e.pos_x, e.pos_y, e.pos_z, e.rotation_yaw, 0.0);
                _ = world.entityJoinedWorld(chicken);
            }
        }

        for (0..8) |_| {
            world.spawnParticle("snowballpoof", e.pos_x, e.pos_y, e.pos_z, 0.0, 0.0, 0.0);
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
    var drag: f32 = 0.99;
    const gravity: f32 = 0.03;
    if (oop.virtual(Entity, "isInWater", e, .{})) {
        for (0..4) |_| {
            const back: f64 = 0.25;
            world.spawnParticle("bubble", e.pos_x - e.motion_x * back, e.pos_y - e.motion_y * back, e.pos_z - e.motion_z * back, e.motion_x, e.motion_y, e.motion_z);
        }

        drag = 0.8;
    }

    e.motion_x *= @as(f64, drag);
    e.motion_y *= @as(f64, drag);
    e.motion_z *= @as(f64, drag);
    e.motion_y -= @as(f64, gravity);
    e.setPosition(e.pos_x, e.pos_y, e.pos_z);
}

/// java: EntityEgg.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityEgg, tag: *NBTTagCompound) void {
    tag.setShort("xTile", java.int.i2s(self.field_20056_b)) catch @panic("OOM");
    tag.setShort("yTile", java.int.i2s(self.field_20055_c)) catch @panic("OOM");
    tag.setShort("zTile", java.int.i2s(self.field_20054_d)) catch @panic("OOM");
    tag.setByte("inTile", java.int.i2b(self.field_20053_e)) catch @panic("OOM");
    tag.setByte("shake", java.int.i2b(self.field_20057_a)) catch @panic("OOM");
    tag.setByte("inGround", @intFromBool(self.field_20052_f)) catch @panic("OOM");
}

/// java: EntityEgg.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityEgg, tag: *NBTTagCompound) void {
    self.field_20056_b = tag.getShort("xTile");
    self.field_20055_c = tag.getShort("yTile");
    self.field_20054_d = tag.getShort("zTile");
    self.field_20053_e = @as(i32, tag.getByte("inTile")) & 255;
    self.field_20057_a = @as(i32, tag.getByte("shake")) & 255;
    self.field_20052_f = tag.getByte("inGround") == 1;
}

/// java: EntityEgg.onCollideWithPlayer(LEntityPlayer;)V
pub fn onCollideWithPlayer(self: *EntityEgg, player: *EntityPlayer) void {
    const e = &self.base;
    const world = e.world_obj.?;
    const thrown_by_player = if (self.field_20051_g) |t| t == &player.base else false;
    if (self.field_20052_f and thrown_by_player and self.field_20057_a <= 0) {
        var stack: ItemStack = .init(Items.id.arrow, 1, 0);
        if (player.inventory.addItemStackToInventory(&stack)) {
            const first = e.rand.nextFloat();
            const second = e.rand.nextFloat();
            world.playSoundAtEntity(e, "random.pop", 0.2, ((first - second) * 0.7 + 1.0) * 2.0);
            oop.virtual(EntityPlayer, "onItemPickup", player, .{ e, 1 });
            oop.virtual(Entity, "setEntityDead", e, .{});
        }
    }
}

/// java: EntityEgg.getShadowSize()F
pub fn getShadowSize(_: *EntityEgg) f32 {
    return 0.0;
}
