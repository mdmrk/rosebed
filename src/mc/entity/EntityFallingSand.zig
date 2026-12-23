const java = @import("java");

const BlockSand = @import("../block/BlockSand.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");

const EntityFallingSand = @This();

pub const Base = Entity;

base: Entity,
block_id: i32 = 0,
fall_time: i32 = 0,

/// java: EntityFallingSand.<init>(LWorld;)V
pub fn initWorld(world: *World) *EntityFallingSand {
    const self = world.gpa.create(EntityFallingSand) catch @panic("OOM");
    self.* = .{ .base = undefined };
    Entity.init(&self.base, .falling_sand, world);
    return self;
}

pub fn destroy(self: *EntityFallingSand) void {
    const gpa = self.base.gpa;
    self.base.deinit();
    gpa.destroy(self);
}

/// java: EntityFallingSand.<init>(LWorld;DDDI)V
pub fn create(world: *World, x: f64, y: f64, z: f64, block_id: i32) *EntityFallingSand {
    const self = initWorld(world);
    self.block_id = block_id;
    self.base.prevent_entity_spawning = true;
    self.base.setSize(0.98, 0.98);
    self.base.y_offset = self.base.height / 2.0;
    self.base.setPosition(x, y, z);
    self.base.motion_x = 0.0;
    self.base.motion_y = 0.0;
    self.base.motion_z = 0.0;
    self.base.prev_pos_x = x;
    self.base.prev_pos_y = y;
    self.base.prev_pos_z = z;
    return self;
}

/// java: EntityFallingSand.canTriggerWalking()Z
pub fn canTriggerWalking(_: *EntityFallingSand) bool {
    return false;
}

/// java: EntityFallingSand.entityInit()V
pub fn entityInit(_: *EntityFallingSand) void {}

/// java: EntityFallingSand.canBeCollidedWith()Z
pub fn canBeCollidedWith(self: *EntityFallingSand) bool {
    return !self.base.is_dead;
}

/// java: EntityFallingSand.onUpdate()V
pub fn onUpdate(self: *EntityFallingSand) void {
    const e = &self.base;
    if (self.block_id == 0) {
        e.setEntityDead();
    } else {
        e.prev_pos_x = e.pos_x;
        e.prev_pos_y = e.pos_y;
        e.prev_pos_z = e.pos_z;
        self.fall_time +%= 1;
        e.motion_y -= @as(f64, @as(f32, 0.04));
        e.moveEntity(e.motion_x, e.motion_y, e.motion_z);
        e.motion_x *= @as(f64, @as(f32, 0.98));
        e.motion_y *= @as(f64, @as(f32, 0.98));
        e.motion_z *= @as(f64, @as(f32, 0.98));
        const x = MathHelper.floorDouble(e.pos_x);
        const y = MathHelper.floorDouble(e.pos_y);
        const z = MathHelper.floorDouble(e.pos_z);
        const world = e.world_obj.?;
        if (world.getBlockId(x, y, z) == self.block_id) {
            _ = world.setBlockWithNotify(x, y, z, 0);
        }

        if (e.on_ground) {
            e.motion_x *= @as(f64, @as(f32, 0.7));
            e.motion_z *= @as(f64, @as(f32, 0.7));
            e.motion_y *= -0.5;
            e.setEntityDead();
            if ((!world.canBlockBePlacedAt(self.block_id, x, y, z, true, 1) or BlockSand.canFallBelow(world, x, y -% 1, z) or !world.setBlockWithNotify(x, y, z, self.block_id)) and !world.isMultiplayerWorld()) {
                _ = e.dropItem(self.block_id, 1);
            }
        } else if (self.fall_time > 100 and !world.isMultiplayerWorld()) {
            _ = e.dropItem(self.block_id, 1);
            e.setEntityDead();
        }
    }
}

/// java: EntityFallingSand.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityFallingSand, tag: *NBTTagCompound) void {
    tag.setByte("Tile", java.int.i2b(self.block_id)) catch @panic("OOM");
}

/// java: EntityFallingSand.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityFallingSand, tag: *NBTTagCompound) void {
    self.block_id = @as(i32, tag.getByte("Tile")) & 255;
}

/// java: EntityFallingSand.getShadowSize()F
pub fn getShadowSize(_: *EntityFallingSand) f32 {
    return 0.0;
}

/// java: EntityFallingSand.getWorld()LWorld;
pub fn getWorld(self: *EntityFallingSand) ?*World {
    return self.base.world_obj;
}
