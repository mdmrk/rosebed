const TileEntityDispenser = @import("../block/TileEntityDispenser.zig");
const TileEntityFurnace = @import("../block/TileEntityFurnace.zig");
const TileEntitySign = @import("../block/TileEntitySign.zig");
const EntityFish = @import("EntityFish.zig");
const EntityLiving = @import("EntityLiving.zig");
const InventoryPlayer = @import("InventoryPlayer.zig");
const IInventory = @import("../item/IInventory.zig");
const ItemStack = @import("../item/ItemStack.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const StatBase = @import("../stats/StatBase.zig");
const ChunkCoordinates = @import("../util/ChunkCoordinates.zig");
const EnumStatus = @import("../util/EnumStatus.zig").EnumStatus;
const Entity = @import("Entity.zig");

const EntityPlayer = @This();

pub const Base = EntityLiving;

// TODO(port: EntityPlayer): only what Block reads so far.
base: EntityLiving = .{ .base = .{ .kind = .player } },
sleeping: bool = false,
sleep_timer: i32 = 0,
inventory: InventoryPlayer = .{},
fish_entity: ?*EntityFish = null,
username: []const u8 = "",
dimension: i32 = 0,
stat_hook: ?*const fn (*EntityPlayer, ?*StatBase, i32) void = null,
chest_gui_hook: ?*const fn (*EntityPlayer, ?IInventory) void = null,
drop_hook: ?*const fn (*EntityPlayer, *ItemStack, bool) void = null,
item_changed_hook: ?*const fn (*EntityPlayer, ?*ItemStack) void = null,

// TODO(port: EntityPlayer): the hook stands for the override of the parity tests.
pub fn dropPlayerItemWithRandomChoice(self: *EntityPlayer, stack: *ItemStack, random: bool) void {
    if (self.drop_hook) |hook| return hook(self, stack, random);
    @panic("TODO(port: EntityPlayer)");
}

// TODO(port: EntityPlayer): no marker until the unit is ported.
pub fn dropPlayerItem(self: *EntityPlayer, stack: *ItemStack) void {
    self.dropPlayerItemWithRandomChoice(stack, false);
}

// TODO(port: EntityPlayer): empty in Java, the hook stands for the override of the parity tests.
pub fn onItemStackChanged(self: *EntityPlayer, stack: ?*ItemStack) void {
    if (self.item_changed_hook) |hook| hook(self, stack);
}

// TODO(port: EntityPlayer)
pub fn readEntityFromNBT(_: *EntityPlayer, _: *NBTTagCompound) void {
    @panic("TODO(port: EntityPlayer)");
}

// TODO(port: EntityPlayer)
pub fn writeEntityToNBT(_: *EntityPlayer, _: *NBTTagCompound) void {
    @panic("TODO(port: EntityPlayer)");
}

pub fn swingItem(_: *EntityPlayer) void {
    @panic("TODO(port: EntityPlayer)");
}

pub fn displayGUIEditSign(_: *EntityPlayer, _: *TileEntitySign) void {
    @panic("TODO(port: EntityPlayer)");
}

pub fn canHarvestBlock(_: *EntityPlayer, _: anytype) bool {
    @panic("TODO(port: EntityPlayer)");
}

pub fn getCurrentPlayerStrVsBlock(_: *EntityPlayer, _: anytype) f32 {
    @panic("TODO(port: EntityPlayer)");
}

// TODO(port: EntityPlayer): the hook stands for the override of the parity tests.
pub fn addStat(self: *EntityPlayer, stat: ?*StatBase, count: i32) void {
    if (self.stat_hook) |hook| return hook(self, stat, count);
    @panic("TODO(port: EntityPlayer)");
}

pub fn displayWorkbenchGUI(_: *EntityPlayer, _: i32, _: i32, _: i32) void {
    @panic("TODO(port: BlockWorkbench)");
}

pub fn displayGUIChest(self: *EntityPlayer, inventory: ?IInventory) void {
    if (self.chest_gui_hook) |hook| return hook(self, inventory);
    @panic("TODO(port: EntityPlayer)");
}

pub fn displayGUIFurnace(_: *EntityPlayer, _: *TileEntityFurnace) void {
    @panic("TODO(port: EntityPlayer)");
}

pub fn displayGUIDispenser(_: *EntityPlayer, _: *TileEntityDispenser) void {
    @panic("TODO(port: EntityPlayer)");
}

// TODO(port: EntityPlayer): no marker until the unit is ported.
pub fn getEyeHeight(_: *EntityPlayer) f32 {
    return 0.12;
}

// TODO(port: EntityPlayer)
pub fn getCurrentEquippedItem(self: *EntityPlayer) ?*ItemStack {
    return self.inventory.getCurrentItem();
}

pub fn isPlayerSleeping(self: *EntityPlayer) bool {
    return self.sleeping;
}

// TODO(port: EntityPlayer)
pub fn isPlayerFullyAsleep(self: *EntityPlayer) bool {
    return self.sleeping and self.sleep_timer >= 100;
}

// TODO(port: EntityPlayer)
pub fn wakeUpPlayer(_: *EntityPlayer, _: bool, _: bool, _: bool) void {
    @panic("TODO(port: EntityPlayer)");
}

// The field `bedChunkCoordinates` (server name: playerLocation).
pub fn bedChunkCoordinates(_: *EntityPlayer) ChunkCoordinates {
    @panic("TODO(port: EntityPlayer)");
}

pub fn addChatMessage(_: *EntityPlayer, _: []const u8) void {
    @panic("TODO(port: EntityPlayer)");
}

pub fn sleepInBedAt(_: *EntityPlayer, _: i32, _: i32, _: i32) EnumStatus {
    @panic("TODO(port: EntityPlayer)");
}

pub fn dummy(_: *EntityPlayer) void {
    @panic("TODO(port: client-2)");
}

pub fn useCurrentItemOnEntity(_: *EntityPlayer, _: *Entity) void {
    @panic("TODO(port: client-10)");
}

pub fn attackTargetEntityWithCurrentItem(_: *EntityPlayer, _: *Entity) void {
    @panic("TODO(port: client-10)");
}

pub fn destroyCurrentEquippedItem(_: *EntityPlayer) void {
    @panic("TODO(port: client-10)");
}

// TODO(port: EntityPlayer)
pub fn triggerAchievement(_: *EntityPlayer, _: ?*StatBase) void {
    @panic("TODO(port: EntityPlayer)");
}

// TODO(port: EntityPlayer)
pub fn onItemPickup(_: *EntityPlayer, _: *Entity, _: i32) void {
    @panic("TODO(port: EntityPlayer)");
}
