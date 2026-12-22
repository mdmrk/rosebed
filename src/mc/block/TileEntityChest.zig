const std = @import("std");

const oop = @import("java").oop;

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const ItemStack = @import("../item/ItemStack.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const NBTTagList = @import("../nbt/NBTTagList.zig");
const TileEntity = @import("TileEntity.zig");

const TileEntityChest = @This();

pub const Base = TileEntity;

base: TileEntity,
// Stands in for the garbage collector: stacks made here come from it and are never freed.
gpa: std.mem.Allocator,
chest_contents: [36]?*ItemStack = @splat(null),
// The length of the Java array, 36 until readFromNBT replaces it.
length: usize = 36,

/// java: TileEntityChest.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*TileEntityChest {
    const self = try gpa.create(TileEntityChest);
    self.* = .{ .base = .init(), .gpa = gpa };
    self.base.kind = .chest;
    return self;
}

/// java: TileEntityChest.getSizeInventory()I
pub fn getSizeInventory(_: *TileEntityChest) i32 {
    return 27;
}

/// java: TileEntityChest.getStackInSlot(I)LItemStack;
pub fn getStackInSlot(self: *TileEntityChest, var1: i32) ?*ItemStack {
    return self.chest_contents[0..self.length][@intCast(var1)];
}

/// java: TileEntityChest.decrStackSize(II)LItemStack;
pub fn decrStackSize(self: *TileEntityChest, var1: i32, var2: i32) ?*ItemStack {
    const slot = &self.chest_contents[0..self.length][@intCast(var1)];
    if (slot.* != null) {
        var var3: *ItemStack = undefined;
        if (slot.*.?.stack_size <= var2) {
            var3 = slot.*.?;
            slot.* = null;
            self.base.onInventoryChanged();
            return var3;
        } else {
            var3 = self.gpa.create(ItemStack) catch @panic("OOM");
            var3.* = slot.*.?.splitStack(var2);
            if (slot.*.?.stack_size == 0) {
                slot.* = null;
            }

            self.base.onInventoryChanged();
            return var3;
        }
    } else {
        return null;
    }
}

/// java: TileEntityChest.setInventorySlotContents(ILItemStack;)V
pub fn setInventorySlotContents(self: *TileEntityChest, var1: i32, var2: ?*ItemStack) void {
    self.chest_contents[0..self.length][@intCast(var1)] = var2;
    if (var2 != null and var2.?.stack_size > self.getInventoryStackLimit()) {
        var2.?.stack_size = self.getInventoryStackLimit();
    }

    self.base.onInventoryChanged();
}

/// java: TileEntityChest.getInvName()Ljava/lang/String;
pub fn getInvName(_: *TileEntityChest) []const u8 {
    return "Chest";
}

/// java: TileEntityChest.readFromNBT(LNBTTagCompound;)V
pub fn readFromNBT(self: *TileEntityChest, var1: *NBTTagCompound) void {
    self.base.readFromNBT(var1);
    const var2 = var1.getTagList("Items") catch @panic("OOM");
    self.chest_contents = @splat(null);
    self.length = @intCast(self.getSizeInventory());

    var var3: i32 = 0;
    while (var3 < var2.tagCount()) : (var3 += 1) {
        const var4 = oop.cast(NBTTagCompound, var2.tagAt(var3));
        const var5 = @as(i32, var4.getByte("Slot")) & 255;
        if (var5 >= 0 and var5 < self.length) {
            const stack = self.gpa.create(ItemStack) catch @panic("OOM");
            stack.* = ItemStack.initFromNBT(var4);
            self.chest_contents[@intCast(var5)] = stack;
        }
    }
}

/// java: TileEntityChest.writeToNBT(LNBTTagCompound;)V
pub fn writeToNBT(self: *TileEntityChest, var1: *NBTTagCompound) void {
    self.base.writeToNBT(var1);
    const var2 = NBTTagList.init(self.gpa) catch @panic("OOM");

    var var3: i32 = 0;
    while (var3 < self.length) : (var3 += 1) {
        if (self.chest_contents[@intCast(var3)]) |stack| {
            const var4 = NBTTagCompound.init(self.gpa) catch @panic("OOM");
            var4.setByte("Slot", @truncate(var3)) catch @panic("OOM");
            _ = stack.writeToNBT(var4) catch @panic("OOM");
            var2.setTag(&var4.base) catch @panic("OOM");
        }
    }

    var1.setTag("Items", &var2.base) catch @panic("OOM");
}

/// java: TileEntityChest.getInventoryStackLimit()I
pub fn getInventoryStackLimit(_: *TileEntityChest) i32 {
    return 64;
}

// Inherited, for IInventory.
pub fn onInventoryChanged(self: *TileEntityChest) void {
    self.base.onInventoryChanged();
}

/// java: TileEntityChest.canInteractWith(LEntityPlayer;)Z
pub fn canInteractWith(self: *TileEntityChest, var1: *EntityPlayer) bool {
    return if (self.base.world_obj.?.getBlockTileEntity(self.base.x_coord, self.base.y_coord, self.base.z_coord) != &self.base)
        false
    else
        !(var1.base.base.getDistanceSq(@as(f64, @floatFromInt(self.base.x_coord)) + 0.5, @as(f64, @floatFromInt(self.base.y_coord)) + 0.5, @as(f64, @floatFromInt(self.base.z_coord)) + 0.5) > 64.0);
}
