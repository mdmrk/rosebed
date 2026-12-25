const std = @import("std");

const java = @import("java");
const oop = java.oop;

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const ItemStack = @import("../item/ItemStack.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const NBTTagList = @import("../nbt/NBTTagList.zig");
const TileEntity = @import("TileEntity.zig");

const TileEntityDispenser = @This();

pub const Base = TileEntity;

base: TileEntity,
// Stands in for the garbage collector: stacks made here come from it and are never freed.
gpa: std.mem.Allocator,
dispenser_contents: [9]?*ItemStack = @splat(null),
// The length of the Java array.
length: usize = 9,
dispenser_random: java.Random = .init(0),

/// java: TileEntityDispenser.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*TileEntityDispenser {
    const self = try gpa.create(TileEntityDispenser);
    self.* = .{ .base = .init(), .gpa = gpa, .dispenser_random = .initUnseededOrZero() };
    self.base.kind = .dispenser;
    return self;
}

/// java: TileEntityDispenser.getSizeInventory()I
pub fn getSizeInventory(_: *TileEntityDispenser) i32 {
    return 9;
}

/// java: TileEntityDispenser.getStackInSlot(I)LItemStack;
pub fn getStackInSlot(self: *TileEntityDispenser, var1: i32) ?*ItemStack {
    return self.dispenser_contents[0..self.length][@intCast(var1)];
}

/// java: TileEntityDispenser.decrStackSize(II)LItemStack;
pub fn decrStackSize(self: *TileEntityDispenser, var1: i32, var2: i32) ?*ItemStack {
    const slot = &self.dispenser_contents[0..self.length][@intCast(var1)];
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

/// java: TileEntityDispenser.getRandomStackFromInventory()LItemStack;
pub fn getRandomStackFromInventory(self: *TileEntityDispenser) ?*ItemStack {
    var var1: i32 = -1;
    var var2: i32 = 1;

    var var3: i32 = 0;
    while (var3 < self.length) : (var3 += 1) {
        if (self.dispenser_contents[@intCast(var3)] != null) {
            const bound = var2;
            var2 +%= 1;
            if (self.dispenser_random.nextIntBound(bound) == 0) {
                var1 = var3;
            }
        }
    }

    if (var1 >= 0) {
        return self.decrStackSize(var1, 1);
    } else {
        return null;
    }
}

/// java: TileEntityDispenser.setInventorySlotContents(ILItemStack;)V
pub fn setInventorySlotContents(self: *TileEntityDispenser, var1: i32, var2: ?*ItemStack) void {
    self.dispenser_contents[0..self.length][@intCast(var1)] = var2;
    if (var2 != null and var2.?.stack_size > self.getInventoryStackLimit()) {
        var2.?.stack_size = self.getInventoryStackLimit();
    }

    self.base.onInventoryChanged();
}

/// java: TileEntityDispenser.getInvName()Ljava/lang/String;
pub fn getInvName(_: *TileEntityDispenser) []const u8 {
    return "Trap";
}

/// java: TileEntityDispenser.readFromNBT(LNBTTagCompound;)V
pub fn readFromNBT(self: *TileEntityDispenser, var1: *NBTTagCompound) void {
    self.base.readFromNBT(var1);
    const var2 = var1.getTagList("Items") catch @panic("OOM");
    self.dispenser_contents = @splat(null);
    self.length = @intCast(self.getSizeInventory());

    var var3: i32 = 0;
    while (var3 < var2.tagCount()) : (var3 += 1) {
        const var4 = oop.cast(NBTTagCompound, var2.tagAt(var3));
        const var5 = @as(i32, var4.getByte("Slot")) & 255;
        if (var5 >= 0 and var5 < self.length) {
            const stack = self.gpa.create(ItemStack) catch @panic("OOM");
            stack.* = ItemStack.initFromNBT(var4);
            self.dispenser_contents[@intCast(var5)] = stack;
        }
    }
}

/// java: TileEntityDispenser.writeToNBT(LNBTTagCompound;)V
pub fn writeToNBT(self: *TileEntityDispenser, var1: *NBTTagCompound) void {
    self.base.writeToNBT(var1);
    const var2 = NBTTagList.init(self.gpa) catch @panic("OOM");

    var var3: i32 = 0;
    while (var3 < self.length) : (var3 += 1) {
        if (self.dispenser_contents[@intCast(var3)]) |stack| {
            const var4 = NBTTagCompound.init(self.gpa) catch @panic("OOM");
            var4.setByte("Slot", @truncate(var3)) catch @panic("OOM");
            _ = stack.writeToNBT(var4) catch @panic("OOM");
            var2.setTag(&var4.base) catch @panic("OOM");
        }
    }

    var1.setTag("Items", &var2.base) catch @panic("OOM");
}

/// java: TileEntityDispenser.getInventoryStackLimit()I
pub fn getInventoryStackLimit(_: *TileEntityDispenser) i32 {
    return 64;
}

// Inherited, for IInventory.
pub fn onInventoryChanged(self: *TileEntityDispenser) void {
    self.base.onInventoryChanged();
}

/// java: TileEntityDispenser.canInteractWith(LEntityPlayer;)Z
pub fn canInteractWith(self: *TileEntityDispenser, var1: *EntityPlayer) bool {
    return if (self.base.world_obj.?.getBlockTileEntity(self.base.x_coord, self.base.y_coord, self.base.z_coord) != &self.base)
        false
    else
        !(var1.base.base.getDistanceSq(@as(f64, @floatFromInt(self.base.x_coord)) + 0.5, @as(f64, @floatFromInt(self.base.y_coord)) + 0.5, @as(f64, @floatFromInt(self.base.z_coord)) + 0.5) > 64.0);
}
