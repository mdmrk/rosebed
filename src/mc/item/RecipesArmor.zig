const std = @import("std");

const Blocks = @import("../block/Blocks.zig");
const CraftingManager = @import("CraftingManager.zig");
const Items = @import("Items.zig");

const RecipesArmor = @This();

recipe_patterns: [4][]const []const u8 = .{
    &.{ "XXX", "X X" },
    &.{ "X X", "XXX", "XXX" },
    &.{ "XXX", "X X", "X X" },
    &.{ "X X", "X X" },
},
recipe_materials: [5]CraftingManager.Ingredient = .{
    CraftingManager.item(Items.id.leather),
    CraftingManager.block(Blocks.id.fire),
    CraftingManager.item(Items.id.ingotIron),
    CraftingManager.item(Items.id.diamond),
    CraftingManager.item(Items.id.ingotGold),
},
recipe_items: [4][5]i32 = .{
    .{ Items.id.helmetLeather, Items.id.helmetChain, Items.id.helmetSteel, Items.id.helmetDiamond, Items.id.helmetGold },
    .{ Items.id.plateLeather, Items.id.plateChain, Items.id.plateSteel, Items.id.plateDiamond, Items.id.plateGold },
    .{ Items.id.legsLeather, Items.id.legsChain, Items.id.legsSteel, Items.id.legsDiamond, Items.id.legsGold },
    .{ Items.id.bootsLeather, Items.id.bootsChain, Items.id.bootsSteel, Items.id.bootsDiamond, Items.id.bootsGold },
},

/// java: RecipesArmor.<init>()V
pub fn init() RecipesArmor {
    return .{};
}

/// java: RecipesArmor.addRecipes(LCraftingManager;)V
pub fn addRecipes(self: *RecipesArmor, manager: *CraftingManager) std.mem.Allocator.Error!void {
    for (self.recipe_materials, 0..) |material, i| {
        for (self.recipe_items, 0..) |row, j| {
            try manager.addRecipe(.init(row[i], 1, 0), self.recipe_patterns[j], &.{.{ 'X', material }});
        }
    }
}
