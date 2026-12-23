const std = @import("std");

const Blocks = @import("../block/Blocks.zig");
const CraftingManager = @import("CraftingManager.zig");
const Items = @import("Items.zig");

const RecipesFood = @This();

/// java: RecipesFood.<init>()V
pub fn init() RecipesFood {
    return .{};
}

/// java: RecipesFood.addRecipes(LCraftingManager;)V
pub fn addRecipes(_: *RecipesFood, manager: *CraftingManager) std.mem.Allocator.Error!void {
    try manager.addRecipe(.init(Items.id.bowlSoup, 1, 0), &.{ "Y", "X", "#" }, &.{ .{ 'X', CraftingManager.block(Blocks.id.mushroomBrown) }, .{ 'Y', CraftingManager.block(Blocks.id.mushroomRed) }, .{ '#', CraftingManager.item(Items.id.bowlEmpty) } });
    try manager.addRecipe(.init(Items.id.bowlSoup, 1, 0), &.{ "Y", "X", "#" }, &.{ .{ 'X', CraftingManager.block(Blocks.id.mushroomRed) }, .{ 'Y', CraftingManager.block(Blocks.id.mushroomBrown) }, .{ '#', CraftingManager.item(Items.id.bowlEmpty) } });
    try manager.addRecipe(.init(Items.id.cookie, 8, 0), &.{"#X#"}, &.{ .{ 'X', CraftingManager.stack(Items.id.dyePowder, 1, 3) }, .{ '#', CraftingManager.item(Items.id.wheat) } });
}
