const side = @import("mc_options").side;

const ItemStack = @import("ItemStack.zig");

// TODO(port: containers)
const Container = opaque {};

const ICrafting = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    updateCraftingInventory: if (side == .server) *const fn (*anyopaque, *Container, []const ?*ItemStack) void else void,
    updateCraftingInventorySlot: *const fn (*anyopaque, *Container, i32, ?*ItemStack) void,
    updateCraftingInventoryInfo: *const fn (*anyopaque, *Container, i32, i32) void,
};

pub fn from(comptime T: type, impl: *T) ICrafting {
    const gen = struct {
        fn call_updateCraftingInventory(p: *anyopaque, container: *Container, items: []const ?*ItemStack) void {
            T.updateCraftingInventory(@ptrCast(@alignCast(p)), container, items);
        }
        fn call_updateCraftingInventorySlot(p: *anyopaque, container: *Container, slot: i32, stack: ?*ItemStack) void {
            T.updateCraftingInventorySlot(@ptrCast(@alignCast(p)), container, slot, stack);
        }
        fn call_updateCraftingInventoryInfo(p: *anyopaque, container: *Container, id: i32, value: i32) void {
            T.updateCraftingInventoryInfo(@ptrCast(@alignCast(p)), container, id, value);
        }
        const vtable: VTable = .{
            .updateCraftingInventory = if (side == .server) call_updateCraftingInventory else {},
            .updateCraftingInventorySlot = call_updateCraftingInventorySlot,
            .updateCraftingInventoryInfo = call_updateCraftingInventoryInfo,
        };
    };
    return .{ .ptr = impl, .vtable = &gen.vtable };
}

/// java: ICrafting.updateCraftingInventory(LContainer;Ljava/util/List;)V
pub fn updateCraftingInventory(self: ICrafting, container: *Container, items: []const ?*ItemStack) void {
    if (comptime side != .server) unreachable; // server-only method
    self.vtable.updateCraftingInventory(self.ptr, container, items);
}

/// java: ICrafting.func_20159_a(LContainer;ILItemStack;)V
pub fn updateCraftingInventorySlot(self: ICrafting, container: *Container, slot: i32, stack: ?*ItemStack) void {
    self.vtable.updateCraftingInventorySlot(self.ptr, container, slot, stack);
}

/// java: ICrafting.func_20158_a(LContainer;II)V
pub fn updateCraftingInventoryInfo(self: ICrafting, container: *Container, id: i32, value: i32) void {
    self.vtable.updateCraftingInventoryInfo(self.ptr, container, id, value);
}
