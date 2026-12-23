const CraftingManager = @import("CraftingManager.zig");
const IRecipe = @import("IRecipe.zig");
const ShapedRecipes = @import("ShapedRecipes.zig");
const ShapelessRecipes = @import("ShapelessRecipes.zig");

const RecipeSorter = @This();

crafting_manager: *CraftingManager,

/// java: RecipeSorter.<init>(LCraftingManager;)V
pub fn init(manager: *CraftingManager) RecipeSorter {
    return .{ .crafting_manager = manager };
}

/// java: RecipeSorter.compareRecipes(LIRecipe;LIRecipe;)I
pub fn compareRecipes(_: RecipeSorter, a: IRecipe, b: IRecipe) i32 {
    if (a.instanceOf(ShapelessRecipes) and b.instanceOf(ShapedRecipes)) return 1;
    if (b.instanceOf(ShapelessRecipes) and a.instanceOf(ShapedRecipes)) return -1;
    if (b.getRecipeSize() < a.getRecipeSize()) return -1;
    return if (b.getRecipeSize() > a.getRecipeSize()) 1 else 0;
}

/// java: RecipeSorter.compare(Ljava/lang/Object;Ljava/lang/Object;)I
pub fn compare(self: RecipeSorter, a: IRecipe, b: IRecipe) i32 {
    return self.compareRecipes(a, b);
}
