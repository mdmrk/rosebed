const java = @import("java");
const oop = java.oop;

const Material = @import("../block/Material.zig");
const Items = @import("../item/Items.zig");
const ItemStack = @import("../item/ItemStack.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const StatList = @import("../stats/StatList.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const MathHelper = @import("../util/MathHelper.zig");
const MovingObjectPosition = @import("../util/MovingObjectPosition.zig");
const Vec3D = @import("../util/Vec3D.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityItem = @import("EntityItem.zig");
const EntityPlayer = @import("EntityPlayer.zig");

const EntityFish = @This();

pub const Base = Entity;

const pi_f: f32 = @floatCast(java.Math.PI);

base: Entity,
x_tile: i32 = -1,
y_tile: i32 = -1,
z_tile: i32 = -1,
in_tile: i32 = 0,
in_ground: bool = false,
shake: i32 = 0,
angler: ?*EntityPlayer = null,
ticks_in_ground: i32 = 0,
ticks_in_air: i32 = 0,
ticks_catchable: i32 = 0,
bobber: ?*Entity = null,
field_6388_l: i32 = 0,
field_6387_m: f64 = 0,
field_6386_n: f64 = 0,
field_6385_o: f64 = 0,
field_6384_p: f64 = 0,
field_6383_q: f64 = 0,
velocity_x: f64 = 0,
velocity_y: f64 = 0,
velocity_z: f64 = 0,

fn alloc(world: *World) *EntityFish {
    const self = world.gpa.create(EntityFish) catch @panic("OOM");
    self.* = .{ .base = undefined };
    Entity.init(&self.base, .fish, world);
    return self;
}

pub fn destroy(self: *EntityFish) void {
    const gpa = self.base.gpa;
    self.base.deinit();
    gpa.destroy(self);
}

/// java: EntityFish.<init>(LWorld;)V
pub fn initWorld(world: *World) *EntityFish {
    const self = alloc(world);
    self.base.setSize(0.25, 0.25);
    self.base.ignore_frustum_check = true;
    return self;
}

/// java: EntityFish.<init>(LWorld;DDD)V
pub fn initAt(world: *World, x: f64, y: f64, z: f64) *EntityFish {
    const self = initWorld(world);
    self.base.setPosition(x, y, z);
    self.base.ignore_frustum_check = true;
    return self;
}

/// java: EntityFish.<init>(LWorld;LEntityPlayer;)V
pub fn init(world: *World, player: *EntityPlayer) *EntityFish {
    const self = alloc(world);
    const e = &self.base;
    e.ignore_frustum_check = true;
    self.angler = player;
    player.fish_entity = self;
    e.setSize(0.25, 0.25);
    const p = oop.cast(Entity, player);
    e.setLocationAndAngles(p.pos_x, p.pos_y + 1.62 - @as(f64, p.y_offset), p.pos_z, p.rotation_yaw, p.rotation_pitch);
    e.pos_x -= @as(f64, MathHelper.cos(e.rotation_yaw / 180.0 * pi_f) * 0.16);
    e.pos_y -= @as(f64, @as(f32, 0.1));
    e.pos_z -= @as(f64, MathHelper.sin(e.rotation_yaw / 180.0 * pi_f) * 0.16);
    e.setPosition(e.pos_x, e.pos_y, e.pos_z);
    e.y_offset = 0.0;
    const speed: f32 = 0.4;
    e.motion_x = -MathHelper.sin(e.rotation_yaw / 180.0 * pi_f) * MathHelper.cos(e.rotation_pitch / 180.0 * pi_f) * speed;
    e.motion_z = MathHelper.cos(e.rotation_yaw / 180.0 * pi_f) * MathHelper.cos(e.rotation_pitch / 180.0 * pi_f) * speed;
    e.motion_y = -MathHelper.sin(e.rotation_pitch / 180.0 * pi_f) * speed;
    self.func_4042_a(e.motion_x, e.motion_y, e.motion_z, 1.5, 1.0);
    return self;
}

/// java: EntityFish.entityInit()V
pub fn entityInit(_: *EntityFish) void {}

/// java: EntityFish.isInRangeToRenderDist(D)Z
pub fn isInRangeToRenderDist(self: *EntityFish, distance: f64) bool {
    var range = self.base.bounding_box.getAverageEdgeLength() * 4.0;
    range *= 64.0;
    return distance < range * range;
}

/// java: EntityFish.func_4042_a(DDDFF)V
pub fn func_4042_a(self: *EntityFish, x_in: f64, y_in: f64, z_in: f64, speed: f32, spread: f32) void {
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
    e.rotation_yaw = @floatCast(java.Math.atan2(x, z) * 180.0 / @as(f64, pi_f));
    e.prev_rotation_yaw = e.rotation_yaw;
    e.rotation_pitch = @floatCast(java.Math.atan2(y, @as(f64, flat)) * 180.0 / @as(f64, pi_f));
    e.prev_rotation_pitch = e.rotation_pitch;
    self.ticks_in_ground = 0;
}

/// java: EntityFish.setPositionAndRotation2(DDDFFI)V
pub fn setPositionAndRotation2(self: *EntityFish, x: f64, y: f64, z: f64, yaw: f32, pitch: f32, ticks: i32) void {
    self.field_6387_m = x;
    self.field_6386_n = y;
    self.field_6385_o = z;
    self.field_6384_p = yaw;
    self.field_6383_q = pitch;
    self.field_6388_l = ticks;
    self.base.motion_x = self.velocity_x;
    self.base.motion_y = self.velocity_y;
    self.base.motion_z = self.velocity_z;
}

/// java: EntityFish.setVelocity(DDD)V
pub fn setVelocity(self: *EntityFish, x: f64, y: f64, z: f64) void {
    self.base.motion_x = x;
    self.velocity_x = x;
    self.base.motion_y = y;
    self.velocity_y = y;
    self.base.motion_z = z;
    self.velocity_z = z;
}

/// java: EntityFish.onUpdate()V
pub fn onUpdate(self: *EntityFish) void {
    const e = &self.base;
    e.onUpdate();
    if (self.field_6388_l > 0) {
        const ticks: f64 = @floatFromInt(self.field_6388_l);
        const x = e.pos_x + (self.field_6387_m - e.pos_x) / ticks;
        const y = e.pos_y + (self.field_6386_n - e.pos_y) / ticks;
        const z = e.pos_z + (self.field_6385_o - e.pos_z) / ticks;

        var turn = self.field_6384_p - @as(f64, e.rotation_yaw);
        while (turn < -180.0) {
            turn += 360.0;
        }

        while (turn >= 180.0) {
            turn -= 360.0;
        }

        e.rotation_yaw = @floatCast(@as(f64, e.rotation_yaw) + turn / ticks);
        e.rotation_pitch = @floatCast(@as(f64, e.rotation_pitch) + (self.field_6383_q - @as(f64, e.rotation_pitch)) / ticks);
        self.field_6388_l -%= 1;
        e.setPosition(x, y, z);
        e.setRotation(e.rotation_yaw, e.rotation_pitch);
        return;
    }

    const world = e.world_obj.?;
    if (!world.isMultiplayerWorld()) {
        const angler = self.angler.?;
        const player = oop.cast(Entity, angler);
        const held = angler.getCurrentEquippedItem();
        if (player.is_dead or !oop.virtual(Entity, "isEntityAlive", player, .{}) or held == null or held.?.item_id != Items.id.fishingRod or e.getDistanceSqToEntity(player) > 1024.0) {
            e.setEntityDead();
            angler.fish_entity = null;
            return;
        }

        if (self.bobber) |bobber| {
            if (!bobber.is_dead) {
                e.pos_x = bobber.pos_x;
                e.pos_y = bobber.bounding_box.min_y + @as(f64, bobber.height) * 0.8;
                e.pos_z = bobber.pos_z;
                return;
            }

            self.bobber = null;
        }
    }

    if (self.shake > 0) {
        self.shake -%= 1;
    }

    if (self.in_ground) {
        const id = world.getBlockId(self.x_tile, self.y_tile, self.z_tile);
        if (id == self.in_tile) {
            self.ticks_in_ground +%= 1;
            if (self.ticks_in_ground == 1200) {
                e.setEntityDead();
            }

            return;
        }

        self.in_ground = false;
        e.motion_x *= @as(f64, e.rand.nextFloat() * 0.2);
        e.motion_y *= @as(f64, e.rand.nextFloat() * 0.2);
        e.motion_z *= @as(f64, e.rand.nextFloat() * 0.2);
        self.ticks_in_ground = 0;
        self.ticks_in_air = 0;
    } else {
        self.ticks_in_air +%= 1;
    }

    var from = Vec3D.createVector(e.pos_x, e.pos_y, e.pos_z);
    var to = Vec3D.createVector(e.pos_x + e.motion_x, e.pos_y + e.motion_y, e.pos_z + e.motion_z);
    var hit: ?MovingObjectPosition = world.rayTraceBlocks(from, to);
    from = Vec3D.createVector(e.pos_x, e.pos_y, e.pos_z);
    to = Vec3D.createVector(e.pos_x + e.motion_x, e.pos_y + e.motion_y, e.pos_z + e.motion_z);
    if (hit) |h| {
        to = Vec3D.createVector(h.hit_vec.x_coord, h.hit_vec.y_coord, h.hit_vec.z_coord);
    }

    var struck: ?*Entity = null;
    const near = world.getEntitiesWithinAABBExcludingEntity(e, e.bounding_box.addCoord(e.motion_x, e.motion_y, e.motion_z).expand(1.0, 1.0, 1.0));
    var nearest: f64 = 0.0;
    const angler_entity: ?*Entity = if (self.angler) |a| oop.cast(Entity, a) else null;

    var i: usize = 0;
    while (i < near.len) : (i += 1) {
        const other = near[i];
        if (oop.virtual(Entity, "canBeCollidedWith", other, .{}) and (other != angler_entity or self.ticks_in_air >= 5)) {
            const grow: f64 = @as(f32, 0.3);
            const box = other.bounding_box.expand(grow, grow, grow);
            if (box.calculateIntercept(from, to)) |intercept| {
                const distance = from.distanceTo(intercept.hit_vec);
                if (distance < nearest or nearest == 0.0) {
                    struck = other;
                    nearest = distance;
                }
            }
        }
    }

    if (struck) |target| {
        hit = .initEntity(target);
    }

    if (hit) |h| {
        if (h.entity_hit) |target| {
            if (oop.virtual(Entity, "attackEntityFrom", target, .{ angler_entity, 0 })) {
                self.bobber = target;
            }
        } else {
            self.in_ground = true;
        }
    }

    if (!self.in_ground) {
        self.drift(world);
    }
}

// The last block of onUpdate, split off only to keep the function readable.
fn drift(self: *EntityFish, world: *World) void {
    const e = &self.base;
    e.moveEntity(e.motion_x, e.motion_y, e.motion_z);
    const flat = MathHelper.sqrtDouble(e.motion_x * e.motion_x + e.motion_z * e.motion_z);
    e.rotation_yaw = @floatCast(java.Math.atan2(e.motion_x, e.motion_z) * 180.0 / @as(f64, pi_f));

    e.rotation_pitch = @floatCast(java.Math.atan2(e.motion_y, @as(f64, flat)) * 180.0 / @as(f64, pi_f));
    while (e.rotation_pitch - e.prev_rotation_pitch < -180.0) {
        e.prev_rotation_pitch -= 360.0;
    }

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
    var drag: f32 = 0.92;
    if (e.on_ground or e.is_collided_horizontally) {
        drag = 0.5;
    }

    const slices: i32 = 5;
    var submerged: f64 = 0.0;

    var i: i32 = 0;
    while (i < slices) : (i += 1) {
        const bb = &e.bounding_box;
        const low = bb.min_y + (bb.max_y - bb.min_y) * @as(f64, @floatFromInt(i + 0)) / @as(f64, @floatFromInt(slices)) - 0.125 + 0.125;
        const high = bb.min_y + (bb.max_y - bb.min_y) * @as(f64, @floatFromInt(i + 1)) / @as(f64, @floatFromInt(slices)) - 0.125 + 0.125;
        const slice = AxisAlignedBB.getBoundingBoxFromPool(bb.min_x, low, bb.min_z, bb.max_x, high, bb.max_z);
        if (world.isAABBInMaterial(slice, Material.water)) {
            submerged += 1.0 / @as(f64, @floatFromInt(slices));
        }
    }

    if (submerged > 0.0) {
        if (self.ticks_catchable > 0) {
            self.ticks_catchable -%= 1;
        } else {
            var odds: i32 = 500;
            if (world.canBlockBeRainedOn(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y) +% 1, MathHelper.floorDouble(e.pos_z))) {
                odds = 300;
            }

            if (e.rand.nextIntBound(odds) == 0) {
                self.bite(world);
            }
        }
    }

    if (self.ticks_catchable > 0) {
        const a = e.rand.nextFloat();
        const b = e.rand.nextFloat();
        const c = e.rand.nextFloat();
        e.motion_y -= @as(f64, a * b * c) * 0.2;
    }

    const lift = submerged * 2.0 - 1.0;
    e.motion_y += @as(f64, @as(f32, 0.04)) * lift;
    if (submerged > 0.0) {
        drag = @floatCast(@as(f64, drag) * 0.9);
        e.motion_y *= 0.8;
    }

    e.motion_x *= @as(f64, drag);
    e.motion_y *= @as(f64, drag);
    e.motion_z *= @as(f64, drag);
    e.setPosition(e.pos_x, e.pos_y, e.pos_z);
}

// The splash of a fish taking the hook, also part of onUpdate.
fn bite(self: *EntityFish, world: *World) void {
    const e = &self.base;
    self.ticks_catchable = e.rand.nextIntBound(30) + 10;
    e.motion_y -= @as(f64, @as(f32, 0.2));
    const first = e.rand.nextFloat();
    const second = e.rand.nextFloat();
    world.playSoundAtEntity(e, "random.splash", 0.25, 1.0 + (first - second) * 0.4);
    const surface: f32 = @floatFromInt(MathHelper.floorDouble(e.bounding_box.min_y));

    var i: i32 = 0;
    while (@as(f32, @floatFromInt(i)) < 1.0 + e.width * 20.0) : (i +%= 1) {
        const dx = (e.rand.nextFloat() * 2.0 - 1.0) * e.width;
        const dz = (e.rand.nextFloat() * 2.0 - 1.0) * e.width;
        const rise: f64 = e.rand.nextFloat() * 0.2;
        world.spawnParticle("bubble", e.pos_x + @as(f64, dx), @as(f64, surface + 1.0), e.pos_z + @as(f64, dz), e.motion_x, e.motion_y - rise, e.motion_z);
    }

    i = 0;
    while (@as(f32, @floatFromInt(i)) < 1.0 + e.width * 20.0) : (i +%= 1) {
        const dx = (e.rand.nextFloat() * 2.0 - 1.0) * e.width;
        const dz = (e.rand.nextFloat() * 2.0 - 1.0) * e.width;
        world.spawnParticle("splash", e.pos_x + @as(f64, dx), @as(f64, surface + 1.0), e.pos_z + @as(f64, dz), e.motion_x, e.motion_y, e.motion_z);
    }
}

/// java: EntityFish.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityFish, tag: *NBTTagCompound) void {
    tag.setShort("xTile", @truncate(self.x_tile)) catch @panic("OOM");
    tag.setShort("yTile", @truncate(self.y_tile)) catch @panic("OOM");
    tag.setShort("zTile", @truncate(self.z_tile)) catch @panic("OOM");
    tag.setByte("inTile", @truncate(self.in_tile)) catch @panic("OOM");
    tag.setByte("shake", @truncate(self.shake)) catch @panic("OOM");
    tag.setByte("inGround", @intFromBool(self.in_ground)) catch @panic("OOM");
}

/// java: EntityFish.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityFish, tag: *NBTTagCompound) void {
    self.x_tile = tag.getShort("xTile");
    self.y_tile = tag.getShort("yTile");
    self.z_tile = tag.getShort("zTile");
    self.in_tile = @as(u8, @bitCast(tag.getByte("inTile")));
    self.shake = @as(u8, @bitCast(tag.getByte("shake")));
    self.in_ground = tag.getByte("inGround") == 1;
}

/// java: EntityFish.getShadowSize()F
pub fn getShadowSize(_: *EntityFish) f32 {
    return 0.0;
}

/// java: EntityFish.catchFish()I
pub fn catchFish(self: *EntityFish) i32 {
    const e = &self.base;
    const angler = self.angler.?;
    var result: i32 = 0;
    if (self.bobber) |bobber| {
        const player = oop.cast(Entity, angler);
        const dx = player.pos_x - e.pos_x;
        const dy = player.pos_y - e.pos_y;
        const dz = player.pos_z - e.pos_z;
        const distance: f64 = MathHelper.sqrtDouble(dx * dx + dy * dy + dz * dz);
        const pull: f64 = 0.1;
        bobber.motion_x += dx * pull;
        bobber.motion_y += dy * pull + @as(f64, MathHelper.sqrtDouble(distance)) * 0.08;
        bobber.motion_z += dz * pull;
        result = 3;
    } else if (self.ticks_catchable > 0) {
        const world = e.world_obj.?;
        const item = EntityItem.create(world, e.pos_x, e.pos_y, e.pos_z, ItemStack.init(Items.id.fishRaw, 1, 0));
        const player = oop.cast(Entity, angler);
        const dx = player.pos_x - e.pos_x;
        const dy = player.pos_y - e.pos_y;
        const dz = player.pos_z - e.pos_z;
        const distance: f64 = MathHelper.sqrtDouble(dx * dx + dy * dy + dz * dz);
        const pull: f64 = 0.1;
        item.base.motion_x = dx * pull;
        item.base.motion_y = dy * pull + @as(f64, MathHelper.sqrtDouble(distance)) * 0.08;
        item.base.motion_z = dz * pull;
        _ = world.entityJoinedWorld(&item.base);
        oop.virtual(EntityPlayer, "addStat", angler, .{ StatList.fishCaughtStat, 1 });
        result = 1;
    }

    if (self.in_ground) {
        result = 2;
    }

    e.setEntityDead();
    angler.fish_entity = null;
    return result;
}
