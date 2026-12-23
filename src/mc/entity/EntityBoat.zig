const java = @import("java");
const oop = java.oop;

const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const Items = @import("../item/Items.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityPlayer = @import("EntityPlayer.zig");

const EntityBoat = @This();

pub const Base = Entity;

base: Entity,
boat_current_damage: i32 = 0,
boat_time_since_hit: i32 = 0,
boat_rock_direction: i32 = 0,
field_9394_d: i32 = 0,
field_9393_e: f64 = 0,
field_9392_f: f64 = 0,
field_9391_g: f64 = 0,
field_9390_h: f64 = 0,
field_9389_i: f64 = 0,
field_9388_j: f64 = 0,
field_9387_k: f64 = 0,
field_9386_l: f64 = 0,

/// java: EntityBoat.<init>(LWorld;)V
pub fn initWorld(world: *World) *EntityBoat {
    const self = world.gpa.create(EntityBoat) catch @panic("OOM");
    self.* = .{ .base = undefined };
    Entity.init(&self.base, .boat, world);
    self.boat_current_damage = 0;
    self.boat_time_since_hit = 0;
    self.boat_rock_direction = 1;
    self.base.prevent_entity_spawning = true;
    self.base.setSize(1.5, 0.6);
    self.base.y_offset = self.base.height / 2.0;
    return self;
}

pub fn destroy(self: *EntityBoat) void {
    const gpa = self.base.gpa;
    self.base.deinit();
    gpa.destroy(self);
}

/// java: EntityBoat.canTriggerWalking()Z
pub fn canTriggerWalking(_: *EntityBoat) bool {
    return false;
}

/// java: EntityBoat.entityInit()V
pub fn entityInit(_: *EntityBoat) void {}

/// java: EntityBoat.getCollisionBox(LEntity;)LAxisAlignedBB;
pub fn getCollisionBox(_: *EntityBoat, other: *Entity) ?*AxisAlignedBB {
    return &other.bounding_box;
}

/// java: EntityBoat.getBoundingBox()LAxisAlignedBB;
pub fn getBoundingBox(self: *EntityBoat) ?*AxisAlignedBB {
    return &self.base.bounding_box;
}

/// java: EntityBoat.canBePushed()Z
pub fn canBePushed(_: *EntityBoat) bool {
    return true;
}

/// java: EntityBoat.<init>(LWorld;DDD)V
pub fn init(world: *World, x: f64, y: f64, z: f64) *EntityBoat {
    const self = initWorld(world);
    self.base.setPosition(x, y + @as(f64, self.base.y_offset), z);
    self.base.motion_x = 0.0;
    self.base.motion_y = 0.0;
    self.base.motion_z = 0.0;
    self.base.prev_pos_x = x;
    self.base.prev_pos_y = y;
    self.base.prev_pos_z = z;
    return self;
}

/// java: EntityBoat.getMountedYOffset()D
pub fn getMountedYOffset(self: *EntityBoat) f64 {
    return @as(f64, self.base.height) * 0.0 - @as(f64, @as(f32, 0.3));
}

/// java: EntityBoat.attackEntityFrom(LEntity;I)Z
pub fn attackEntityFrom(self: *EntityBoat, _: ?*Entity, damage: i32) bool {
    const e = &self.base;
    if (!e.world_obj.?.isMultiplayerWorld() and !e.is_dead) {
        self.boat_rock_direction = 0 -% self.boat_rock_direction;
        self.boat_time_since_hit = 10;
        self.boat_current_damage +%= damage *% 10;
        e.setBeenAttacked();
        if (self.boat_current_damage > 40) {
            if (e.ridden_by_entity) |rider| {
                oop.virtual(Entity, "mountEntity", rider, .{e});
            }

            self.dropPieces();
            e.setEntityDead();
        }

        return true;
    } else {
        return true;
    }
}

// The two drop loops that attackEntityFrom and onUpdate both spell out.
fn dropPieces(self: *EntityBoat) void {
    var i: i32 = 0;
    while (i < 3) : (i += 1) {
        _ = self.base.dropItemWithOffset(Blocks.id.planks, 1, 0.0);
    }

    i = 0;
    while (i < 2) : (i += 1) {
        _ = self.base.dropItemWithOffset(Items.id.stick, 1, 0.0);
    }
}

/// java: EntityBoat.performHurtAnimation()V
pub fn performHurtAnimation(self: *EntityBoat) void {
    self.boat_rock_direction = 0 -% self.boat_rock_direction;
    self.boat_time_since_hit = 10;
    self.boat_current_damage +%= self.boat_current_damage *% 10;
}

/// java: EntityBoat.canBeCollidedWith()Z
pub fn canBeCollidedWith(self: *EntityBoat) bool {
    return !self.base.is_dead;
}

/// java: EntityBoat.setPositionAndRotation2(DDDFFI)V
pub fn setPositionAndRotation2(self: *EntityBoat, x: f64, y: f64, z: f64, yaw: f32, pitch: f32, ticks: i32) void {
    self.field_9393_e = x;
    self.field_9392_f = y;
    self.field_9391_g = z;
    self.field_9390_h = yaw;
    self.field_9389_i = pitch;
    self.field_9394_d = ticks +% 4;
    self.base.motion_x = self.field_9388_j;
    self.base.motion_y = self.field_9387_k;
    self.base.motion_z = self.field_9386_l;
}

/// java: EntityBoat.setVelocity(DDD)V
pub fn setVelocity(self: *EntityBoat, x: f64, y: f64, z: f64) void {
    self.base.motion_x = x;
    self.field_9388_j = x;
    self.base.motion_y = y;
    self.field_9387_k = y;
    self.base.motion_z = z;
    self.field_9386_l = z;
}

/// java: EntityBoat.onUpdate()V
pub fn onUpdate(self: *EntityBoat) void {
    const e = &self.base;
    e.onUpdate();
    if (self.boat_time_since_hit > 0) {
        self.boat_time_since_hit -%= 1;
    }

    if (self.boat_current_damage > 0) {
        self.boat_current_damage -%= 1;
    }

    e.prev_pos_x = e.pos_x;
    e.prev_pos_y = e.pos_y;
    e.prev_pos_z = e.pos_z;
    const slices: i32 = 5;
    var submerged: f64 = 0.0;
    const world = e.world_obj.?;

    var i: i32 = 0;
    while (i < slices) : (i += 1) {
        const bb = &e.bounding_box;
        const low = bb.min_y + (bb.max_y - bb.min_y) * @as(f64, @floatFromInt(i + 0)) / @as(f64, @floatFromInt(slices)) - 0.125;
        const high = bb.min_y + (bb.max_y - bb.min_y) * @as(f64, @floatFromInt(i + 1)) / @as(f64, @floatFromInt(slices)) - 0.125;
        const slice = AxisAlignedBB.getBoundingBoxFromPool(bb.min_x, low, bb.min_z, bb.max_x, high, bb.max_z);
        if (world.isAABBInMaterial(slice, Material.water)) {
            submerged += 1.0 / @as(f64, @floatFromInt(slices));
        }
    }

    if (world.isMultiplayerWorld()) {
        if (self.field_9394_d > 0) {
            const ticks: f64 = @floatFromInt(self.field_9394_d);
            const x = e.pos_x + (self.field_9393_e - e.pos_x) / ticks;
            const y = e.pos_y + (self.field_9392_f - e.pos_y) / ticks;
            const z = e.pos_z + (self.field_9391_g - e.pos_z) / ticks;

            var turn = self.field_9390_h - @as(f64, e.rotation_yaw);
            while (turn < -180.0) {
                turn += 360.0;
            }

            while (turn >= 180.0) {
                turn -= 360.0;
            }

            e.rotation_yaw = @floatCast(@as(f64, e.rotation_yaw) + turn / ticks);
            e.rotation_pitch = @floatCast(@as(f64, e.rotation_pitch) + (self.field_9389_i - @as(f64, e.rotation_pitch)) / ticks);
            self.field_9394_d -%= 1;
            e.setPosition(x, y, z);
            e.setRotation(e.rotation_yaw, e.rotation_pitch);
        } else {
            const x = e.pos_x + e.motion_x;
            const y = e.pos_y + e.motion_y;
            const z = e.pos_z + e.motion_z;
            e.setPosition(x, y, z);
            if (e.on_ground) {
                e.motion_x *= 0.5;
                e.motion_y *= 0.5;
                e.motion_z *= 0.5;
            }

            e.motion_x *= @as(f64, @as(f32, 0.99));
            e.motion_y *= @as(f64, @as(f32, 0.95));
            e.motion_z *= @as(f64, @as(f32, 0.99));
        }
    } else {
        if (submerged < 1.0) {
            const lift = submerged * 2.0 - 1.0;
            e.motion_y += @as(f64, @as(f32, 0.04)) * lift;
        } else {
            if (e.motion_y < 0.0) {
                e.motion_y /= 2.0;
            }

            e.motion_y += @as(f64, @as(f32, 0.007));
        }

        if (e.ridden_by_entity) |rider| {
            e.motion_x += rider.motion_x * 0.2;
            e.motion_z += rider.motion_z * 0.2;
        }

        const limit: f64 = 0.4;
        if (e.motion_x < -limit) {
            e.motion_x = -limit;
        }

        if (e.motion_x > limit) {
            e.motion_x = limit;
        }

        if (e.motion_z < -limit) {
            e.motion_z = -limit;
        }

        if (e.motion_z > limit) {
            e.motion_z = limit;
        }

        if (e.on_ground) {
            e.motion_x *= 0.5;
            e.motion_y *= 0.5;
            e.motion_z *= 0.5;
        }

        e.moveEntity(e.motion_x, e.motion_y, e.motion_z);
        const speed = java.Math.sqrt(e.motion_x * e.motion_x + e.motion_z * e.motion_z);
        if (speed > 0.15) {
            const cos = java.Math.cos(@as(f64, e.rotation_yaw) * java.Math.PI / 180.0);
            const sin = java.Math.sin(@as(f64, e.rotation_yaw) * java.Math.PI / 180.0);

            var n: i32 = 0;
            while (@as(f64, @floatFromInt(n)) < 1.0 + speed * 60.0) : (n +%= 1) {
                const along: f64 = e.rand.nextFloat() * 2.0 - 1.0;
                const side = @as(f64, @floatFromInt(e.rand.nextIntBound(2) * 2 - 1)) * 0.7;
                if (e.rand.nextBoolean()) {
                    const x = e.pos_x - cos * along * 0.8 + sin * side;
                    const z = e.pos_z - sin * along * 0.8 - cos * side;
                    world.spawnParticle("splash", x, e.pos_y - 0.125, z, e.motion_x, e.motion_y, e.motion_z);
                } else {
                    const x = e.pos_x + cos + sin * along * 0.7;
                    const z = e.pos_z + sin - cos * along * 0.7;
                    world.spawnParticle("splash", x, e.pos_y - 0.125, z, e.motion_x, e.motion_y, e.motion_z);
                }
            }
        }

        if (e.is_collided_horizontally and speed > 0.15) {
            if (!world.isMultiplayerWorld()) {
                e.setEntityDead();
                self.dropPieces();
            }
        } else {
            e.motion_x *= @as(f64, @as(f32, 0.99));
            e.motion_y *= @as(f64, @as(f32, 0.95));
            e.motion_z *= @as(f64, @as(f32, 0.99));
        }

        e.rotation_pitch = 0.0;
        var heading: f64 = e.rotation_yaw;
        const back_x = e.prev_pos_x - e.pos_x;
        const back_z = e.prev_pos_z - e.pos_z;
        if (back_x * back_x + back_z * back_z > 0.001) {
            heading = @as(f32, @floatCast(java.Math.atan2(back_z, back_x) * 180.0 / java.Math.PI));
        }

        var turn = heading - @as(f64, e.rotation_yaw);
        while (turn >= 180.0) {
            turn -= 360.0;
        }

        while (turn < -180.0) {
            turn += 360.0;
        }

        if (turn > 20.0) {
            turn = 20.0;
        }

        if (turn < -20.0) {
            turn = -20.0;
        }

        e.rotation_yaw = @floatCast(@as(f64, e.rotation_yaw) + turn);
        e.setRotation(e.rotation_yaw, e.rotation_pitch);
        const grow: f64 = @as(f32, 0.2);
        const near = world.getEntitiesWithinAABBExcludingEntity(e, e.bounding_box.expand(grow, 0.0, grow));
        if (near.len > 0) {
            var k: usize = 0;
            while (k < near.len) : (k += 1) {
                const other = near[k];
                if (other != e.ridden_by_entity and oop.virtual(Entity, "canBePushed", other, .{}) and oop.instanceOf(EntityBoat, other)) {
                    oop.virtual(Entity, "applyEntityCollision", other, .{e});
                }
            }
        }

        var corner: i32 = 0;
        while (corner < 4) : (corner += 1) {
            const x = MathHelper.floorDouble(e.pos_x + (@as(f64, @floatFromInt(@rem(corner, 2))) - 0.5) * 0.8);
            const y = MathHelper.floorDouble(e.pos_y);
            const z = MathHelper.floorDouble(e.pos_z + (@as(f64, @floatFromInt(@divTrunc(corner, 2))) - 0.5) * 0.8);
            if (world.getBlockId(x, y, z) == Blocks.id.snow) {
                _ = world.setBlockWithNotify(x, y, z, 0);
            }
        }

        if (e.ridden_by_entity != null and e.ridden_by_entity.?.is_dead) {
            e.ridden_by_entity = null;
        }
    }
}

/// java: EntityBoat.updateRiderPosition()V
pub fn updateRiderPosition(self: *EntityBoat) void {
    const e = &self.base;
    if (e.ridden_by_entity) |rider| {
        const dx = java.Math.cos(@as(f64, e.rotation_yaw) * java.Math.PI / 180.0) * 0.4;
        const dz = java.Math.sin(@as(f64, e.rotation_yaw) * java.Math.PI / 180.0) * 0.4;
        rider.setPosition(e.pos_x + dx, e.pos_y + self.getMountedYOffset() + oop.virtual(Entity, "getYOffset", rider, .{}), e.pos_z + dz);
    }
}

/// java: EntityBoat.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(_: *EntityBoat, _: *NBTTagCompound) void {}

/// java: EntityBoat.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(_: *EntityBoat, _: *NBTTagCompound) void {}

/// java: EntityBoat.getShadowSize()F
pub fn getShadowSize(_: *EntityBoat) f32 {
    return 0.0;
}

/// java: EntityBoat.interact(LEntityPlayer;)Z
pub fn interact(self: *EntityBoat, player: *EntityPlayer) bool {
    const e = &self.base;
    const player_entity = oop.cast(Entity, player);
    if (e.ridden_by_entity != null and oop.instanceOf(EntityPlayer, e.ridden_by_entity.?) and e.ridden_by_entity != player_entity) {
        return true;
    } else {
        if (!e.world_obj.?.isMultiplayerWorld()) {
            oop.virtual(Entity, "mountEntity", player_entity, .{e});
        }

        return true;
    }
}
