const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const ItemStack = @import("../item/ItemStack.zig");
const Items = @import("../item/Items.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const StatBase = @import("../stats/StatBase.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityPlayer = @import("EntityPlayer.zig");

const EntityItem = @This();

pub const Base = Entity;

// TODO(port: stats)
const AchievementList = struct {
    var mineWood: ?*StatBase = null;
    var killCow: ?*StatBase = null;
};

base: Entity,
item: ItemStack = .init(0, 0, 0),
field_803_e: i32 = 0,
age: i32 = 0,
delay_before_can_pickup: i32 = 0,
health: i32 = 5,
field_804_d: f32 = 0,

fn alloc(world: *World) *EntityItem {
    const self = world.gpa.create(EntityItem) catch @panic("OOM");
    self.* = .{ .base = undefined };
    Entity.init(&self.base, .item, world);
    self.field_804_d = @floatCast(java.Math.random() * java.Math.PI * 2.0);
    return self;
}

pub fn destroy(self: *EntityItem) void {
    const gpa = self.base.gpa;
    self.base.deinit();
    gpa.destroy(self);
}

/// java: EntityItem.<init>(LWorld;DDDLItemStack;)V
pub fn create(world: *World, x: f64, y: f64, z: f64, stack: ItemStack) *EntityItem {
    const self = alloc(world);
    self.base.setSize(0.25, 0.25);
    self.base.y_offset = self.base.height / 2.0;
    self.base.setPosition(x, y, z);
    self.item = stack;
    self.base.rotation_yaw = @floatCast(java.Math.random() * 360.0);
    const spread: f64 = @as(f32, 0.2);
    const half: f64 = @as(f32, 0.1);
    self.base.motion_x = @as(f32, @floatCast(java.Math.random() * spread - half));
    self.base.motion_y = @as(f32, 0.2);
    self.base.motion_z = @as(f32, @floatCast(java.Math.random() * spread - half));
    return self;
}

/// java: EntityItem.canTriggerWalking()Z
pub fn canTriggerWalking(_: *EntityItem) bool {
    return false;
}

/// java: EntityItem.<init>(LWorld;)V
pub fn initWorld(world: *World) *EntityItem {
    const self = alloc(world);
    self.base.setSize(0.25, 0.25);
    self.base.y_offset = self.base.height / 2.0;
    return self;
}

/// java: EntityItem.entityInit()V
pub fn entityInit(_: *EntityItem) void {}

/// java: EntityItem.onUpdate()V
pub fn onUpdate(self: *EntityItem) void {
    const e = &self.base;
    e.onUpdate();
    if (self.delay_before_can_pickup > 0) {
        self.delay_before_can_pickup -%= 1;
    }

    e.prev_pos_x = e.pos_x;
    e.prev_pos_y = e.pos_y;
    e.prev_pos_z = e.pos_z;
    e.motion_y -= @as(f64, @as(f32, 0.04));
    const world = e.world_obj.?;
    if (world.getBlockMaterial(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y), MathHelper.floorDouble(e.pos_z)) == Material.lava) {
        e.motion_y = @as(f32, 0.2);
        const a = e.rand.nextFloat();
        const b = e.rand.nextFloat();
        e.motion_x = (a - b) * @as(f32, 0.2);
        const c = e.rand.nextFloat();
        const d = e.rand.nextFloat();
        e.motion_z = (c - d) * @as(f32, 0.2);
        world.playSoundAtEntity(e, "random.fizz", 0.4, 2.0 + e.rand.nextFloat() * 0.4);
    }

    _ = e.pushOutOfBlocks(e.pos_x, (e.bounding_box.min_y + e.bounding_box.max_y) / 2.0, e.pos_z);
    e.moveEntity(e.motion_x, e.motion_y, e.motion_z);
    var friction: f32 = 0.98;
    if (e.on_ground) {
        friction = @as(f32, 0.1) * @as(f32, 0.1) * @as(f32, 58.8);
        const id = world.getBlockId(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.bounding_box.min_y) -% 1, MathHelper.floorDouble(e.pos_z));
        if (id > 0) {
            friction = Block.blocksList[@intCast(id)].?.slipperiness * @as(f32, 0.98);
        }
    }

    e.motion_x *= @as(f64, friction);
    e.motion_y *= @as(f64, @as(f32, 0.98));
    e.motion_z *= @as(f64, friction);
    if (e.on_ground) {
        e.motion_y *= -0.5;
    }

    self.field_803_e +%= 1;
    self.age +%= 1;
    if (self.age >= 6000) {
        e.setEntityDead();
    }
}

/// java: EntityItem.handleWaterMovement()Z
pub fn handleWaterMovement(self: *EntityItem) bool {
    return self.base.world_obj.?.handleMaterialAcceleration(&self.base.bounding_box, Material.water, &self.base);
}

/// java: EntityItem.dealFireDamage(I)V
pub fn dealFireDamage(self: *EntityItem, damage: i32) void {
    _ = self.attackEntityFrom(null, damage);
}

/// java: EntityItem.attackEntityFrom(LEntity;I)Z
pub fn attackEntityFrom(self: *EntityItem, _: ?*Entity, damage: i32) bool {
    self.base.setBeenAttacked();
    self.health -%= damage;
    if (self.health <= 0) {
        self.base.setEntityDead();
    }

    return false;
}

/// java: EntityItem.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityItem, tag: *NBTTagCompound) void {
    tag.setShort("Health", java.int.i2b(self.health)) catch @panic("OOM");
    tag.setShort("Age", java.int.i2s(self.age)) catch @panic("OOM");
    const stack = NBTTagCompound.init(self.base.gpa) catch @panic("OOM");
    tag.setCompoundTag("Item", self.item.writeToNBT(stack) catch @panic("OOM")) catch @panic("OOM");
}

/// java: EntityItem.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityItem, tag: *NBTTagCompound) void {
    self.health = @as(i32, tag.getShort("Health")) & 255;
    self.age = tag.getShort("Age");
    const stack = tag.getCompoundTag("Item") catch @panic("OOM");
    self.item = .initFromNBT(stack);
}

/// java: EntityItem.onCollideWithPlayer(LEntityPlayer;)V
pub fn onCollideWithPlayer(self: *EntityItem, player: *EntityPlayer) void {
    const e = &self.base;
    const world = e.world_obj.?;
    if (!world.isMultiplayerWorld()) {
        const size = self.item.stack_size;
        if (self.delay_before_can_pickup == 0 and player.inventory.addItemStackToInventory(&self.item)) {
            if (self.item.item_id == Blocks.id.wood) {
                oop.virtual(EntityPlayer, "triggerAchievement", player, .{AchievementList.mineWood});
            }

            if (self.item.item_id == Items.id.leather) {
                oop.virtual(EntityPlayer, "triggerAchievement", player, .{AchievementList.killCow});
            }

            const a = e.rand.nextFloat();
            const b = e.rand.nextFloat();
            world.playSoundAtEntity(e, "random.pop", 0.2, ((a - b) * 0.7 + 1.0) * 2.0);
            oop.virtual(EntityPlayer, "onItemPickup", player, .{ e, size });
            if (self.item.stack_size <= 0) {
                e.setEntityDead();
            }
        }
    }
}
