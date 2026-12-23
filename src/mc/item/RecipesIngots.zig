const std = @import("std");

const Blocks = @import("../block/Blocks.zig");
const CraftingManager = @import("CraftingManager.zig");
const ItemStack = @import("ItemStack.zig");
const Items = @import("Items.zig");

const RecipesIngots = @This();

recipe_items: [4]struct { i32, ItemStack } = .{
    .{ Blocks.id.blockGold, .init(Items.id.ingotGold, 9, 0) },
    .{ Blocks.id.blockSteel, .init(Items.id.ingotIron, 9, 0) },
    .{ Blocks.id.blockDiamond, .init(Items.id.diamond, 9, 0) },
    .{ Blocks.id.blockLapis, .init(Items.id.dyePowder, 9, 4) },
},

/// java: RecipesIngots.<init>()V
pub fn init() RecipesIngots {
    return .{};
}

/// java: RecipesIngots.addRecipes(LCraftingManager;)V
pub fn addRecipes(self: *RecipesIngots, manager: *CraftingManager) std.mem.Allocator.Error!void {
    for (self.recipe_items) |entry| {
        const block, const stack = entry;
        try manager.addRecipe(.init(block, 1, 0), &.{ "###", "###", "###" }, &.{.{ '#', .{ .stack = stack } }});
        try manager.addRecipe(stack, &.{"#"}, &.{.{ '#', CraftingManager.block(block) }});
    }
}
