const InventoryCrafting = @import("InventoryCrafting.zig");
const ItemStack = @import("ItemStack.zig");

const IRecipe = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    matches: *const fn (*anyopaque, *InventoryCrafting) bool,
    getCraftingResult: *const fn (*anyopaque, *InventoryCrafting) ItemStack,
    getRecipeSize: *const fn (*anyopaque) i32,
    getRecipeOutput: *const fn (*anyopaque) *ItemStack,
};

pub fn from(comptime T: type, impl: *T) IRecipe {
    return .{ .ptr = impl, .vtable = vtableOf(T) };
}

pub fn instanceOf(self: IRecipe, comptime T: type) bool {
    return self.vtable == vtableOf(T);
}

fn vtableOf(comptime T: type) *const VTable {
    const gen = struct {
        fn call_matches(p: *anyopaque, crafting: *InventoryCrafting) bool {
            return T.matches(@ptrCast(@alignCast(p)), crafting);
        }
        fn call_getCraftingResult(p: *anyopaque, crafting: *InventoryCrafting) ItemStack {
            return T.getCraftingResult(@ptrCast(@alignCast(p)), crafting);
        }
        fn call_getRecipeSize(p: *anyopaque) i32 {
            return T.getRecipeSize(@ptrCast(@alignCast(p)));
        }
        fn call_getRecipeOutput(p: *anyopaque) *ItemStack {
            return T.getRecipeOutput(@ptrCast(@alignCast(p)));
        }
        const vtable: VTable = .{
            .matches = call_matches,
            .getCraftingResult = call_getCraftingResult,
            .getRecipeSize = call_getRecipeSize,
            .getRecipeOutput = call_getRecipeOutput,
        };
    };
    return &gen.vtable;
}

/// java: IRecipe.matches(LInventoryCrafting;)Z
pub fn matches(self: IRecipe, crafting: *InventoryCrafting) bool {
    return self.vtable.matches(self.ptr, crafting);
}

/// java: IRecipe.getCraftingResult(LInventoryCrafting;)LItemStack;
pub fn getCraftingResult(self: IRecipe, crafting: *InventoryCrafting) ItemStack {
    return self.vtable.getCraftingResult(self.ptr, crafting);
}

/// java: IRecipe.getRecipeSize()I
pub fn getRecipeSize(self: IRecipe) i32 {
    return self.vtable.getRecipeSize(self.ptr);
}

/// java: IRecipe.getRecipeOutput()LItemStack;
pub fn getRecipeOutput(self: IRecipe) *ItemStack {
    return self.vtable.getRecipeOutput(self.ptr);
}
