const std = @import("std");

const Blocks = @import("../block/Blocks.zig");
const CraftingManager = @import("CraftingManager.zig");
const Items = @import("Items.zig");

const RecipesWeapons = @This();

recipe_patterns: [1][3][]const u8 = .{
    .{ "X", "X", "#" },
},
recipe_materials: [5]CraftingManager.Ingredient = .{
    CraftingManager.block(Blocks.id.planks),
    CraftingManager.block(Blocks.id.cobblestone),
    CraftingManager.item(Items.id.ingotIron),
    CraftingManager.item(Items.id.diamond),
    CraftingManager.item(Items.id.ingotGold),
},
recipe_items: [1][5]i32 = .{
    .{ Items.id.swordWood, Items.id.swordStone, Items.id.swordSteel, Items.id.swordDiamond, Items.id.swordGold },
},

/// java: RecipesWeapons.<init>()V
pub fn init() RecipesWeapons {
    return .{};
}

/// java: RecipesWeapons.addRecipes(LCraftingManager;)V
pub fn addRecipes(self: *RecipesWeapons, manager: *CraftingManager) std.mem.Allocator.Error!void {
    for (self.recipe_materials, 0..) |material, i| {
        for (self.recipe_items, 0..) |row, j| {
            try manager.addRecipe(.init(row[i], 1, 0), &self.recipe_patterns[j], &.{ .{ '#', CraftingManager.item(Items.id.stick) }, .{ 'X', material } });
        }
    }

    try manager.addRecipe(.init(Items.id.bow, 1, 0), &.{ " #X", "# X", " #X" }, &.{ .{ 'X', CraftingManager.item(Items.id.silk) }, .{ '#', CraftingManager.item(Items.id.stick) } });
    try manager.addRecipe(.init(Items.id.arrow, 4, 0), &.{ "X", "#", "Y" }, &.{ .{ 'Y', CraftingManager.item(Items.id.feather) }, .{ 'X', CraftingManager.item(Items.id.flint) }, .{ '#', CraftingManager.item(Items.id.stick) } });
}
