const std = @import("std");

const Blocks = @import("../block/Blocks.zig");
const IRecipe = @import("IRecipe.zig");
const ItemStack = @import("ItemStack.zig");
const Items = @import("Items.zig");
const RecipeSorter = @import("RecipeSorter.zig");
const RecipesArmor = @import("RecipesArmor.zig");
const RecipesCrafting = @import("RecipesCrafting.zig");
const RecipesDyes = @import("RecipesDyes.zig");
const RecipesFood = @import("RecipesFood.zig");
const RecipesIngots = @import("RecipesIngots.zig");
const RecipesTools = @import("RecipesTools.zig");
const RecipesWeapons = @import("RecipesWeapons.zig");
const ShapedRecipes = @import("ShapedRecipes.zig");
const ShapelessRecipes = @import("ShapelessRecipes.zig");

const InventoryCrafting = @import("InventoryCrafting.zig");

const CraftingManager = @This();

// What Java's `Object...` holds: an Item, a Block or an ItemStack.
pub const Ingredient = union(enum) {
    item: i32,
    block: i32,
    stack: ItemStack,
};

pub const Key = struct { u8, Ingredient };

var instance: ?*CraftingManager = null;

// Owns the recipes and their ingredient arrays, which live as long as the manager.
arena: std.heap.ArenaAllocator,
recipes: std.ArrayList(IRecipe) = .empty,

pub fn item(id: i32) Ingredient {
    return .{ .item = id };
}

pub fn block(id: i32) Ingredient {
    return .{ .block = id };
}

pub fn stack(id: i32, size: i32, damage: i32) Ingredient {
    return .{ .stack = .init(id, size, damage) };
}

// Java initialises the class on first use; the singleton lives for the whole process.
/// java: CraftingManager.<clinit>()V
fn clinit() void {
    instance = init(std.heap.smp_allocator) catch @panic("OOM");
}

/// java: CraftingManager.getInstance()LCraftingManager;
pub fn getInstance() *CraftingManager {
    if (instance == null) clinit();
    return instance.?;
}

pub fn deinit(self: *CraftingManager) void {
    const gpa = self.arena.child_allocator;
    self.arena.deinit();
    gpa.destroy(self);
}

/// java: CraftingManager.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*CraftingManager {
    const self = try gpa.create(CraftingManager);
    self.* = .{ .arena = .init(gpa) };
    errdefer self.deinit();

    var tools: RecipesTools = .init();
    try tools.addRecipes(self);
    var weapons: RecipesWeapons = .init();
    try weapons.addRecipes(self);
    var ingots: RecipesIngots = .init();
    try ingots.addRecipes(self);
    var food: RecipesFood = .init();
    try food.addRecipes(self);
    var crafting: RecipesCrafting = .init();
    try crafting.addRecipes(self);
    var armor: RecipesArmor = .init();
    try armor.addRecipes(self);
    var dyes: RecipesDyes = .init();
    try dyes.addRecipes(self);
    try self.addRecipe(.init(Items.id.paper, 3, 0), &.{"###"}, &.{.{ '#', item(Items.id.reed) }});
    try self.addRecipe(.init(Items.id.book, 1, 0), &.{ "#", "#", "#" }, &.{.{ '#', item(Items.id.paper) }});
    try self.addRecipe(.init(Blocks.id.fence, 2, 0), &.{ "###", "###" }, &.{.{ '#', item(Items.id.stick) }});
    try self.addRecipe(.init(Blocks.id.jukebox, 1, 0), &.{ "###", "#X#", "###" }, &.{ .{ '#', block(Blocks.id.planks) }, .{ 'X', item(Items.id.diamond) } });
    try self.addRecipe(.init(Blocks.id.musicBlock, 1, 0), &.{ "###", "#X#", "###" }, &.{ .{ '#', block(Blocks.id.planks) }, .{ 'X', item(Items.id.redstone) } });
    try self.addRecipe(.init(Blocks.id.bookShelf, 1, 0), &.{ "###", "XXX", "###" }, &.{ .{ '#', block(Blocks.id.planks) }, .{ 'X', item(Items.id.book) } });
    try self.addRecipe(.init(Blocks.id.blockSnow, 1, 0), &.{ "##", "##" }, &.{.{ '#', item(Items.id.snowball) }});
    try self.addRecipe(.init(Blocks.id.blockClay, 1, 0), &.{ "##", "##" }, &.{.{ '#', item(Items.id.clay) }});
    try self.addRecipe(.init(Blocks.id.brick, 1, 0), &.{ "##", "##" }, &.{.{ '#', item(Items.id.brick) }});
    try self.addRecipe(.init(Blocks.id.glowStone, 1, 0), &.{ "##", "##" }, &.{.{ '#', item(Items.id.lightStoneDust) }});
    try self.addRecipe(.init(Blocks.id.cloth, 1, 0), &.{ "##", "##" }, &.{.{ '#', item(Items.id.silk) }});
    try self.addRecipe(.init(Blocks.id.tnt, 1, 0), &.{ "X#X", "#X#", "X#X" }, &.{ .{ 'X', item(Items.id.gunpowder) }, .{ '#', block(Blocks.id.sand) } });
    try self.addRecipe(.init(Blocks.id.stairSingle, 3, 3), &.{"###"}, &.{.{ '#', block(Blocks.id.cobblestone) }});
    try self.addRecipe(.init(Blocks.id.stairSingle, 3, 0), &.{"###"}, &.{.{ '#', block(Blocks.id.stone) }});
    try self.addRecipe(.init(Blocks.id.stairSingle, 3, 1), &.{"###"}, &.{.{ '#', block(Blocks.id.sandStone) }});
    try self.addRecipe(.init(Blocks.id.stairSingle, 3, 2), &.{"###"}, &.{.{ '#', block(Blocks.id.planks) }});
    try self.addRecipe(.init(Blocks.id.ladder, 2, 0), &.{ "# #", "###", "# #" }, &.{.{ '#', item(Items.id.stick) }});
    try self.addRecipe(.init(Items.id.doorWood, 1, 0), &.{ "##", "##", "##" }, &.{.{ '#', block(Blocks.id.planks) }});
    try self.addRecipe(.init(Blocks.id.trapdoor, 2, 0), &.{ "###", "###" }, &.{.{ '#', block(Blocks.id.planks) }});
    try self.addRecipe(.init(Items.id.doorSteel, 1, 0), &.{ "##", "##", "##" }, &.{.{ '#', item(Items.id.ingotIron) }});
    try self.addRecipe(.init(Items.id.sign, 1, 0), &.{ "###", "###", " X " }, &.{ .{ '#', block(Blocks.id.planks) }, .{ 'X', item(Items.id.stick) } });
    try self.addRecipe(.init(Items.id.cake, 1, 0), &.{ "AAA", "BEB", "CCC" }, &.{ .{ 'A', item(Items.id.bucketMilk) }, .{ 'B', item(Items.id.sugar) }, .{ 'C', item(Items.id.wheat) }, .{ 'E', item(Items.id.egg) } });
    try self.addRecipe(.init(Items.id.sugar, 1, 0), &.{"#"}, &.{.{ '#', item(Items.id.reed) }});
    try self.addRecipe(.init(Blocks.id.planks, 4, 0), &.{"#"}, &.{.{ '#', block(Blocks.id.wood) }});
    try self.addRecipe(.init(Items.id.stick, 4, 0), &.{ "#", "#" }, &.{.{ '#', block(Blocks.id.planks) }});
    try self.addRecipe(.init(Blocks.id.torchWood, 4, 0), &.{ "X", "#" }, &.{ .{ 'X', item(Items.id.coal) }, .{ '#', item(Items.id.stick) } });
    try self.addRecipe(.init(Blocks.id.torchWood, 4, 0), &.{ "X", "#" }, &.{ .{ 'X', stack(Items.id.coal, 1, 1) }, .{ '#', item(Items.id.stick) } });
    try self.addRecipe(.init(Items.id.bowlEmpty, 4, 0), &.{ "# #", " # " }, &.{.{ '#', block(Blocks.id.planks) }});
    try self.addRecipe(.init(Blocks.id.rail, 16, 0), &.{ "X X", "X#X", "X X" }, &.{ .{ 'X', item(Items.id.ingotIron) }, .{ '#', item(Items.id.stick) } });
    try self.addRecipe(.init(Blocks.id.railPowered, 6, 0), &.{ "X X", "X#X", "XRX" }, &.{ .{ 'X', item(Items.id.ingotGold) }, .{ 'R', item(Items.id.redstone) }, .{ '#', item(Items.id.stick) } });
    try self.addRecipe(.init(Blocks.id.railDetector, 6, 0), &.{ "X X", "X#X", "XRX" }, &.{ .{ 'X', item(Items.id.ingotIron) }, .{ 'R', item(Items.id.redstone) }, .{ '#', block(Blocks.id.pressurePlateStone) } });
    try self.addRecipe(.init(Items.id.minecartEmpty, 1, 0), &.{ "# #", "###" }, &.{.{ '#', item(Items.id.ingotIron) }});
    try self.addRecipe(.init(Blocks.id.pumpkinLantern, 1, 0), &.{ "A", "B" }, &.{ .{ 'A', block(Blocks.id.pumpkin) }, .{ 'B', block(Blocks.id.torchWood) } });
    try self.addRecipe(.init(Items.id.minecartCrate, 1, 0), &.{ "A", "B" }, &.{ .{ 'A', block(Blocks.id.chest) }, .{ 'B', item(Items.id.minecartEmpty) } });
    try self.addRecipe(.init(Items.id.minecartPowered, 1, 0), &.{ "A", "B" }, &.{ .{ 'A', block(Blocks.id.stoneOvenIdle) }, .{ 'B', item(Items.id.minecartEmpty) } });
    try self.addRecipe(.init(Items.id.boat, 1, 0), &.{ "# #", "###" }, &.{.{ '#', block(Blocks.id.planks) }});
    try self.addRecipe(.init(Items.id.bucketEmpty, 1, 0), &.{ "# #", " # " }, &.{.{ '#', item(Items.id.ingotIron) }});
    try self.addRecipe(.init(Items.id.flintAndSteel, 1, 0), &.{ "A ", " B" }, &.{ .{ 'A', item(Items.id.ingotIron) }, .{ 'B', item(Items.id.flint) } });
    try self.addRecipe(.init(Items.id.bread, 1, 0), &.{"###"}, &.{.{ '#', item(Items.id.wheat) }});
    try self.addRecipe(.init(Blocks.id.stairCompactPlanks, 4, 0), &.{ "#  ", "## ", "###" }, &.{.{ '#', block(Blocks.id.planks) }});
    try self.addRecipe(.init(Items.id.fishingRod, 1, 0), &.{ "  #", " #X", "# X" }, &.{ .{ '#', item(Items.id.stick) }, .{ 'X', item(Items.id.silk) } });
    try self.addRecipe(.init(Blocks.id.stairCompactCobblestone, 4, 0), &.{ "#  ", "## ", "###" }, &.{.{ '#', block(Blocks.id.cobblestone) }});
    try self.addRecipe(.init(Items.id.painting, 1, 0), &.{ "###", "#X#", "###" }, &.{ .{ '#', item(Items.id.stick) }, .{ 'X', block(Blocks.id.cloth) } });
    try self.addRecipe(.init(Items.id.appleGold, 1, 0), &.{ "###", "#X#", "###" }, &.{ .{ '#', block(Blocks.id.blockGold) }, .{ 'X', item(Items.id.appleRed) } });
    try self.addRecipe(.init(Blocks.id.lever, 1, 0), &.{ "X", "#" }, &.{ .{ '#', block(Blocks.id.cobblestone) }, .{ 'X', item(Items.id.stick) } });
    try self.addRecipe(.init(Blocks.id.torchRedstoneActive, 1, 0), &.{ "X", "#" }, &.{ .{ '#', item(Items.id.stick) }, .{ 'X', item(Items.id.redstone) } });
    try self.addRecipe(.init(Items.id.redstoneRepeater, 1, 0), &.{ "#X#", "III" }, &.{ .{ '#', block(Blocks.id.torchRedstoneActive) }, .{ 'X', item(Items.id.redstone) }, .{ 'I', block(Blocks.id.stone) } });
    try self.addRecipe(.init(Items.id.pocketSundial, 1, 0), &.{ " # ", "#X#", " # " }, &.{ .{ '#', item(Items.id.ingotGold) }, .{ 'X', item(Items.id.redstone) } });
    try self.addRecipe(.init(Items.id.compass, 1, 0), &.{ " # ", "#X#", " # " }, &.{ .{ '#', item(Items.id.ingotIron) }, .{ 'X', item(Items.id.redstone) } });
    try self.addRecipe(.init(Items.id.mapItem, 1, 0), &.{ "###", "#X#", "###" }, &.{ .{ '#', item(Items.id.paper) }, .{ 'X', item(Items.id.compass) } });
    try self.addRecipe(.init(Blocks.id.button, 1, 0), &.{ "#", "#" }, &.{.{ '#', block(Blocks.id.stone) }});
    try self.addRecipe(.init(Blocks.id.pressurePlateStone, 1, 0), &.{"##"}, &.{.{ '#', block(Blocks.id.stone) }});
    try self.addRecipe(.init(Blocks.id.pressurePlatePlanks, 1, 0), &.{"##"}, &.{.{ '#', block(Blocks.id.planks) }});
    try self.addRecipe(.init(Blocks.id.dispenser, 1, 0), &.{ "###", "#X#", "#R#" }, &.{ .{ '#', block(Blocks.id.cobblestone) }, .{ 'X', item(Items.id.bow) }, .{ 'R', item(Items.id.redstone) } });
    try self.addRecipe(.init(Blocks.id.pistonBase, 1, 0), &.{ "TTT", "#X#", "#R#" }, &.{ .{ '#', block(Blocks.id.cobblestone) }, .{ 'X', item(Items.id.ingotIron) }, .{ 'R', item(Items.id.redstone) }, .{ 'T', block(Blocks.id.planks) } });
    try self.addRecipe(.init(Blocks.id.pistonStickyBase, 1, 0), &.{ "S", "P" }, &.{ .{ 'S', item(Items.id.slimeBall) }, .{ 'P', block(Blocks.id.pistonBase) } });
    try self.addRecipe(.init(Items.id.bed, 1, 0), &.{ "###", "XXX" }, &.{ .{ '#', block(Blocks.id.cloth) }, .{ 'X', block(Blocks.id.planks) } });
    // Collections.sort and std.mem.sort are both stable.
    const sorter: RecipeSorter = .init(self);
    std.mem.sort(IRecipe, self.recipes.items, sorter, lessThan);
    std.log.scoped(.stdout).info("{d} recipes", .{self.recipes.items.len});
    return self;
}

fn lessThan(sorter: RecipeSorter, a: IRecipe, b: IRecipe) bool {
    return sorter.compare(a, b) < 0;
}

/// java: CraftingManager.addRecipe(LItemStack;[Ljava/lang/Object;)V
pub fn addRecipe(self: *CraftingManager, output: ItemStack, pattern: []const []const u8, keys: []const Key) std.mem.Allocator.Error!void {
    const a = self.arena.allocator();
    var cells: std.ArrayList(u8) = .empty;
    var width: usize = 0;
    var height: usize = 0;
    for (pattern) |row| {
        height += 1;
        width = row.len;
        try cells.appendSlice(a, row);
    }

    var map: [256]?ItemStack = @splat(null);
    for (keys) |key| {
        map[key[0]] = switch (key[1]) {
            .item => |id| .init(id, 1, 0),
            .block => |id| .init(id, 1, -1),
            .stack => |s| s,
        };
    }

    const items = try a.alloc(?ItemStack, width * height);
    for (items, 0..) |*cell, i| {
        cell.* = if (map[cells.items[i]]) |s| s.copy() else null;
    }

    const recipe = try a.create(ShapedRecipes);
    recipe.* = .init(@intCast(width), @intCast(height), items, output);
    try self.recipes.append(a, .from(ShapedRecipes, recipe));
}

/// java: CraftingManager.addShapelessRecipe(LItemStack;[Ljava/lang/Object;)V
pub fn addShapelessRecipe(self: *CraftingManager, output: ItemStack, ingredients: []const Ingredient) std.mem.Allocator.Error!void {
    const a = self.arena.allocator();
    const list = try a.alloc(ItemStack, ingredients.len);
    for (ingredients, list) |ingredient, *entry| {
        entry.* = switch (ingredient) {
            .stack => |s| s.copy(),
            .item, .block => |id| .init(id, 1, 0),
        };
    }
    const recipe = try a.create(ShapelessRecipes);
    recipe.* = .init(output, list);
    try self.recipes.append(a, .from(ShapelessRecipes, recipe));
}

// The result is a new stack, returned by value for the caller to store.
/// java: CraftingManager.findMatchingRecipe(LInventoryCrafting;)LItemStack;
pub fn findMatchingRecipe(self: *CraftingManager, crafting: *InventoryCrafting) ?ItemStack {
    for (self.recipes.items) |recipe| {
        if (recipe.matches(crafting)) return recipe.getCraftingResult(crafting);
    }
    return null;
}

/// java: CraftingManager.getRecipeList()Ljava/util/List;
pub fn getRecipeList(self: *CraftingManager) *std.ArrayList(IRecipe) {
    return &self.recipes;
}
