const std = @import("std");

const Blocks = @import("../block/Blocks.zig");
const CraftingManager = @import("CraftingManager.zig");

const RecipesCrafting = @This();

/// java: RecipesCrafting.<init>()V
pub fn init() RecipesCrafting {
    return .{};
}

/// java: RecipesCrafting.addRecipes(LCraftingManager;)V
pub fn addRecipes(_: *RecipesCrafting, manager: *CraftingManager) std.mem.Allocator.Error!void {
    try manager.addRecipe(.init(Blocks.id.chest, 1, 0), &.{ "###", "# #", "###" }, &.{.{ '#', CraftingManager.block(Blocks.id.planks) }});
    try manager.addRecipe(.init(Blocks.id.stoneOvenIdle, 1, 0), &.{ "###", "# #", "###" }, &.{.{ '#', CraftingManager.block(Blocks.id.cobblestone) }});
    try manager.addRecipe(.init(Blocks.id.workbench, 1, 0), &.{ "##", "##" }, &.{.{ '#', CraftingManager.block(Blocks.id.planks) }});
    try manager.addRecipe(.init(Blocks.id.sandStone, 1, 0), &.{ "##", "##" }, &.{.{ '#', CraftingManager.block(Blocks.id.sand) }});
}
