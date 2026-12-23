const std = @import("std");

const Blocks = @import("../block/Blocks.zig");
const CraftingManager = @import("CraftingManager.zig");
const Items = @import("Items.zig");

const RecipesTools = @This();

recipe_patterns: [4][3][]const u8 = .{
    .{ "XXX", " # ", " # " },
    .{ "X", "#", "#" },
    .{ "XX", "X#", " #" },
    .{ "XX", " #", " #" },
},
recipe_materials: [5]CraftingManager.Ingredient = .{
    CraftingManager.block(Blocks.id.planks),
    CraftingManager.block(Blocks.id.cobblestone),
    CraftingManager.item(Items.id.ingotIron),
    CraftingManager.item(Items.id.diamond),
    CraftingManager.item(Items.id.ingotGold),
},
recipe_items: [4][5]i32 = .{
    .{ Items.id.pickaxeWood, Items.id.pickaxeStone, Items.id.pickaxeSteel, Items.id.pickaxeDiamond, Items.id.pickaxeGold },
    .{ Items.id.shovelWood, Items.id.shovelStone, Items.id.shovelSteel, Items.id.shovelDiamond, Items.id.shovelGold },
    .{ Items.id.axeWood, Items.id.axeStone, Items.id.axeSteel, Items.id.axeDiamond, Items.id.axeGold },
    .{ Items.id.hoeWood, Items.id.hoeStone, Items.id.hoeSteel, Items.id.hoeDiamond, Items.id.hoeGold },
},

/// java: RecipesTools.<init>()V
pub fn init() RecipesTools {
    return .{};
}

/// java: RecipesTools.addRecipes(LCraftingManager;)V
pub fn addRecipes(self: *RecipesTools, manager: *CraftingManager) std.mem.Allocator.Error!void {
    for (self.recipe_materials, 0..) |material, i| {
        for (self.recipe_items, 0..) |row, j| {
            try manager.addRecipe(.init(row[i], 1, 0), &self.recipe_patterns[j], &.{ .{ '#', CraftingManager.item(Items.id.stick) }, .{ 'X', material } });
        }
    }

    try manager.addRecipe(.init(Items.id.shears, 1, 0), &.{ " #", "# " }, &.{.{ '#', CraftingManager.item(Items.id.ingotIron) }});
}
