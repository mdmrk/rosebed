const std = @import("std");

const java = @import("java");

const oop = java.oop;

const Block = @import("../block/Block.zig");
const Item = @import("../item/Item.zig");
const ItemArmor = @import("../item/ItemArmor.zig");
const ItemStack = @import("../item/ItemStack.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const NBTTagList = @import("../nbt/NBTTagList.zig");
const Entity = @import("Entity.zig");
const EntityPlayer = @import("EntityPlayer.zig");

const InventoryPlayer = @This();

main_inventory: [36]?*ItemStack = @splat(null),
armor_inventory: [4]?*ItemStack = @splat(null),
current_item: i32 = 0,
item_stack: ?*ItemStack = null,
inventory_changed: bool = false,

// The Java field `player` is the enclosing struct: an inventory only ever lives inside its player.
/// java: InventoryPlayer.<init>(LEntityPlayer;)V
pub fn init() InventoryPlayer {
    return .{};
}

pub fn owner(self: *InventoryPlayer) *EntityPlayer {
    return @alignCast(@fieldParentPtr("inventory", self));
}

fn newStack(self: *InventoryPlayer, value: ItemStack) *ItemStack {
    const stack = oop.cast(Entity, self.owner()).gpa.create(ItemStack) catch @panic("OOM");
    stack.* = value;
    return stack;
}

/// java: InventoryPlayer.getCurrentItem()LItemStack;
pub fn getCurrentItem(self: *const InventoryPlayer) ?*ItemStack {
    return if (self.current_item < 9 and self.current_item >= 0) self.main_inventory[@intCast(self.current_item)] else null;
}

/// java: InventoryPlayer.func_25054_e()I (server only)
pub fn func_25054_e() i32 {
    return 9;
}

/// java: InventoryPlayer.getInventorySlotContainItem(I)I
fn getInventorySlotContainItem(self: *const InventoryPlayer, id: i32) i32 {
    for (self.main_inventory, 0..) |slot, i| {
        if (slot != null and slot.?.item_id == id) return @intCast(i);
    }
    return -1;
}

/// java: InventoryPlayer.storeItemStack(LItemStack;)I
fn storeItemStack(self: *InventoryPlayer, stack: *const ItemStack) i32 {
    for (self.main_inventory, 0..) |slot, i| {
        if (slot) |s| {
            if (s.item_id == stack.item_id and s.isStackable() and s.stack_size < s.getMaxStackSize() and s.stack_size < self.getInventoryStackLimit() and (!s.getHasSubtypes() or s.getItemDamage() == stack.getItemDamage())) {
                return @intCast(i);
            }
        }
    }
    return -1;
}

/// java: InventoryPlayer.getFirstEmptyStack()I
fn getFirstEmptyStack(self: *const InventoryPlayer) i32 {
    for (self.main_inventory, 0..) |slot, i| {
        if (slot == null) return @intCast(i);
    }
    return -1;
}

/// java: InventoryPlayer.setCurrentItem(IZ)V (client only)
pub fn setCurrentItem(self: *InventoryPlayer, id: i32, _: bool) void {
    const slot = self.getInventorySlotContainItem(id);
    if (slot >= 0 and slot < 9) {
        self.current_item = slot;
    }
}

/// java: InventoryPlayer.changeCurrentItem(I)V (client only)
pub fn changeCurrentItem(self: *InventoryPlayer, amount: i32) void {
    var step = amount;
    if (step > 0) {
        step = 1;
    }
    if (step < 0) {
        step = -1;
    }

    self.current_item -%= step;
    while (self.current_item < 0) {
        self.current_item +%= 9;
    }
    while (self.current_item >= 9) {
        self.current_item -%= 9;
    }
}

/// java: InventoryPlayer.storePartialItemStack(LItemStack;)I
fn storePartialItemStack(self: *InventoryPlayer, stack: *const ItemStack) i32 {
    const id = stack.item_id;
    var size = stack.stack_size;
    var slot = self.storeItemStack(stack);
    if (slot < 0) {
        slot = self.getFirstEmptyStack();
    }

    if (slot < 0) return size;

    const i: usize = @intCast(slot);
    if (self.main_inventory[i] == null) {
        self.main_inventory[i] = self.newStack(.init(id, 0, stack.getItemDamage()));
    }
    const into = self.main_inventory[i].?;

    var moved = size;
    if (size > into.getMaxStackSize() -% into.stack_size) {
        moved = into.getMaxStackSize() -% into.stack_size;
    }
    if (moved > self.getInventoryStackLimit() -% into.stack_size) {
        moved = self.getInventoryStackLimit() -% into.stack_size;
    }

    if (moved == 0) return size;

    size -%= moved;
    into.stack_size +%= moved;
    into.animations_to_go = 5;
    return size;
}

/// java: InventoryPlayer.decrementAnimations()V
pub fn decrementAnimations(self: *InventoryPlayer) void {
    const entity = oop.cast(Entity, self.owner());
    var i: i32 = 0;
    while (i < self.main_inventory.len) : (i += 1) {
        if (self.main_inventory[@intCast(i)]) |stack| {
            stack.updateAnimation(entity.world_obj.?, entity, i, self.current_item == i);
        }
    }
}

/// java: InventoryPlayer.consumeInventoryItem(I)Z
pub fn consumeInventoryItem(self: *InventoryPlayer, id: i32) bool {
    const slot = self.getInventorySlotContainItem(id);
    if (slot < 0) return false;

    const i: usize = @intCast(slot);
    self.main_inventory[i].?.stack_size -%= 1;
    if (self.main_inventory[i].?.stack_size <= 0) {
        self.main_inventory[i] = null;
    }
    return true;
}

// Never keeps `stack` itself: callers may hand in a local.
/// java: InventoryPlayer.addItemStackToInventory(LItemStack;)Z
pub fn addItemStackToInventory(self: *InventoryPlayer, stack: *ItemStack) bool {
    if (stack.isItemDamaged()) {
        const slot = self.getFirstEmptyStack();
        if (slot >= 0) {
            const i: usize = @intCast(slot);
            self.main_inventory[i] = self.newStack(ItemStack.copyItemStack(stack).?);
            self.main_inventory[i].?.animations_to_go = 5;
            stack.stack_size = 0;
            return true;
        } else {
            return false;
        }
    } else {
        var before: i32 = undefined;
        while (true) {
            before = stack.stack_size;
            stack.stack_size = self.storePartialItemStack(stack);
            if (!(stack.stack_size > 0 and stack.stack_size < before)) break;
        }
        return stack.stack_size < before;
    }
}

/// java: InventoryPlayer.decrStackSize(II)LItemStack;
pub fn decrStackSize(self: *InventoryPlayer, slot_in: i32, amount: i32) ?*ItemStack {
    var slot = slot_in;
    var slots: []?*ItemStack = &self.main_inventory;
    if (slot >= self.main_inventory.len) {
        slots = &self.armor_inventory;
        slot -= @intCast(self.main_inventory.len);
    }

    const i: usize = @intCast(slot);
    if (slots[i]) |held| {
        if (held.stack_size <= amount) {
            slots[i] = null;
            return held;
        } else {
            const split = self.newStack(held.splitStack(amount));
            if (held.stack_size == 0) {
                slots[i] = null;
            }
            return split;
        }
    } else {
        return null;
    }
}

/// java: InventoryPlayer.setInventorySlotContents(ILItemStack;)V
pub fn setInventorySlotContents(self: *InventoryPlayer, slot_in: i32, stack: ?*ItemStack) void {
    var slot = slot_in;
    var slots: []?*ItemStack = &self.main_inventory;
    if (slot >= slots.len) {
        slot -= @intCast(slots.len);
        slots = &self.armor_inventory;
    }
    slots[@intCast(slot)] = stack;
}

/// java: InventoryPlayer.getStrVsBlock(LBlock;)F
pub fn getStrVsBlock(self: *InventoryPlayer, block: *Block) f32 {
    var strength: f32 = 1.0;
    if (self.main_inventory[@intCast(self.current_item)]) |stack| {
        strength *= stack.getStrVsBlock(block);
    }
    return strength;
}

/// java: InventoryPlayer.writeToNBT(LNBTTagList;)LNBTTagList;
pub fn writeToNBT(self: *InventoryPlayer, list: *NBTTagList) *NBTTagList {
    for (self.main_inventory, 0..) |slot, i| {
        if (slot) |stack| writeSlot(list, stack, @intCast(i));
    }
    for (self.armor_inventory, 0..) |slot, i| {
        if (slot) |stack| writeSlot(list, stack, @intCast(i + 100));
    }
    return list;
}

fn writeSlot(list: *NBTTagList, stack: *const ItemStack, slot: i32) void {
    const tag = NBTTagCompound.init(list.base.gpa) catch @panic("OOM");
    tag.setByte("Slot", @truncate(slot)) catch @panic("OOM");
    _ = stack.writeToNBT(tag) catch @panic("OOM");
    list.setTag(&tag.base) catch @panic("OOM");
}

/// java: InventoryPlayer.readFromNBT(LNBTTagList;)V
pub fn readFromNBT(self: *InventoryPlayer, list: *NBTTagList) void {
    self.main_inventory = @splat(null);
    self.armor_inventory = @splat(null);

    var i: i32 = 0;
    while (i < list.tagCount()) : (i += 1) {
        const tag = oop.cast(NBTTagCompound, list.tagAt(i));
        const slot = @as(i32, tag.getByte("Slot")) & 255;
        const value = ItemStack.initFromNBT(tag);
        if (Item.itemsList[@intCast(value.item_id)] != null) {
            const stack = self.newStack(value);
            if (slot >= 0 and slot < self.main_inventory.len) {
                self.main_inventory[@intCast(slot)] = stack;
            }
            if (slot >= 100 and slot < self.armor_inventory.len + 100) {
                self.armor_inventory[@intCast(slot - 100)] = stack;
            }
        }
    }
}

/// java: InventoryPlayer.getSizeInventory()I
pub fn getSizeInventory(self: *InventoryPlayer) i32 {
    return @intCast(self.main_inventory.len + 4);
}

/// java: InventoryPlayer.getStackInSlot(I)LItemStack;
pub fn getStackInSlot(self: *InventoryPlayer, slot_in: i32) ?*ItemStack {
    var slot = slot_in;
    var slots: []?*ItemStack = &self.main_inventory;
    if (slot >= slots.len) {
        slot -= @intCast(slots.len);
        slots = &self.armor_inventory;
    }
    return slots[@intCast(slot)];
}

/// java: InventoryPlayer.getInvName()Ljava/lang/String;
pub fn getInvName(_: *InventoryPlayer) []const u8 {
    return "Inventory";
}

/// java: InventoryPlayer.getInventoryStackLimit()I
pub fn getInventoryStackLimit(_: *InventoryPlayer) i32 {
    return 64;
}

/// java: InventoryPlayer.getDamageVsEntity(LEntity;)I
pub fn getDamageVsEntity(self: *InventoryPlayer, entity: *Entity) i32 {
    return if (self.getStackInSlot(self.current_item)) |stack| stack.getDamageVsEntity(entity) else 1;
}

/// java: InventoryPlayer.canHarvestBlock(LBlock;)Z
pub fn canHarvestBlock(self: *InventoryPlayer, block: *Block) bool {
    if (block.block_material.getIsHarvestable()) {
        return true;
    } else {
        return if (self.getStackInSlot(self.current_item)) |stack| stack.canHarvestBlock(block) else false;
    }
}

/// java: InventoryPlayer.armorItemInSlot(I)LItemStack; (client only)
pub fn armorItemInSlot(self: *const InventoryPlayer, slot: i32) ?*ItemStack {
    return self.armor_inventory[@intCast(slot)];
}

/// java: InventoryPlayer.getTotalArmorValue()I
pub fn getTotalArmorValue(self: *const InventoryPlayer) i32 {
    var reduce: i32 = 0;
    var left: i32 = 0;
    var total: i32 = 0;

    for (self.armor_inventory) |slot| {
        if (slot != null and oop.instanceOf(ItemArmor, slot.?.getItem())) {
            const max = slot.?.getMaxDamage();
            const damage = slot.?.getItemDamageForDisplay();
            left +%= max -% damage;
            total +%= max;
            reduce +%= oop.cast(ItemArmor, slot.?.getItem()).damage_reduce_amount;
        }
    }

    if (total == 0) return 0;
    return java.int.idiv((reduce -% 1) *% left, total) +% 1;
}

/// java: InventoryPlayer.damageArmor(I)V
pub fn damageArmor(self: *InventoryPlayer, amount: i32) void {
    for (0..self.armor_inventory.len) |i| {
        if (self.armor_inventory[i] != null and oop.instanceOf(ItemArmor, self.armor_inventory[i].?.getItem())) {
            self.armor_inventory[i].?.damageItem(amount, oop.cast(Entity, self.owner()));
            if (self.armor_inventory[i].?.stack_size == 0) {
                self.armor_inventory[i].?.func_1097_a(self.owner());
                self.armor_inventory[i] = null;
            }
        }
    }
}

/// java: InventoryPlayer.dropAllItems()V
pub fn dropAllItems(self: *InventoryPlayer) void {
    for (0..self.main_inventory.len) |i| {
        if (self.main_inventory[i]) |stack| {
            self.owner().dropPlayerItemWithRandomChoice(stack, true);
            self.main_inventory[i] = null;
        }
    }
    for (0..self.armor_inventory.len) |i| {
        if (self.armor_inventory[i]) |stack| {
            self.owner().dropPlayerItemWithRandomChoice(stack, true);
            self.armor_inventory[i] = null;
        }
    }
}

/// java: InventoryPlayer.onInventoryChanged()V
pub fn onInventoryChanged(self: *InventoryPlayer) void {
    self.inventory_changed = true;
}

/// java: InventoryPlayer.setItemStack(LItemStack;)V
pub fn setItemStack(self: *InventoryPlayer, stack: ?*ItemStack) void {
    self.item_stack = stack;
    oop.virtual(EntityPlayer, "onItemStackChanged", self.owner(), .{stack});
}

/// java: InventoryPlayer.getItemStack()LItemStack;
pub fn getItemStack(self: *const InventoryPlayer) ?*ItemStack {
    return self.item_stack;
}

/// java: InventoryPlayer.canInteractWith(LEntityPlayer;)Z
pub fn canInteractWith(self: *InventoryPlayer, player: *EntityPlayer) bool {
    const mine = oop.cast(Entity, self.owner());
    return if (mine.is_dead) false else !(oop.cast(Entity, player).getDistanceSqToEntity(mine) > 64.0);
}

/// java: InventoryPlayer.func_28018_c(LItemStack;)Z
pub fn func_28018_c(self: *const InventoryPlayer, stack: *const ItemStack) bool {
    for (self.armor_inventory) |slot| {
        if (slot != null and slot.?.isStackEqual(stack)) return true;
    }
    for (self.main_inventory) |slot| {
        if (slot != null and slot.?.isStackEqual(stack)) return true;
    }
    return false;
}
