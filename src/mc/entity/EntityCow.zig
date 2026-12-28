const java = @import("java");
const oop = java.oop;

const Items = @import("../item/Items.zig");
const ItemStack = @import("../item/ItemStack.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityAnimal = @import("EntityAnimal.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityPlayer = @import("EntityPlayer.zig");

const EntityCow = @This();

pub const Base = EntityAnimal;

base: EntityAnimal = .{},

/// java: EntityCow.<init>(LWorld;)V
pub fn init(world: *World) *EntityCow {
    const self = world.gpa.create(EntityCow) catch @panic("OOM");
    self.* = .{};
    self.base.init(.cow, world);
    const living = oop.cast(EntityLiving, self);
    living.texture = "/mob/cow.png";
    oop.virtual(Entity, "setSize", &living.base, .{ 0.9, 1.3 });
    return self;
}

pub fn destroy(self: *EntityCow) void {
    const gpa = oop.cast(Entity, self).gpa;
    self.base.base.deinit();
    gpa.destroy(self);
}

/// java: EntityCow.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityCow, tag: *NBTTagCompound) void {
    oop.super(EntityCow, "writeEntityToNBT", self, .{tag});
}

/// java: EntityCow.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityCow, tag: *NBTTagCompound) void {
    oop.super(EntityCow, "readEntityFromNBT", self, .{tag});
}

/// java: EntityCow.getLivingSound()Ljava/lang/String;
pub fn getLivingSound(_: *EntityCow) ?[]const u8 {
    return "mob.cow";
}

/// java: EntityCow.getHurtSound()Ljava/lang/String;
pub fn getHurtSound(_: *EntityCow) ?[]const u8 {
    return "mob.cowhurt";
}

/// java: EntityCow.getDeathSound()Ljava/lang/String;
pub fn getDeathSound(_: *EntityCow) ?[]const u8 {
    return "mob.cowhurt";
}

/// java: EntityCow.getSoundVolume()F
pub fn getSoundVolume(_: *EntityCow) f32 {
    return 0.4;
}

/// java: EntityCow.getDropItemId()I
pub fn getDropItemId(_: *EntityCow) i32 {
    return Items.id.leather;
}

/// java: EntityCow.interact(LEntityPlayer;)Z
pub fn interact(_: *EntityCow, player: *EntityPlayer) bool {
    const held = player.inventory.getCurrentItem();
    if (held != null and held.?.item_id == Items.id.bucketEmpty) {
        const milk = java.allocator.create(ItemStack) catch @panic("OOM");
        milk.* = .init(Items.id.bucketMilk, 1, 0);
        player.inventory.setInventorySlotContents(player.inventory.current_item, milk);
        return true;
    } else {
        return false;
    }
}
