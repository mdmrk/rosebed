const std = @import("std");

const BlockCloth = @import("../block/BlockCloth.zig");
const Blocks = @import("../block/Blocks.zig");
const CraftingManager = @import("CraftingManager.zig");
const Items = @import("Items.zig");

const RecipesDyes = @This();

/// java: RecipesDyes.<init>()V
pub fn init() RecipesDyes {
    return .{};
}

/// java: RecipesDyes.addRecipes(LCraftingManager;)V
pub fn addRecipes(_: *RecipesDyes, manager: *CraftingManager) std.mem.Allocator.Error!void {
    const dye = Items.id.dyePowder;
    var i: i32 = 0;
    while (i < 16) : (i += 1) {
        try manager.addShapelessRecipe(.init(Blocks.id.cloth, 1, BlockCloth.func_21035_d(i)), &.{ CraftingManager.stack(dye, 1, i), CraftingManager.stack(Blocks.id.cloth, 1, 0) });
    }

    try manager.addShapelessRecipe(.init(dye, 2, 11), &.{CraftingManager.block(Blocks.id.plantYellow)});
    try manager.addShapelessRecipe(.init(dye, 2, 1), &.{CraftingManager.block(Blocks.id.plantRed)});
    try manager.addShapelessRecipe(.init(dye, 3, 15), &.{CraftingManager.item(Items.id.bone)});
    try manager.addShapelessRecipe(.init(dye, 2, 9), &.{ CraftingManager.stack(dye, 1, 1), CraftingManager.stack(dye, 1, 15) });
    try manager.addShapelessRecipe(.init(dye, 2, 14), &.{ CraftingManager.stack(dye, 1, 1), CraftingManager.stack(dye, 1, 11) });
    try manager.addShapelessRecipe(.init(dye, 2, 10), &.{ CraftingManager.stack(dye, 1, 2), CraftingManager.stack(dye, 1, 15) });
    try manager.addShapelessRecipe(.init(dye, 2, 8), &.{ CraftingManager.stack(dye, 1, 0), CraftingManager.stack(dye, 1, 15) });
    try manager.addShapelessRecipe(.init(dye, 2, 7), &.{ CraftingManager.stack(dye, 1, 8), CraftingManager.stack(dye, 1, 15) });
    try manager.addShapelessRecipe(.init(dye, 3, 7), &.{ CraftingManager.stack(dye, 1, 0), CraftingManager.stack(dye, 1, 15), CraftingManager.stack(dye, 1, 15) });
    try manager.addShapelessRecipe(.init(dye, 2, 12), &.{ CraftingManager.stack(dye, 1, 4), CraftingManager.stack(dye, 1, 15) });
    try manager.addShapelessRecipe(.init(dye, 2, 6), &.{ CraftingManager.stack(dye, 1, 4), CraftingManager.stack(dye, 1, 2) });
    try manager.addShapelessRecipe(.init(dye, 2, 5), &.{ CraftingManager.stack(dye, 1, 4), CraftingManager.stack(dye, 1, 1) });
    try manager.addShapelessRecipe(.init(dye, 2, 13), &.{ CraftingManager.stack(dye, 1, 5), CraftingManager.stack(dye, 1, 9) });
    try manager.addShapelessRecipe(.init(dye, 3, 13), &.{ CraftingManager.stack(dye, 1, 4), CraftingManager.stack(dye, 1, 1), CraftingManager.stack(dye, 1, 9) });
    try manager.addShapelessRecipe(.init(dye, 4, 13), &.{ CraftingManager.stack(dye, 1, 4), CraftingManager.stack(dye, 1, 1), CraftingManager.stack(dye, 1, 1), CraftingManager.stack(dye, 1, 15) });
}
