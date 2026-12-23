const IRecipe = @import("IRecipe.zig");
const ItemStack = @import("ItemStack.zig");

const InventoryCrafting = @import("InventoryCrafting.zig");

const ShapedRecipes = @This();

recipe_width: i32,
recipe_height: i32,
recipe_items: []const ?ItemStack,
recipe_output: ItemStack,
recipe_output_item_id: i32,

/// java: ShapedRecipes.<init>(II[LItemStack;LItemStack;)V
pub fn init(width: i32, height: i32, items: []const ?ItemStack, output: ItemStack) ShapedRecipes {
    return .{
        .recipe_output_item_id = output.item_id,
        .recipe_width = width,
        .recipe_height = height,
        .recipe_items = items,
        .recipe_output = output,
    };
}

/// java: ShapedRecipes.getRecipeOutput()LItemStack;
pub fn getRecipeOutput(self: *ShapedRecipes) *ItemStack {
    return &self.recipe_output;
}

/// java: ShapedRecipes.matches(LInventoryCrafting;)Z
pub fn matches(self: *ShapedRecipes, crafting: *InventoryCrafting) bool {
    var x: i32 = 0;
    while (x <= 3 - self.recipe_width) : (x += 1) {
        var y: i32 = 0;
        while (y <= 3 - self.recipe_height) : (y += 1) {
            if (self.func_21137_a(crafting, x, y, true)) return true;
            if (self.func_21137_a(crafting, x, y, false)) return true;
        }
    }
    return false;
}

/// java: ShapedRecipes.func_21137_a(LInventoryCrafting;IIZ)Z
fn func_21137_a(self: *ShapedRecipes, crafting: *InventoryCrafting, off_x: i32, off_y: i32, mirrored: bool) bool {
    var x: i32 = 0;
    while (x < 3) : (x += 1) {
        var y: i32 = 0;
        while (y < 3) : (y += 1) {
            const rx = x - off_x;
            const ry = y - off_y;
            var wanted: ?ItemStack = null;
            if (rx >= 0 and ry >= 0 and rx < self.recipe_width and ry < self.recipe_height) {
                if (mirrored) {
                    wanted = self.recipe_items[@intCast(self.recipe_width - rx - 1 + ry * self.recipe_width)];
                } else {
                    wanted = self.recipe_items[@intCast(rx + ry * self.recipe_width)];
                }
            }

            const have = crafting.func_21103_b(x, y);
            if (have != null or wanted != null) {
                if ((have == null and wanted != null) or (have != null and wanted == null)) return false;
                if (wanted.?.item_id != have.?.item_id) return false;
                if (wanted.?.getItemDamage() != -1 and wanted.?.getItemDamage() != have.?.getItemDamage()) return false;
            }
        }
    }
    return true;
}

/// java: ShapedRecipes.getCraftingResult(LInventoryCrafting;)LItemStack;
pub fn getCraftingResult(self: *ShapedRecipes, _: *InventoryCrafting) ItemStack {
    return .init(self.recipe_output.item_id, self.recipe_output.stack_size, self.recipe_output.getItemDamage());
}

/// java: ShapedRecipes.getRecipeSize()I
pub fn getRecipeSize(self: *ShapedRecipes) i32 {
    return self.recipe_width *% self.recipe_height;
}
