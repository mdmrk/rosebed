const std = @import("std");

const oop = @import("java").oop;

const Block = @import("../block/Block.zig");
const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const StatBase = @import("../stats/StatBase.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");

const ItemStack = @This();

// TODO(port: stats): StatList.field_25172_A / field_25170_B / field_25158_z, filled by StatList.<clinit>.
var stat_items_used: [32000]?*StatBase = @splat(null);
var stat_items_broken: [32000]?*StatBase = @splat(null);
var stat_items_crafted: [32000]?*StatBase = @splat(null);

// TODO(port: Entity): `instanceof EntityPlayer` and the EntityPlayer -> EntityLiving upcast need the entity hierarchy.
fn asPlayer(_: *Entity) ?*EntityPlayer {
    @panic("TODO(port: Entity)");
}

fn playerAsLiving(_: *EntityPlayer) *EntityLiving {
    @panic("TODO(port: EntityPlayer)");
}

stack_size: i32 = 0,
animations_to_go: i32 = 0,
item_id: i32,
item_damage: i32,

/// java: ItemStack.<init>(III)V
pub fn init(item_id: i32, stack_size: i32, item_damage: i32) ItemStack {
    return .{ .stack_size = stack_size, .item_id = item_id, .item_damage = item_damage };
}

/// java: ItemStack.<init>(LBlock;)V
pub fn initBlock(block: *Block) ItemStack {
    return initBlockCount(block, 1);
}

/// java: ItemStack.<init>(LBlock;I)V
pub fn initBlockCount(block: *Block, size: i32) ItemStack {
    return init(block.block_id, size, 0);
}

/// java: ItemStack.<init>(LBlock;II)V
pub fn initBlockDamage(block: *Block, size: i32, damage: i32) ItemStack {
    return init(block.block_id, size, damage);
}

/// java: ItemStack.<init>(LItem;)V
pub fn initItem(item: *Item) ItemStack {
    return init(item.shifted_index, 1, 0);
}

/// java: ItemStack.<init>(LItem;I)V
pub fn initItemCount(item: *Item, size: i32) ItemStack {
    return init(item.shifted_index, size, 0);
}

/// java: ItemStack.<init>(LItem;II)V
pub fn initItemDamage(item: *Item, size: i32, damage: i32) ItemStack {
    return init(item.shifted_index, size, damage);
}

/// java: ItemStack.<init>(LNBTTagCompound;)V
pub fn initFromNBT(tag: *NBTTagCompound) ItemStack {
    var s: ItemStack = .{ .stack_size = 0, .item_id = 0, .item_damage = 0 };
    s.readFromNBT(tag);
    return s;
}

/// java: ItemStack.splitStack(I)LItemStack;
pub fn splitStack(self: *ItemStack, n: i32) ItemStack {
    self.stack_size -%= n;
    return init(self.item_id, n, self.item_damage);
}

/// java: ItemStack.getItem()LItem;
pub fn getItem(self: *const ItemStack) *Item {
    return Item.itemsList[@intCast(self.item_id)].?;
}

/// java: ItemStack.getIconIndex()I (client only)
pub fn getIconIndex(self: *const ItemStack) i32 {
    return self.getItem().getIconIndex(self.*);
}

/// java: ItemStack.useItem(LEntityPlayer;LWorld;IIII)Z
pub fn useItem(self: *ItemStack, player: *EntityPlayer, world: *World, x: i32, y: i32, z: i32, face: i32) bool {
    const used = oop.virtual(Item, "onItemUse", self.getItem(), .{ self, player, world, x, y, z, face });
    if (used) {
        player.addStat(stat_items_used[@intCast(self.item_id)], 1);
    }
    return used;
}

/// java: ItemStack.getStrVsBlock(LBlock;)F
pub fn getStrVsBlock(self: *ItemStack, block: *Block) f32 {
    return oop.virtual(Item, "getStrVsBlock", self.getItem(), .{ self, block });
}

/// java: ItemStack.useItemRightClick(LWorld;LEntityPlayer;)LItemStack;
pub fn useItemRightClick(self: *ItemStack, world: *World, player: *EntityPlayer) *ItemStack {
    return oop.virtual(Item, "onItemRightClick", self.getItem(), .{ self, world, player });
}

/// java: ItemStack.writeToNBT(LNBTTagCompound;)LNBTTagCompound;
pub fn writeToNBT(self: *const ItemStack, tag: *NBTTagCompound) std.mem.Allocator.Error!*NBTTagCompound {
    try tag.setShort("id", @truncate(self.item_id));
    try tag.setByte("Count", @truncate(self.stack_size));
    try tag.setShort("Damage", @truncate(self.item_damage));
    return tag;
}

/// java: ItemStack.readFromNBT(LNBTTagCompound;)V
pub fn readFromNBT(self: *ItemStack, tag: *NBTTagCompound) void {
    self.item_id = tag.getShort("id");
    self.stack_size = tag.getByte("Count");
    self.item_damage = tag.getShort("Damage");
}

/// java: ItemStack.getMaxStackSize()I
pub fn getMaxStackSize(self: *const ItemStack) i32 {
    return self.getItem().getItemStackLimit();
}

// Server name: func_21132_c.
/// java: ItemStack.isStackable()Z
pub fn isStackable(self: *const ItemStack) bool {
    return self.getMaxStackSize() > 1 and (!self.isItemStackDamageable() or !self.isItemDamaged());
}

/// java: ItemStack.isItemStackDamageable()Z
pub fn isItemStackDamageable(self: *const ItemStack) bool {
    return self.getItem().getMaxDamage() > 0;
}

/// java: ItemStack.getHasSubtypes()Z
pub fn getHasSubtypes(self: *const ItemStack) bool {
    return self.getItem().getHasSubtypes();
}

/// java: ItemStack.isItemDamaged()Z
pub fn isItemDamaged(self: *const ItemStack) bool {
    return self.isItemStackDamageable() and self.item_damage > 0;
}

/// java: ItemStack.getItemDamageForDisplay()I
pub fn getItemDamageForDisplay(self: *const ItemStack) i32 {
    return self.item_damage;
}

/// java: ItemStack.getItemDamage()I
pub fn getItemDamage(self: *const ItemStack) i32 {
    return self.item_damage;
}

/// java: ItemStack.setItemDamage(I)V
pub fn setItemDamage(self: *ItemStack, damage: i32) void {
    self.item_damage = damage;
}

/// java: ItemStack.getMaxDamage()I
pub fn getMaxDamage(self: *const ItemStack) i32 {
    return self.getItem().getMaxDamage();
}

/// java: ItemStack.damageItem(ILEntity;)V
pub fn damageItem(self: *ItemStack, amount: i32, entity: ?*Entity) void {
    if (self.isItemStackDamageable()) {
        self.item_damage +%= amount;
        if (self.item_damage > self.getMaxDamage()) {
            if (entity) |e| {
                if (asPlayer(e)) |player| {
                    player.addStat(stat_items_broken[@intCast(self.item_id)], 1);
                }
            }
            self.stack_size -%= 1;
            if (self.stack_size < 0) {
                self.stack_size = 0;
            }
            self.item_damage = 0;
        }
    }
}

/// java: ItemStack.hitEntity(LEntityLiving;LEntityPlayer;)V
pub fn hitEntity(self: *ItemStack, target: *EntityLiving, player: *EntityPlayer) void {
    const hit = oop.virtual(Item, "hitEntity", self.getItem(), .{ self, target, playerAsLiving(player) });
    if (hit) {
        player.addStat(stat_items_used[@intCast(self.item_id)], 1);
    }
}

// Server name: func_25124_a.
/// java: ItemStack.onDestroyBlock(IIIILEntityPlayer;)V
pub fn onDestroyBlock(self: *ItemStack, id: i32, x: i32, y: i32, z: i32, player: *EntityPlayer) void {
    const destroyed = oop.virtual(Item, "onBlockDestroyed", self.getItem(), .{ self, id, x, y, z, playerAsLiving(player) });
    if (destroyed) {
        player.addStat(stat_items_used[@intCast(self.item_id)], 1);
    }
}

/// java: ItemStack.getDamageVsEntity(LEntity;)I
pub fn getDamageVsEntity(self: *const ItemStack, entity: *Entity) i32 {
    return oop.virtual(Item, "getDamageVsEntity", self.getItem(), .{entity});
}

/// java: ItemStack.canHarvestBlock(LBlock;)Z
pub fn canHarvestBlock(self: *const ItemStack, block: *Block) bool {
    return oop.virtual(Item, "canHarvestBlock", self.getItem(), .{block});
}

// Server name: func_577_a.
/// java: ItemStack.func_1097_a(LEntityPlayer;)V
pub fn func_1097_a(_: *ItemStack, _: *EntityPlayer) void {}

/// java: ItemStack.useItemOnEntity(LEntityLiving;)V
pub fn useItemOnEntity(self: *ItemStack, entity: *EntityLiving) void {
    oop.virtual(Item, "saddleEntity", self.getItem(), .{ self, entity });
}

/// java: ItemStack.copy()LItemStack;
pub fn copy(self: *const ItemStack) ItemStack {
    return init(self.item_id, self.stack_size, self.item_damage);
}

/// java: ItemStack.areItemStacksEqual(LItemStack;LItemStack;)Z
pub fn areItemStacksEqual(a: ?*const ItemStack, b: ?*const ItemStack) bool {
    if (a == null and b == null) return true;
    if (a != null and b != null) return a.?.isItemStackEqual(b.?);
    return false;
}

/// java: ItemStack.isItemStackEqual(LItemStack;)Z
fn isItemStackEqual(self: *const ItemStack, other: *const ItemStack) bool {
    if (self.stack_size != other.stack_size) return false;
    if (self.item_id != other.item_id) return false;
    return self.item_damage == other.item_damage;
}

/// java: ItemStack.isItemEqual(LItemStack;)Z
pub fn isItemEqual(self: *const ItemStack, other: *const ItemStack) bool {
    return self.item_id == other.item_id and self.item_damage == other.item_damage;
}

/// java: ItemStack.getItemName()Ljava/lang/String; (client only)
pub fn getItemName(self: *ItemStack) ?[]const u8 {
    return oop.virtual(Item, "getItemNameIS", self.getItem(), .{self});
}

// Server name: func_20117_a.
/// java: ItemStack.copyItemStack(LItemStack;)LItemStack;
pub fn copyItemStack(stack: ?*const ItemStack) ?ItemStack {
    return if (stack) |s| s.copy() else null;
}

/// java: ItemStack.toString()Ljava/lang/String;
pub fn toString(self: *const ItemStack, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    return std.fmt.allocPrint(gpa, "{d}x{s}@{d}", .{ self.stack_size, oop.virtual(Item, "getItemName", self.getItem(), .{}) orelse "null", self.item_damage });
}

// Server name: func_28143_a.
/// java: ItemStack.updateAnimation(LWorld;LEntity;IZ)V
pub fn updateAnimation(self: *ItemStack, world: *World, entity: *Entity, slot: i32, held: bool) void {
    if (self.animations_to_go > 0) {
        self.animations_to_go -%= 1;
    }
    self.getItem().onUpdate(self, world, entity, slot, held);
}

// Server name: func_28142_b.
/// java: ItemStack.onCrafting(LWorld;LEntityPlayer;)V
pub fn onCrafting(self: *ItemStack, world: *World, player: *EntityPlayer) void {
    player.addStat(stat_items_crafted[@intCast(self.item_id)], self.stack_size);
    self.getItem().onCreated(self, world, player);
}

// Server name: func_28144_c.
/// java: ItemStack.isStackEqual(LItemStack;)Z
pub fn isStackEqual(self: *const ItemStack, other: *const ItemStack) bool {
    return self.item_id == other.item_id and self.stack_size == other.stack_size and self.item_damage == other.item_damage;
}
