const IRecipe = @import("IRecipe.zig");
const ItemStack = @import("ItemStack.zig");

const InventoryCrafting = @import("InventoryCrafting.zig");

const ShapelessRecipes = @This();

recipe_output: ItemStack,
recipe_items: []const ItemStack,

/// java: ShapelessRecipes.<init>(LItemStack;Ljava/util/List;)V
pub fn init(output: ItemStack, items: []const ItemStack) ShapelessRecipes {
    return .{ .recipe_output = output, .recipe_items = items };
}

/// java: ShapelessRecipes.getRecipeOutput()LItemStack;
pub fn getRecipeOutput(self: *ShapelessRecipes) *ItemStack {
    return &self.recipe_output;
}

/// java: ShapelessRecipes.matches(LInventoryCrafting;)Z
pub fn matches(self: *ShapelessRecipes, crafting: *InventoryCrafting) bool {
    // The grid removes at most 9 entries, so a longer list never empties.
    if (self.recipe_items.len > 9) return false;
    var buf: [9]ItemStack = undefined;
    @memcpy(buf[0..self.recipe_items.len], self.recipe_items);
    var len = self.recipe_items.len;

    var y: i32 = 0;
    while (y < 3) : (y += 1) {
        var x: i32 = 0;
        while (x < 3) : (x += 1) {
            if (crafting.func_21103_b(x, y)) |have| {
                var found = false;
                for (buf[0..len], 0..) |wanted, i| {
                    if (have.item_id == wanted.item_id and (wanted.getItemDamage() == -1 or have.getItemDamage() == wanted.getItemDamage())) {
                        found = true;
                        @memmove(buf[i .. len - 1], buf[i + 1 .. len]);
                        len -= 1;
                        break;
                    }
                }
                if (!found) return false;
            }
        }
    }
    return len == 0;
}

/// java: ShapelessRecipes.getCraftingResult(LInventoryCrafting;)LItemStack;
pub fn getCraftingResult(self: *ShapelessRecipes, _: *InventoryCrafting) ItemStack {
    return self.recipe_output.copy();
}

/// java: ShapelessRecipes.getRecipeSize()I
pub fn getRecipeSize(self: *ShapelessRecipes) i32 {
    return @intCast(self.recipe_items.len);
}
