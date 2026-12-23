const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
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

const EntityArrow = @This();

pub const Base = Entity;

const pi_f: f32 = @floatCast(java.Math.PI);

base: Entity,
x_tile: i32 = -1,
y_tile: i32 = -1,
z_tile: i32 = -1,
in_tile: i32 = 0,
field_28019_h: i32 = 0,
in_ground: bool = false,
does_arrow_belong_to_player: bool = false,
arrow_shake: i32 = 0,
owner: ?*EntityLiving = null,
ticks_in_ground: i32 = 0,
ticks_in_air: i32 = 0,

fn alloc(world: *World) *EntityArrow {
    const self = world.gpa.create(EntityArrow) catch @panic("OOM");
    self.* = .{ .base = undefined };
    Entity.init(&self.base, .arrow, world);
    return self;
}

pub fn destroy(self: *EntityArrow) void {
    const gpa = self.base.gpa;
    self.base.deinit();
    gpa.destroy(self);
}

/// java: EntityArrow.<init>(LWorld;)V
pub fn initWorld(world: *World) *EntityArrow {
    const self = alloc(world);
    self.base.setSize(0.5, 0.5);
    return self;
}

/// java: EntityArrow.<init>(LWorld;DDD)V
pub fn initAt(world: *World, x: f64, y: f64, z: f64) *EntityArrow {
    const self = initWorld(world);
    self.base.setPosition(x, y, z);
    self.base.y_offset = 0.0;
    return self;
}

/// java: EntityArrow.<init>(LWorld;LEntityLiving;)V
pub fn init(world: *World, shooter: *EntityLiving) *EntityArrow {
    const self = alloc(world);
    const e = &self.base;
    self.owner = shooter;
    self.does_arrow_belong_to_player = oop.instanceOf(EntityPlayer, shooter);
    e.setSize(0.5, 0.5);
    const s = &shooter.base;
    e.setLocationAndAngles(s.pos_x, s.pos_y + @as(f64, oop.virtual(Entity, "getEyeHeight", s, .{})), s.pos_z, s.rotation_yaw, s.rotation_pitch);
    e.pos_x -= @as(f64, MathHelper.cos(e.rotation_yaw / 180.0 * pi_f) * 0.16);
    e.pos_y -= @as(f64, @as(f32, 0.1));
    e.pos_z -= @as(f64, MathHelper.sin(e.rotation_yaw / 180.0 * pi_f) * 0.16);
    e.setPosition(e.pos_x, e.pos_y, e.pos_z);
    e.y_offset = 0.0;
    e.motion_x = -MathHelper.sin(e.rotation_yaw / 180.0 * pi_f) * MathHelper.cos(e.rotation_pitch / 180.0 * pi_f);
    e.motion_z = MathHelper.cos(e.rotation_yaw / 180.0 * pi_f) * MathHelper.cos(e.rotation_pitch / 180.0 * pi_f);
    e.motion_y = -MathHelper.sin(e.rotation_pitch / 180.0 * pi_f);
    self.setArrowHeading(e.motion_x, e.motion_y, e.motion_z, 1.5, 1.0);
    return self;
}

/// java: EntityArrow.entityInit()V
pub fn entityInit(_: *EntityArrow) void {}

fn degrees(y: f64, x: f64) f32 {
    return @floatCast(java.StrictMath.atan2(y, x) * 180.0 / @as(f64, pi_f));
}

/// java: EntityArrow.setArrowHeading(DDDFF)V
pub fn setArrowHeading(self: *EntityArrow, x_in: f64, y_in: f64, z_in: f64, speed: f32, spread: f32) void {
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
    self.ticks_in_ground = 0;
}

/// java: EntityArrow.setVelocity(DDD)V
pub fn setVelocity(self: *EntityArrow, x: f64, y: f64, z: f64) void {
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
        e.prev_rotation_pitch = e.rotation_pitch;
        e.prev_rotation_yaw = e.rotation_yaw;
        e.setLocationAndAngles(e.pos_x, e.pos_y, e.pos_z, e.rotation_yaw, e.rotation_pitch);
        self.ticks_in_ground = 0;
    }
}

/// java: EntityArrow.onUpdate()V
pub fn onUpdate(self: *EntityArrow) void {
    const e = &self.base;
    oop.super(EntityArrow, "onUpdate", self, .{});
    const world = e.world_obj.?;
    if (e.prev_rotation_pitch == 0.0 and e.prev_rotation_yaw == 0.0) {
        const flat = MathHelper.sqrtDouble(e.motion_x * e.motion_x + e.motion_z * e.motion_z);
        e.rotation_yaw = degrees(e.motion_x, e.motion_z);
        e.prev_rotation_yaw = e.rotation_yaw;
        e.rotation_pitch = degrees(e.motion_y, flat);
        e.prev_rotation_pitch = e.rotation_pitch;
    }

    var id = world.getBlockId(self.x_tile, self.y_tile, self.z_tile);
    if (id > 0) {
        const block = Block.blocksList[@intCast(id)].?;
        oop.virtual(Block, "setBlockBoundsBasedOnState", block, .{ world.blockAccess(), self.x_tile, self.y_tile, self.z_tile });
        const box = oop.virtual(Block, "getCollisionBoundingBoxFromPool", block, .{ world, self.x_tile, self.y_tile, self.z_tile });
        if (box != null and box.?.isVecInside(Vec3D.createVector(e.pos_x, e.pos_y, e.pos_z))) {
            self.in_ground = true;
        }
    }

    if (self.arrow_shake > 0) {
        self.arrow_shake -= 1;
    }

    if (self.in_ground) {
        id = world.getBlockId(self.x_tile, self.y_tile, self.z_tile);
        const meta = world.getBlockMetadata(self.x_tile, self.y_tile, self.z_tile);
        if (id == self.in_tile and meta == self.field_28019_h) {
            self.ticks_in_ground +%= 1;
            if (self.ticks_in_ground == 1200) {
                oop.virtual(Entity, "setEntityDead", e, .{});
            }
        } else {
            self.in_ground = false;
            e.motion_x *= @as(f64, e.rand.nextFloat() * 0.2);
            e.motion_y *= @as(f64, e.rand.nextFloat() * 0.2);
            e.motion_z *= @as(f64, e.rand.nextFloat() * 0.2);
            self.ticks_in_ground = 0;
            self.ticks_in_air = 0;
        }
        return;
    }

    self.ticks_in_air +%= 1;
    var from = Vec3D.createVector(e.pos_x, e.pos_y, e.pos_z);
    var to = Vec3D.createVector(e.pos_x + e.motion_x, e.pos_y + e.motion_y, e.pos_z + e.motion_z);
    var hit = world.func_28105_a(from, to, false, true);
    from = Vec3D.createVector(e.pos_x, e.pos_y, e.pos_z);
    to = Vec3D.createVector(e.pos_x + e.motion_x, e.pos_y + e.motion_y, e.pos_z + e.motion_z);
    if (hit) |h| {
        to = Vec3D.createVector(h.hit_vec.x_coord, h.hit_vec.y_coord, h.hit_vec.z_coord);
    }

    var struck: ?*Entity = null;
    const nearby = world.getEntitiesWithinAABBExcludingEntity(e, e.bounding_box.addCoord(e.motion_x, e.motion_y, e.motion_z).expand(1.0, 1.0, 1.0));
    var best: f64 = 0.0;
    const owner: ?*Entity = if (self.owner) |o| &o.base else null;
    for (nearby) |other| {
        if (oop.virtual(Entity, "canBeCollidedWith", other, .{}) and (other != owner or self.ticks_in_air >= 5)) {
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
        if (h.entity_hit) |target| {
            if (oop.virtual(Entity, "attackEntityFrom", target, .{ owner, 4 })) {
                world.playSoundAtEntity(e, "random.drr", 1.0, 1.2 / (e.rand.nextFloat() * 0.2 + 0.9));
                oop.virtual(Entity, "setEntityDead", e, .{});
            } else {
                e.motion_x *= @as(f64, @as(f32, -0.1));
                e.motion_y *= @as(f64, @as(f32, -0.1));
                e.motion_z *= @as(f64, @as(f32, -0.1));
                e.rotation_yaw += 180.0;
                e.prev_rotation_yaw += 180.0;
                self.ticks_in_air = 0;
            }
        } else {
            self.x_tile = h.block_x;
            self.y_tile = h.block_y;
            self.z_tile = h.block_z;
            self.in_tile = world.getBlockId(self.x_tile, self.y_tile, self.z_tile);
            self.field_28019_h = world.getBlockMetadata(self.x_tile, self.y_tile, self.z_tile);
            e.motion_x = @as(f32, @floatCast(h.hit_vec.x_coord - e.pos_x));
            e.motion_y = @as(f32, @floatCast(h.hit_vec.y_coord - e.pos_y));
            e.motion_z = @as(f32, @floatCast(h.hit_vec.z_coord - e.pos_z));
            const length = MathHelper.sqrtDouble(e.motion_x * e.motion_x + e.motion_y * e.motion_y + e.motion_z * e.motion_z);
            e.pos_x -= e.motion_x / @as(f64, length) * @as(f64, @as(f32, 0.05));
            e.pos_y -= e.motion_y / @as(f64, length) * @as(f64, @as(f32, 0.05));
            e.pos_z -= e.motion_z / @as(f64, length) * @as(f64, @as(f32, 0.05));
            world.playSoundAtEntity(e, "random.drr", 1.0, 1.2 / (e.rand.nextFloat() * 0.2 + 0.9));
            self.in_ground = true;
            self.arrow_shake = 7;
        }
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

/// java: EntityArrow.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityArrow, tag: *NBTTagCompound) void {
    tag.setShort("xTile", java.int.i2s(self.x_tile)) catch @panic("OOM");
    tag.setShort("yTile", java.int.i2s(self.y_tile)) catch @panic("OOM");
    tag.setShort("zTile", java.int.i2s(self.z_tile)) catch @panic("OOM");
    tag.setByte("inTile", java.int.i2b(self.in_tile)) catch @panic("OOM");
    tag.setByte("inData", java.int.i2b(self.field_28019_h)) catch @panic("OOM");
    tag.setByte("shake", java.int.i2b(self.arrow_shake)) catch @panic("OOM");
    tag.setByte("inGround", @intFromBool(self.in_ground)) catch @panic("OOM");
    tag.setBoolean("player", self.does_arrow_belong_to_player) catch @panic("OOM");
}

/// java: EntityArrow.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityArrow, tag: *NBTTagCompound) void {
    self.x_tile = tag.getShort("xTile");
    self.y_tile = tag.getShort("yTile");
    self.z_tile = tag.getShort("zTile");
    self.in_tile = @as(i32, tag.getByte("inTile")) & 255;
    self.field_28019_h = @as(i32, tag.getByte("inData")) & 255;
    self.arrow_shake = @as(i32, tag.getByte("shake")) & 255;
    self.in_ground = tag.getByte("inGround") == 1;
    self.does_arrow_belong_to_player = tag.getBoolean("player");
}

/// java: EntityArrow.onCollideWithPlayer(LEntityPlayer;)V
pub fn onCollideWithPlayer(self: *EntityArrow, player: *EntityPlayer) void {
    const e = &self.base;
    const world = e.world_obj.?;
    if (!world.multiplayer_world) {
        if (self.in_ground and self.does_arrow_belong_to_player and self.arrow_shake <= 0) {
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
}

/// java: EntityArrow.getShadowSize()F
pub fn getShadowSize(_: *EntityArrow) f32 {
    return 0.0;
}
