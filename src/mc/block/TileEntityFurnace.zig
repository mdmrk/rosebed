const std = @import("std");

const java = @import("java");
const oop = java.oop;

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const FurnaceRecipes = @import("../item/FurnaceRecipes.zig");
const Items = @import("../item/Items.zig");
const ItemStack = @import("../item/ItemStack.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const NBTTagList = @import("../nbt/NBTTagList.zig");
const Block = @import("Block.zig");
const BlockFurnace = @import("BlockFurnace.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");
const TileEntity = @import("TileEntity.zig");

const TileEntityFurnace = @This();

pub const Base = TileEntity;

base: TileEntity,
// Stands in for the garbage collector: stacks made here come from it and are never freed.
gpa: std.mem.Allocator,
furnace_item_stacks: [3]?*ItemStack = @splat(null),
// The length of the Java array.
length: usize = 3,
furnace_burn_time: i32 = 0,
current_item_burn_time: i32 = 0,
furnace_cook_time: i32 = 0,

/// java: TileEntityFurnace.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*TileEntityFurnace {
    const self = try gpa.create(TileEntityFurnace);
    self.* = .{ .base = .init(), .gpa = gpa };
    self.base.kind = .furnace;
    return self;
}

/// java: TileEntityFurnace.getSizeInventory()I
pub fn getSizeInventory(self: *TileEntityFurnace) i32 {
    return @intCast(self.length);
}

/// java: TileEntityFurnace.getStackInSlot(I)LItemStack;
pub fn getStackInSlot(self: *TileEntityFurnace, var1: i32) ?*ItemStack {
    return self.furnace_item_stacks[@intCast(var1)];
}

/// java: TileEntityFurnace.decrStackSize(II)LItemStack;
pub fn decrStackSize(self: *TileEntityFurnace, var1: i32, var2: i32) ?*ItemStack {
    const slot = &self.furnace_item_stacks[@intCast(var1)];
    if (slot.* != null) {
        var var3: *ItemStack = undefined;
        if (slot.*.?.stack_size <= var2) {
            var3 = slot.*.?;
            slot.* = null;
            return var3;
        } else {
            var3 = self.gpa.create(ItemStack) catch @panic("OOM");
            var3.* = slot.*.?.splitStack(var2);
            if (slot.*.?.stack_size == 0) {
                slot.* = null;
            }

            return var3;
        }
    } else {
        return null;
    }
}

/// java: TileEntityFurnace.setInventorySlotContents(ILItemStack;)V
pub fn setInventorySlotContents(self: *TileEntityFurnace, var1: i32, var2: ?*ItemStack) void {
    self.furnace_item_stacks[@intCast(var1)] = var2;
    if (var2 != null and var2.?.stack_size > self.getInventoryStackLimit()) {
        var2.?.stack_size = self.getInventoryStackLimit();
    }
}

/// java: TileEntityFurnace.getInvName()Ljava/lang/String;
pub fn getInvName(_: *TileEntityFurnace) []const u8 {
    return "Furnace";
}

/// java: TileEntityFurnace.readFromNBT(LNBTTagCompound;)V
pub fn readFromNBT(self: *TileEntityFurnace, var1: *NBTTagCompound) void {
    self.base.readFromNBT(var1);
    const var2 = var1.getTagList("Items") catch @panic("OOM");
    self.furnace_item_stacks = @splat(null);
    self.length = @intCast(self.getSizeInventory());

    var var3: i32 = 0;
    while (var3 < var2.tagCount()) : (var3 += 1) {
        const var4 = oop.cast(NBTTagCompound, var2.tagAt(var3));
        const var5: i8 = var4.getByte("Slot");
        if (var5 >= 0 and var5 < self.length) {
            const stack = self.gpa.create(ItemStack) catch @panic("OOM");
            stack.* = ItemStack.initFromNBT(var4);
            self.furnace_item_stacks[@intCast(var5)] = stack;
        }
    }

    self.furnace_burn_time = var1.getShort("BurnTime");
    self.furnace_cook_time = var1.getShort("CookTime");
    self.current_item_burn_time = self.getItemBurnTime(self.furnace_item_stacks[1]);
}

/// java: TileEntityFurnace.writeToNBT(LNBTTagCompound;)V
pub fn writeToNBT(self: *TileEntityFurnace, var1: *NBTTagCompound) void {
    self.base.writeToNBT(var1);
    var1.setShort("BurnTime", java.int.i2s(self.furnace_burn_time)) catch @panic("OOM");
    var1.setShort("CookTime", java.int.i2s(self.furnace_cook_time)) catch @panic("OOM");
    const var2 = NBTTagList.init(self.gpa) catch @panic("OOM");

    var var3: i32 = 0;
    while (var3 < self.length) : (var3 += 1) {
        if (self.furnace_item_stacks[@intCast(var3)]) |stack| {
            const var4 = NBTTagCompound.init(self.gpa) catch @panic("OOM");
            var4.setByte("Slot", @truncate(var3)) catch @panic("OOM");
            _ = stack.writeToNBT(var4) catch @panic("OOM");
            var2.setTag(&var4.base) catch @panic("OOM");
        }
    }

    var1.setTag("Items", &var2.base) catch @panic("OOM");
}

/// java: TileEntityFurnace.getInventoryStackLimit()I
pub fn getInventoryStackLimit(_: *TileEntityFurnace) i32 {
    return 64;
}

/// java: TileEntityFurnace.getCookProgressScaled(I)I (client only)
pub fn getCookProgressScaled(self: *const TileEntityFurnace, var1: i32) i32 {
    return java.int.idiv(self.furnace_cook_time *% var1, 200);
}

/// java: TileEntityFurnace.getBurnTimeRemainingScaled(I)I (client only)
pub fn getBurnTimeRemainingScaled(self: *TileEntityFurnace, var1: i32) i32 {
    if (self.current_item_burn_time == 0) {
        self.current_item_burn_time = 200;
    }

    return java.int.idiv(self.furnace_burn_time *% var1, self.current_item_burn_time);
}

/// java: TileEntityFurnace.isBurning()Z
pub fn isBurning(self: *const TileEntityFurnace) bool {
    return self.furnace_burn_time > 0;
}

/// java: TileEntityFurnace.updateEntity()V
pub fn updateEntity(self: *TileEntityFurnace) void {
    const var1 = self.furnace_burn_time > 0;
    var var2 = false;
    if (self.furnace_burn_time > 0) {
        self.furnace_burn_time -%= 1;
    }

    if (!self.base.world_obj.?.isMultiplayerWorld()) {
        if (self.furnace_burn_time == 0 and self.canSmelt()) {
            self.furnace_burn_time = self.getItemBurnTime(self.furnace_item_stacks[1]);
            self.current_item_burn_time = self.furnace_burn_time;
            if (self.furnace_burn_time > 0) {
                var2 = true;
                if (self.furnace_item_stacks[1] != null) {
                    self.furnace_item_stacks[1].?.stack_size -%= 1;
                    if (self.furnace_item_stacks[1].?.stack_size == 0) {
                        self.furnace_item_stacks[1] = null;
                    }
                }
            }
        }

        if (self.isBurning() and self.canSmelt()) {
            self.furnace_cook_time +%= 1;
            if (self.furnace_cook_time == 200) {
                self.furnace_cook_time = 0;
                self.smeltItem();
                var2 = true;
            }
        } else {
            self.furnace_cook_time = 0;
        }

        if (var1 != (self.furnace_burn_time > 0)) {
            var2 = true;
            BlockFurnace.updateFurnaceBlockState(self.furnace_burn_time > 0, self.base.world_obj.?, self.base.x_coord, self.base.y_coord, self.base.z_coord);
        }
    }

    if (var2) {
        self.base.onInventoryChanged();
    }
}

/// java: TileEntityFurnace.canSmelt()Z
fn canSmelt(self: *TileEntityFurnace) bool {
    if (self.furnace_item_stacks[0] == null) {
        return false;
    } else {
        const var1 = FurnaceRecipes.smelting().getSmeltingResult(self.furnace_item_stacks[0].?.getItem().shifted_index);
        if (var1 == null) return false;
        const output = self.furnace_item_stacks[2] orelse return true;
        if (!output.isItemEqual(var1.?)) return false;
        if (output.stack_size < self.getInventoryStackLimit() and output.stack_size < output.getMaxStackSize()) return true;
        return output.stack_size < var1.?.getMaxStackSize();
    }
}

/// java: TileEntityFurnace.smeltItem()V
pub fn smeltItem(self: *TileEntityFurnace) void {
    if (self.canSmelt()) {
        const var1 = FurnaceRecipes.smelting().getSmeltingResult(self.furnace_item_stacks[0].?.getItem().shifted_index).?;
        if (self.furnace_item_stacks[2] == null) {
            const result = self.gpa.create(ItemStack) catch @panic("OOM");
            result.* = var1.copy();
            self.furnace_item_stacks[2] = result;
        } else if (self.furnace_item_stacks[2].?.item_id == var1.item_id) {
            self.furnace_item_stacks[2].?.stack_size +%= 1;
        }

        self.furnace_item_stacks[0].?.stack_size -%= 1;
        if (self.furnace_item_stacks[0].?.stack_size <= 0) {
            self.furnace_item_stacks[0] = null;
        }
    }
}

/// java: TileEntityFurnace.getItemBurnTime(LItemStack;)I
fn getItemBurnTime(_: *TileEntityFurnace, var1: ?*ItemStack) i32 {
    if (var1 == null) {
        return 0;
    } else {
        const var2 = var1.?.getItem().shifted_index;
        if (var2 < 256 and Block.blocksList[@intCast(var2)].?.block_material == Material.wood) return 300;
        if (var2 == Items.id.stick) return 100;
        if (var2 == Items.id.coal) return 1600;
        if (var2 == Items.id.bucketLava) return 20000;
        return if (var2 == Blocks.id.sapling) 100 else 0;
    }
}

// Inherited, for IInventory.
pub fn onInventoryChanged(self: *TileEntityFurnace) void {
    self.base.onInventoryChanged();
}

/// java: TileEntityFurnace.canInteractWith(LEntityPlayer;)Z
pub fn canInteractWith(self: *TileEntityFurnace, var1: *EntityPlayer) bool {
    return if (self.base.world_obj.?.getBlockTileEntity(self.base.x_coord, self.base.y_coord, self.base.z_coord) != &self.base)
        false
    else
        !(var1.base.base.getDistanceSq(@as(f64, @floatFromInt(self.base.x_coord)) + 0.5, @as(f64, @floatFromInt(self.base.y_coord)) + 0.5, @as(f64, @floatFromInt(self.base.z_coord)) + 0.5) > 64.0);
}
