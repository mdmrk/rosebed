const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const BlockRail = @import("../block/BlockRail.zig");
const Blocks = @import("../block/Blocks.zig");
const IInventory = @import("../item/IInventory.zig");
const ItemStack = @import("../item/ItemStack.zig");
const Items = @import("../item/Items.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const NBTTagList = @import("../nbt/NBTTagList.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Vec3D = @import("../util/Vec3D.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityItem = @import("EntityItem.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityPlayer = @import("EntityPlayer.zig");

const EntityMinecart = @This();

pub const Base = Entity;

base: Entity,
// Stacks made here come from the world's allocator and are never freed, as for TileEntityChest.
cargo_items: [36]?*ItemStack = @splat(null),
// The length of the Java array, 36 until readEntityFromNBT replaces it.
length: usize = 36,
minecart_current_damage: i32 = 0,
minecart_time_since_hit: i32 = 0,
minecart_rock_direction: i32 = 1,
field_856_i: bool = false,
minecart_type: i32 = 0,
fuel: i32 = 0,
push_x: f64 = 0,
push_z: f64 = 0,
field_9415_k: i32 = 0,
field_9414_l: f64 = 0,
field_9413_m: f64 = 0,
field_9412_n: f64 = 0,
field_9411_o: f64 = 0,
field_9410_p: f64 = 0,
field_9409_q: f64 = 0,
field_9408_r: f64 = 0,
field_9407_s: f64 = 0,

/// java: EntityMinecart.<clinit>()V
const field_855_j = [10][2][3]i32{
    .{ .{ 0, 0, -1 }, .{ 0, 0, 1 } },
    .{ .{ -1, 0, 0 }, .{ 1, 0, 0 } },
    .{ .{ -1, -1, 0 }, .{ 1, 0, 0 } },
    .{ .{ -1, 0, 0 }, .{ 1, -1, 0 } },
    .{ .{ 0, 0, -1 }, .{ 0, -1, 1 } },
    .{ .{ 0, -1, -1 }, .{ 0, 0, 1 } },
    .{ .{ 0, 0, 1 }, .{ 1, 0, 0 } },
    .{ .{ 0, 0, 1 }, .{ -1, 0, 0 } },
    .{ .{ 0, 0, -1 }, .{ -1, 0, 0 } },
    .{ .{ 0, 0, -1 }, .{ 1, 0, 0 } },
};

/// java: EntityMinecart.<init>(LWorld;)V
pub fn initWorld(world: *World) *EntityMinecart {
    const self = world.gpa.create(EntityMinecart) catch @panic("OOM");
    self.* = .{ .base = undefined };
    Entity.init(&self.base, .minecart, world);
    self.base.prevent_entity_spawning = true;
    self.base.setSize(0.98, 0.7);
    self.base.y_offset = self.base.height / 2.0;
    return self;
}

pub fn destroy(self: *EntityMinecart) void {
    const gpa = self.base.gpa;
    self.base.deinit();
    gpa.destroy(self);
}

/// java: EntityMinecart.canTriggerWalking()Z
pub fn canTriggerWalking(_: *EntityMinecart) bool {
    return false;
}

/// java: EntityMinecart.entityInit()V
pub fn entityInit(_: *EntityMinecart) void {}

/// java: EntityMinecart.getCollisionBox(LEntity;)LAxisAlignedBB;
pub fn getCollisionBox(_: *EntityMinecart, other: *Entity) ?*AxisAlignedBB {
    return &other.bounding_box;
}

/// java: EntityMinecart.getBoundingBox()LAxisAlignedBB;
pub fn getBoundingBox(_: *EntityMinecart) ?*AxisAlignedBB {
    return null;
}

/// java: EntityMinecart.canBePushed()Z
pub fn canBePushed(_: *EntityMinecart) bool {
    return true;
}

/// java: EntityMinecart.<init>(LWorld;DDDI)V
pub fn init(world: *World, x: f64, y: f64, z: f64, minecart_type: i32) *EntityMinecart {
    const self = initWorld(world);
    self.base.setPosition(x, y + @as(f64, self.base.y_offset), z);
    self.base.motion_x = 0.0;
    self.base.motion_y = 0.0;
    self.base.motion_z = 0.0;
    self.base.prev_pos_x = x;
    self.base.prev_pos_y = y;
    self.base.prev_pos_z = z;
    self.minecart_type = minecart_type;
    return self;
}

/// java: EntityMinecart.getMountedYOffset()D
pub fn getMountedYOffset(self: *EntityMinecart) f64 {
    return @as(f64, self.base.height) * 0.0 - @as(f64, @as(f32, 0.3));
}

/// java: EntityMinecart.attackEntityFrom(LEntity;I)Z
pub fn attackEntityFrom(self: *EntityMinecart, _: ?*Entity, damage: i32) bool {
    const e = &self.base;
    if (!e.world_obj.?.isMultiplayerWorld() and !e.is_dead) {
        self.minecart_rock_direction = 0 -% self.minecart_rock_direction;
        self.minecart_time_since_hit = 10;
        e.setBeenAttacked();
        self.minecart_current_damage +%= damage *% 10;
        if (self.minecart_current_damage > 40) {
            if (e.ridden_by_entity) |rider| {
                oop.virtual(Entity, "mountEntity", rider, .{e});
            }

            oop.virtual(Entity, "setEntityDead", e, .{});
            _ = e.dropItemWithOffset(Items.id.minecartEmpty, 1, 0.0);
            if (self.minecart_type == 1) {
                self.dropCargo();
                _ = e.dropItemWithOffset(Blocks.id.chest, 1, 0.0);
            } else if (self.minecart_type == 2) {
                _ = e.dropItemWithOffset(Blocks.id.stoneOvenIdle, 1, 0.0);
            }
        }

        return true;
    } else {
        return true;
    }
}

// The loop that attackEntityFrom and setEntityDead both spell out. The second pass finds the
// slots still filled with empty stacks and draws their three floats.
fn dropCargo(self: *EntityMinecart) void {
    const e = &self.base;
    var slot: i32 = 0;
    while (slot < self.getSizeInventory()) : (slot += 1) {
        const stack = self.getStackInSlot(slot) orelse continue;
        const dx: f32 = e.rand.nextFloat() * 0.8 + 0.1;
        const dy: f32 = e.rand.nextFloat() * 0.8 + 0.1;
        const dz: f32 = e.rand.nextFloat() * 0.8 + 0.1;

        while (stack.stack_size > 0) {
            var count = e.rand.nextIntBound(21) + 10;
            if (count > stack.stack_size) {
                count = stack.stack_size;
            }

            stack.stack_size -%= count;
            const world = e.world_obj.?;
            const item = EntityItem.create(world, e.pos_x + @as(f64, dx), e.pos_y + @as(f64, dy), e.pos_z + @as(f64, dz), .init(stack.item_id, count, stack.getItemDamage()));
            const spread: f32 = 0.05;
            item.base.motion_x = @as(f32, @floatCast(e.rand.nextGaussian())) * spread;
            item.base.motion_y = @as(f32, @floatCast(e.rand.nextGaussian())) * spread + @as(f32, 0.2);
            item.base.motion_z = @as(f32, @floatCast(e.rand.nextGaussian())) * spread;
            _ = world.entityJoinedWorld(oop.cast(Entity, item));
        }
    }
}

/// java: EntityMinecart.performHurtAnimation()V
pub fn performHurtAnimation(self: *EntityMinecart) void {
    std.debug.print("Animating hurt\n", .{});
    self.minecart_rock_direction = 0 -% self.minecart_rock_direction;
    self.minecart_time_since_hit = 10;
    self.minecart_current_damage +%= self.minecart_current_damage *% 10;
}

/// java: EntityMinecart.canBeCollidedWith()Z
pub fn canBeCollidedWith(self: *EntityMinecart) bool {
    return !self.base.is_dead;
}

/// java: EntityMinecart.setEntityDead()V
pub fn setEntityDead(self: *EntityMinecart) void {
    self.dropCargo();
    self.base.setEntityDead();
}

/// java: EntityMinecart.onUpdate()V
pub fn onUpdate(self: *EntityMinecart) void {
    const e = &self.base;
    if (self.minecart_time_since_hit > 0) {
        self.minecart_time_since_hit -%= 1;
    }

    if (self.minecart_current_damage > 0) {
        self.minecart_current_damage -%= 1;
    }

    const world = e.world_obj.?;
    if (world.isMultiplayerWorld() and self.field_9415_k > 0) {
        if (self.field_9415_k > 0) {
            const ticks: f64 = @floatFromInt(self.field_9415_k);
            const x = e.pos_x + (self.field_9414_l - e.pos_x) / ticks;
            const y = e.pos_y + (self.field_9413_m - e.pos_y) / ticks;
            const z = e.pos_z + (self.field_9412_n - e.pos_z) / ticks;

            var turn = self.field_9411_o - @as(f64, e.rotation_yaw);
            while (turn < -180.0) {
                turn += 360.0;
            }

            while (turn >= 180.0) {
                turn -= 360.0;
            }

            e.rotation_yaw = @floatCast(@as(f64, e.rotation_yaw) + turn / ticks);
            e.rotation_pitch = @floatCast(@as(f64, e.rotation_pitch) + (self.field_9410_p - @as(f64, e.rotation_pitch)) / ticks);
            self.field_9415_k -%= 1;
            e.setPosition(x, y, z);
            e.setRotation(e.rotation_yaw, e.rotation_pitch);
        } else {
            e.setPosition(e.pos_x, e.pos_y, e.pos_z);
            e.setRotation(e.rotation_yaw, e.rotation_pitch);
        }

        return;
    }

    e.prev_pos_x = e.pos_x;
    e.prev_pos_y = e.pos_y;
    e.prev_pos_z = e.pos_z;
    e.motion_y -= @as(f64, @as(f32, 0.04));
    const x = MathHelper.floorDouble(e.pos_x);
    var y = MathHelper.floorDouble(e.pos_y);
    const z = MathHelper.floorDouble(e.pos_z);
    if (BlockRail.isRailBlockAt(world, x, y -% 1, z)) {
        y -%= 1;
    }

    const limit: f64 = 0.4;
    var burning = false;
    const slope: f64 = 1.0 / 128.0;
    const id = world.getBlockId(x, y, z);
    if (BlockRail.isRailBlock(id)) {
        const before = self.func_514_g(e.pos_x, e.pos_y, e.pos_z);
        var meta = world.getBlockMetadata(x, y, z);
        e.pos_y = @floatFromInt(y);
        var boost = false;
        var brake = false;
        if (id == Blocks.id.railPowered) {
            boost = (meta & 8) != 0;
            brake = !boost;
        }

        if (oop.cast(BlockRail, Block.blocksList[@intCast(id)].?).getIsPowered()) {
            meta &= 7;
        }

        if (meta >= 2 and meta <= 5) {
            e.pos_y = @floatFromInt(y +% 1);
        }

        if (meta == 2) {
            e.motion_x -= slope;
        }

        if (meta == 3) {
            e.motion_x += slope;
        }

        if (meta == 4) {
            e.motion_z += slope;
        }

        if (meta == 5) {
            e.motion_z -= slope;
        }

        const ends = field_855_j[@intCast(meta)];
        var dir_x: f64 = @floatFromInt(ends[1][0] - ends[0][0]);
        var dir_z: f64 = @floatFromInt(ends[1][2] - ends[0][2]);
        const dir_len = java.Math.sqrt(dir_x * dir_x + dir_z * dir_z);
        const along = e.motion_x * dir_x + e.motion_z * dir_z;
        if (along < 0.0) {
            dir_x = -dir_x;
            dir_z = -dir_z;
        }

        var speed = java.Math.sqrt(e.motion_x * e.motion_x + e.motion_z * e.motion_z);
        e.motion_x = speed * dir_x / dir_len;
        e.motion_z = speed * dir_z / dir_len;
        if (brake) {
            const braking = java.Math.sqrt(e.motion_x * e.motion_x + e.motion_z * e.motion_z);
            if (braking < 0.03) {
                e.motion_x *= 0.0;
                e.motion_y *= 0.0;
                e.motion_z *= 0.0;
            } else {
                e.motion_x *= 0.5;
                e.motion_y *= 0.0;
                e.motion_z *= 0.5;
            }
        }

        var t: f64 = 0.0;
        const start_x = @as(f64, @floatFromInt(x)) + 0.5 + @as(f64, @floatFromInt(ends[0][0])) * 0.5;
        const start_z = @as(f64, @floatFromInt(z)) + 0.5 + @as(f64, @floatFromInt(ends[0][2])) * 0.5;
        const end_x = @as(f64, @floatFromInt(x)) + 0.5 + @as(f64, @floatFromInt(ends[1][0])) * 0.5;
        const end_z = @as(f64, @floatFromInt(z)) + 0.5 + @as(f64, @floatFromInt(ends[1][2])) * 0.5;
        dir_x = end_x - start_x;
        dir_z = end_z - start_z;
        if (dir_x == 0.0) {
            e.pos_x = @as(f64, @floatFromInt(x)) + 0.5;
            t = e.pos_z - @as(f64, @floatFromInt(z));
        } else if (dir_z == 0.0) {
            e.pos_z = @as(f64, @floatFromInt(z)) + 0.5;
            t = e.pos_x - @as(f64, @floatFromInt(x));
        } else {
            const off_x = e.pos_x - start_x;
            const off_z = e.pos_z - start_z;
            t = (off_x * dir_x + off_z * dir_z) * 2.0;
        }

        e.pos_x = start_x + dir_x * t;
        e.pos_z = start_z + dir_z * t;
        e.setPosition(e.pos_x, e.pos_y + @as(f64, e.y_offset), e.pos_z);
        var move_x = e.motion_x;
        var move_z = e.motion_z;
        if (e.ridden_by_entity != null) {
            move_x *= 0.75;
            move_z *= 0.75;
        }

        if (move_x < -limit) {
            move_x = -limit;
        }

        if (move_x > limit) {
            move_x = limit;
        }

        if (move_z < -limit) {
            move_z = -limit;
        }

        if (move_z > limit) {
            move_z = limit;
        }

        e.moveEntity(move_x, 0.0, move_z);
        if (ends[0][1] != 0 and MathHelper.floorDouble(e.pos_x) -% x == ends[0][0] and MathHelper.floorDouble(e.pos_z) -% z == ends[0][2]) {
            e.setPosition(e.pos_x, e.pos_y + @as(f64, @floatFromInt(ends[0][1])), e.pos_z);
        } else if (ends[1][1] != 0 and MathHelper.floorDouble(e.pos_x) -% x == ends[1][0] and MathHelper.floorDouble(e.pos_z) -% z == ends[1][2]) {
            e.setPosition(e.pos_x, e.pos_y + @as(f64, @floatFromInt(ends[1][1])), e.pos_z);
        }

        if (e.ridden_by_entity != null) {
            e.motion_x *= @as(f64, @as(f32, 0.997));
            e.motion_y *= 0.0;
            e.motion_z *= @as(f64, @as(f32, 0.997));
        } else {
            if (self.minecart_type == 2) {
                const push: f64 = MathHelper.sqrtDouble(self.push_x * self.push_x + self.push_z * self.push_z);
                if (push > 0.01) {
                    burning = true;
                    self.push_x /= push;
                    self.push_z /= push;
                    const thrust: f64 = 0.04;
                    e.motion_x *= @as(f64, @as(f32, 0.8));
                    e.motion_y *= 0.0;
                    e.motion_z *= @as(f64, @as(f32, 0.8));
                    e.motion_x += self.push_x * thrust;
                    e.motion_z += self.push_z * thrust;
                } else {
                    e.motion_x *= @as(f64, @as(f32, 0.9));
                    e.motion_y *= 0.0;
                    e.motion_z *= @as(f64, @as(f32, 0.9));
                }
            }

            e.motion_x *= @as(f64, @as(f32, 0.96));
            e.motion_y *= 0.0;
            e.motion_z *= @as(f64, @as(f32, 0.96));
        }

        const after = self.func_514_g(e.pos_x, e.pos_y, e.pos_z);
        if (after != null and before != null) {
            const gain = (before.?.y_coord - after.?.y_coord) * 0.05;
            speed = java.Math.sqrt(e.motion_x * e.motion_x + e.motion_z * e.motion_z);
            if (speed > 0.0) {
                e.motion_x = e.motion_x / speed * (speed + gain);
                e.motion_z = e.motion_z / speed * (speed + gain);
            }

            e.setPosition(e.pos_x, after.?.y_coord, e.pos_z);
        }

        const new_x = MathHelper.floorDouble(e.pos_x);
        const new_z = MathHelper.floorDouble(e.pos_z);
        if (new_x != x or new_z != z) {
            speed = java.Math.sqrt(e.motion_x * e.motion_x + e.motion_z * e.motion_z);
            e.motion_x = speed * @as(f64, @floatFromInt(new_x -% x));
            e.motion_z = speed * @as(f64, @floatFromInt(new_z -% z));
        }

        if (self.minecart_type == 2) {
            const push: f64 = MathHelper.sqrtDouble(self.push_x * self.push_x + self.push_z * self.push_z);
            if (push > 0.01 and e.motion_x * e.motion_x + e.motion_z * e.motion_z > 0.001) {
                self.push_x /= push;
                self.push_z /= push;
                if (self.push_x * e.motion_x + self.push_z * e.motion_z < 0.0) {
                    self.push_x = 0.0;
                    self.push_z = 0.0;
                } else {
                    self.push_x = e.motion_x;
                    self.push_z = e.motion_z;
                }
            }
        }

        if (boost) {
            const rolling = java.Math.sqrt(e.motion_x * e.motion_x + e.motion_z * e.motion_z);
            if (rolling > 0.01) {
                const kick: f64 = 0.06;
                e.motion_x += e.motion_x / rolling * kick;
                e.motion_z += e.motion_z / rolling * kick;
            } else if (meta == 1) {
                if (world.isBlockNormalCube(x -% 1, y, z)) {
                    e.motion_x = 0.02;
                } else if (world.isBlockNormalCube(x +% 1, y, z)) {
                    e.motion_x = -0.02;
                }
            } else if (meta == 0) {
                if (world.isBlockNormalCube(x, y, z -% 1)) {
                    e.motion_z = 0.02;
                } else if (world.isBlockNormalCube(x, y, z +% 1)) {
                    e.motion_z = -0.02;
                }
            }
        }
    } else {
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
        if (!e.on_ground) {
            e.motion_x *= @as(f64, @as(f32, 0.95));
            e.motion_y *= @as(f64, @as(f32, 0.95));
            e.motion_z *= @as(f64, @as(f32, 0.95));
        }
    }

    e.rotation_pitch = 0.0;
    const back_x = e.prev_pos_x - e.pos_x;
    const back_z = e.prev_pos_z - e.pos_z;
    if (back_x * back_x + back_z * back_z > 0.001) {
        e.rotation_yaw = @floatCast(java.Math.atan2(back_z, back_x) * 180.0 / java.Math.PI);
        if (self.field_856_i) {
            e.rotation_yaw += 180.0;
        }
    }

    var turn: f64 = e.rotation_yaw - e.prev_rotation_yaw;
    while (turn >= 180.0) {
        turn -= 360.0;
    }

    while (turn < -180.0) {
        turn += 360.0;
    }

    if (turn < -170.0 or turn >= 170.0) {
        e.rotation_yaw += 180.0;
        self.field_856_i = !self.field_856_i;
    }

    e.setRotation(e.rotation_yaw, e.rotation_pitch);
    const grow: f64 = @as(f32, 0.2);
    const near = world.getEntitiesWithinAABBExcludingEntity(e, e.bounding_box.expand(grow, 0.0, grow));
    if (near.len > 0) {
        var i: usize = 0;
        while (i < near.len) : (i += 1) {
            const other = near[i];
            if (other != e.ridden_by_entity and oop.virtual(Entity, "canBePushed", other, .{}) and oop.instanceOf(EntityMinecart, other)) {
                oop.virtual(Entity, "applyEntityCollision", other, .{e});
            }
        }
    }

    if (e.ridden_by_entity) |rider| {
        if (rider.is_dead) {
            e.ridden_by_entity = null;
        }
    }

    if (burning and e.rand.nextIntBound(4) == 0) {
        self.fuel -%= 1;
        if (self.fuel < 0) {
            self.push_z = 0.0;
            self.push_x = 0.0;
        }

        world.spawnParticle("largesmoke", e.pos_x, e.pos_y + 0.8, e.pos_z, 0.0, 0.0, 0.0);
    }
}

/// java: EntityMinecart.func_515_a(DDDD)LVec3D; (client only)
pub fn func_515_a(self: *EntityMinecart, px: f64, py: f64, pz: f64, distance: f64) ?Vec3D {
    var var1 = px;
    var var3 = py;
    var var5 = pz;
    const world = self.base.world_obj.?;
    const x = MathHelper.floorDouble(var1);
    var y = MathHelper.floorDouble(var3);
    const z = MathHelper.floorDouble(var5);
    if (BlockRail.isRailBlockAt(world, x, y -% 1, z)) {
        y -%= 1;
    }

    const id = world.getBlockId(x, y, z);
    if (!BlockRail.isRailBlock(id)) return null;

    var meta = world.getBlockMetadata(x, y, z);
    if (oop.cast(BlockRail, Block.blocksList[@intCast(id)].?).getIsPowered()) {
        meta &= 7;
    }

    var3 = @floatFromInt(y);
    if (meta >= 2 and meta <= 5) {
        var3 = @floatFromInt(y +% 1);
    }

    const ends = field_855_j[@intCast(meta)];
    var dir_x: f64 = @floatFromInt(ends[1][0] - ends[0][0]);
    var dir_z: f64 = @floatFromInt(ends[1][2] - ends[0][2]);
    const dir_len = java.Math.sqrt(dir_x * dir_x + dir_z * dir_z);
    dir_x /= dir_len;
    dir_z /= dir_len;
    var1 += dir_x * distance;
    var5 += dir_z * distance;
    if (ends[0][1] != 0 and MathHelper.floorDouble(var1) -% x == ends[0][0] and MathHelper.floorDouble(var5) -% z == ends[0][2]) {
        var3 += @as(f64, @floatFromInt(ends[0][1]));
    } else if (ends[1][1] != 0 and MathHelper.floorDouble(var1) -% x == ends[1][0] and MathHelper.floorDouble(var5) -% z == ends[1][2]) {
        var3 += @as(f64, @floatFromInt(ends[1][1]));
    }

    return self.func_514_g(var1, var3, var5);
}

/// java: EntityMinecart.func_514_g(DDD)LVec3D;
pub fn func_514_g(self: *EntityMinecart, px: f64, py: f64, pz: f64) ?Vec3D {
    var var1 = px;
    var var3 = py;
    var var5 = pz;
    const world = self.base.world_obj.?;
    const x = MathHelper.floorDouble(var1);
    var y = MathHelper.floorDouble(var3);
    const z = MathHelper.floorDouble(var5);
    if (BlockRail.isRailBlockAt(world, x, y -% 1, z)) {
        y -%= 1;
    }

    const id = world.getBlockId(x, y, z);
    if (!BlockRail.isRailBlock(id)) return null;

    var meta = world.getBlockMetadata(x, y, z);
    var3 = @floatFromInt(y);
    if (oop.cast(BlockRail, Block.blocksList[@intCast(id)].?).getIsPowered()) {
        meta &= 7;
    }

    if (meta >= 2 and meta <= 5) {
        var3 = @floatFromInt(y +% 1);
    }

    const ends = field_855_j[@intCast(meta)];
    var t: f64 = 0.0;
    const fx: f64 = @floatFromInt(x);
    const fy: f64 = @floatFromInt(y);
    const fz: f64 = @floatFromInt(z);
    const x0 = fx + 0.5 + @as(f64, @floatFromInt(ends[0][0])) * 0.5;
    const y0 = fy + 0.5 + @as(f64, @floatFromInt(ends[0][1])) * 0.5;
    const z0 = fz + 0.5 + @as(f64, @floatFromInt(ends[0][2])) * 0.5;
    const x1 = fx + 0.5 + @as(f64, @floatFromInt(ends[1][0])) * 0.5;
    const y1 = fy + 0.5 + @as(f64, @floatFromInt(ends[1][1])) * 0.5;
    const z1 = fz + 0.5 + @as(f64, @floatFromInt(ends[1][2])) * 0.5;
    const dx = x1 - x0;
    const dy = (y1 - y0) * 2.0;
    const dz = z1 - z0;
    if (dx == 0.0) {
        var1 = fx + 0.5;
        t = var5 - fz;
    } else if (dz == 0.0) {
        var5 = fz + 0.5;
        t = var1 - fx;
    } else {
        const off_x = var1 - x0;
        const off_z = var5 - z0;
        t = (off_x * dx + off_z * dz) * 2.0;
    }

    var1 = x0 + dx * t;
    var3 = y0 + dy * t;
    var5 = z0 + dz * t;
    if (dy < 0.0) {
        var3 += 1.0;
    }

    if (dy > 0.0) {
        var3 += 0.5;
    }

    return Vec3D.createVector(var1, var3, var5);
}

/// java: EntityMinecart.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityMinecart, tag: *NBTTagCompound) void {
    tag.setInteger("Type", self.minecart_type) catch @panic("OOM");
    if (self.minecart_type == 2) {
        tag.setDouble("PushX", self.push_x) catch @panic("OOM");
        tag.setDouble("PushZ", self.push_z) catch @panic("OOM");
        tag.setShort("Fuel", java.int.i2s(self.fuel)) catch @panic("OOM");
    } else if (self.minecart_type == 1) {
        const items = NBTTagList.init(self.base.gpa) catch @panic("OOM");

        var slot: usize = 0;
        while (slot < self.length) : (slot += 1) {
            if (self.cargo_items[slot]) |stack| {
                const entry = NBTTagCompound.init(self.base.gpa) catch @panic("OOM");
                entry.setByte("Slot", @truncate(@as(i32, @intCast(slot)))) catch @panic("OOM");
                _ = stack.writeToNBT(entry) catch @panic("OOM");
                items.setTag(&entry.base) catch @panic("OOM");
            }
        }

        tag.setTag("Items", &items.base) catch @panic("OOM");
    }
}

/// java: EntityMinecart.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityMinecart, tag: *NBTTagCompound) void {
    self.minecart_type = tag.getInteger("Type");
    if (self.minecart_type == 2) {
        self.push_x = tag.getDouble("PushX");
        self.push_z = tag.getDouble("PushZ");
        self.fuel = tag.getShort("Fuel");
    } else if (self.minecart_type == 1) {
        const items = tag.getTagList("Items") catch @panic("OOM");
        self.cargo_items = @splat(null);
        self.length = @intCast(self.getSizeInventory());

        var i: i32 = 0;
        while (i < items.tagCount()) : (i += 1) {
            const entry = oop.cast(NBTTagCompound, items.tagAt(i));
            const slot = @as(i32, entry.getByte("Slot")) & 255;
            if (slot >= 0 and slot < self.length) {
                const stack = self.base.gpa.create(ItemStack) catch @panic("OOM");
                stack.* = ItemStack.initFromNBT(entry);
                self.cargo_items[@intCast(slot)] = stack;
            }
        }
    }
}

/// java: EntityMinecart.getShadowSize()F (client only)
pub fn getShadowSize(_: *EntityMinecart) f32 {
    return 0.0;
}

/// java: EntityMinecart.applyEntityCollision(LEntity;)V
pub fn applyEntityCollision(self: *EntityMinecart, other: *Entity) void {
    const e = &self.base;
    if (e.world_obj.?.isMultiplayerWorld()) return;
    if (other == e.ridden_by_entity) return;

    if (oop.instanceOf(EntityLiving, other) and !oop.instanceOf(EntityPlayer, other) and self.minecart_type == 0 and e.motion_x * e.motion_x + e.motion_z * e.motion_z > 0.01 and e.ridden_by_entity == null and other.riding_entity == null) {
        oop.virtual(Entity, "mountEntity", other, .{e});
    }

    var dx = other.pos_x - e.pos_x;
    var dz = other.pos_z - e.pos_z;
    var far = dx * dx + dz * dz;
    if (far >= @as(f64, @as(f32, 1.0e-4))) {
        far = @as(f64, MathHelper.sqrtDouble(far));
        dx /= far;
        dz /= far;
        var scale = 1.0 / far;
        if (scale > 1.0) {
            scale = 1.0;
        }

        dx *= scale;
        dz *= scale;
        dx *= @as(f64, @as(f32, 0.1));
        dz *= @as(f64, @as(f32, 0.1));
        dx *= @as(f64, 1.0 - e.entity_collision_reduction);
        dz *= @as(f64, 1.0 - e.entity_collision_reduction);
        dx *= 0.5;
        dz *= 0.5;
        if (oop.instanceOf(EntityMinecart, other)) {
            const cart = oop.cast(EntityMinecart, other);
            const gap_x = other.pos_x - e.pos_x;
            const gap_z = other.pos_z - e.pos_z;
            var skew = gap_x * other.motion_z + gap_z * other.prev_pos_x;
            skew *= skew;
            if (skew > 5.0) return;

            var sum_x = other.motion_x + e.motion_x;
            var sum_z = other.motion_z + e.motion_z;
            if (cart.minecart_type == 2 and self.minecart_type != 2) {
                e.motion_x *= @as(f64, @as(f32, 0.2));
                e.motion_z *= @as(f64, @as(f32, 0.2));
                oop.virtual(Entity, "addVelocity", e, .{ other.motion_x - dx, 0.0, other.motion_z - dz });
                other.motion_x *= @as(f64, @as(f32, 0.7));
                other.motion_z *= @as(f64, @as(f32, 0.7));
            } else if (cart.minecart_type != 2 and self.minecart_type == 2) {
                other.motion_x *= @as(f64, @as(f32, 0.2));
                other.motion_z *= @as(f64, @as(f32, 0.2));
                oop.virtual(Entity, "addVelocity", other, .{ e.motion_x + dx, 0.0, e.motion_z + dz });
                e.motion_x *= @as(f64, @as(f32, 0.7));
                e.motion_z *= @as(f64, @as(f32, 0.7));
            } else {
                sum_x /= 2.0;
                sum_z /= 2.0;
                e.motion_x *= @as(f64, @as(f32, 0.2));
                e.motion_z *= @as(f64, @as(f32, 0.2));
                oop.virtual(Entity, "addVelocity", e, .{ sum_x - dx, 0.0, sum_z - dz });
                other.motion_x *= @as(f64, @as(f32, 0.2));
                other.motion_z *= @as(f64, @as(f32, 0.2));
                oop.virtual(Entity, "addVelocity", other, .{ sum_x + dx, 0.0, sum_z + dz });
            }
        } else {
            oop.virtual(Entity, "addVelocity", e, .{ -dx, 0.0, -dz });
            oop.virtual(Entity, "addVelocity", other, .{ dx / 4.0, 0.0, dz / 4.0 });
        }
    }
}

/// java: EntityMinecart.getSizeInventory()I
pub fn getSizeInventory(_: *EntityMinecart) i32 {
    return 27;
}

/// java: EntityMinecart.getStackInSlot(I)LItemStack;
pub fn getStackInSlot(self: *EntityMinecart, slot: i32) ?*ItemStack {
    return self.cargo_items[0..self.length][@intCast(slot)];
}

/// java: EntityMinecart.decrStackSize(II)LItemStack;
pub fn decrStackSize(self: *EntityMinecart, index: i32, amount: i32) ?*ItemStack {
    const slot = &self.cargo_items[0..self.length][@intCast(index)];
    if (slot.*) |stack| {
        if (stack.stack_size <= amount) {
            slot.* = null;
            return stack;
        } else {
            const split = self.base.gpa.create(ItemStack) catch @panic("OOM");
            split.* = stack.splitStack(amount);
            if (stack.stack_size == 0) {
                slot.* = null;
            }

            return split;
        }
    } else {
        return null;
    }
}

/// java: EntityMinecart.setInventorySlotContents(ILItemStack;)V
pub fn setInventorySlotContents(self: *EntityMinecart, slot: i32, stack: ?*ItemStack) void {
    self.cargo_items[0..self.length][@intCast(slot)] = stack;
    if (stack != null and stack.?.stack_size > self.getInventoryStackLimit()) {
        stack.?.stack_size = self.getInventoryStackLimit();
    }
}

/// java: EntityMinecart.getInvName()Ljava/lang/String;
pub fn getInvName(_: *EntityMinecart) []const u8 {
    return "Minecart";
}

/// java: EntityMinecart.getInventoryStackLimit()I
pub fn getInventoryStackLimit(_: *EntityMinecart) i32 {
    return 64;
}

/// java: EntityMinecart.onInventoryChanged()V
pub fn onInventoryChanged(_: *EntityMinecart) void {}

/// java: EntityMinecart.interact(LEntityPlayer;)Z
pub fn interact(self: *EntityMinecart, player: *EntityPlayer) bool {
    const e = &self.base;
    const who = oop.cast(Entity, player);
    if (self.minecart_type == 0) {
        if (e.ridden_by_entity) |rider| {
            if (oop.instanceOf(EntityPlayer, rider) and rider != who) return true;
        }

        if (!e.world_obj.?.isMultiplayerWorld()) {
            oop.virtual(Entity, "mountEntity", who, .{e});
        }
    } else if (self.minecart_type == 1) {
        if (!e.world_obj.?.isMultiplayerWorld()) {
            player.displayGUIChest(IInventory.from(EntityMinecart, self));
        }
    } else if (self.minecart_type == 2) {
        if (player.inventory.getCurrentItem()) |held| {
            if (held.item_id == Items.id.coal) {
                held.stack_size -%= 1;
                if (held.stack_size == 0) {
                    // TODO(port: InventoryPlayer): setInventorySlotContents
                    player.inventory.main_inventory[@intCast(player.inventory.current_item)] = null;
                }

                self.fuel +%= 1200;
            }
        }

        self.push_x = e.pos_x - who.pos_x;
        self.push_z = e.pos_z - who.pos_z;
    }

    return true;
}

/// java: EntityMinecart.setPositionAndRotation2(DDDFFI)V (client only)
pub fn setPositionAndRotation2(self: *EntityMinecart, x: f64, y: f64, z: f64, yaw: f32, pitch: f32, ticks: i32) void {
    self.field_9414_l = x;
    self.field_9413_m = y;
    self.field_9412_n = z;
    self.field_9411_o = yaw;
    self.field_9410_p = pitch;
    self.field_9415_k = ticks +% 2;
    self.base.motion_x = self.field_9409_q;
    self.base.motion_y = self.field_9408_r;
    self.base.motion_z = self.field_9407_s;
}

/// java: EntityMinecart.setVelocity(DDD)V (client only)
pub fn setVelocity(self: *EntityMinecart, x: f64, y: f64, z: f64) void {
    self.base.motion_x = x;
    self.field_9409_q = x;
    self.base.motion_y = y;
    self.field_9408_r = y;
    self.base.motion_z = z;
    self.field_9407_s = z;
}

/// java: EntityMinecart.canInteractWith(LEntityPlayer;)Z
pub fn canInteractWith(self: *EntityMinecart, player: *EntityPlayer) bool {
    return if (self.base.is_dead) false else !(oop.cast(Entity, player).getDistanceSqToEntity(&self.base) > 64.0);
}
