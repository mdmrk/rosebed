const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Manager = mc.CraftingManager;
const ItemStack = mc.ItemStack;
const Grid = mc.InventoryCrafting;

fn triple(stack: ?ItemStack) [3]i32 {
    const s = stack orelse return .{ 0, 0, 0 };
    return .{ s.item_id, s.stack_size, s.getItemDamage() };
}

fn expectInts(r: *const fixture.Record, i: usize, actual: []const i32) !void {
    var buf: [256]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[i], &buf), actual);
}

fn expectStacks(r: *const fixture.Record, i: usize, stacks: []const ?ItemStack) !void {
    var out: [27]i32 = undefined;
    for (stacks, 0..) |s, k| out[k * 3 ..][0..3].* = triple(s);
    try expectInts(r, i, out[0 .. stacks.len * 3]);
}

test "crafting and smelting recipes are those of b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    const manager = try Manager.init(gpa);
    defer manager.deinit();
    var furnace = try mc.FurnaceRecipes.init(gpa);
    defer furnace.deinit();
    const recipes = manager.getRecipeList();
    const sorter: mc.RecipeSorter = .init(manager);

    var it = fixture.iter(@embedFile("fixtures/CraftingManager.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("getRecipeList")) {
            try r.expect(i32, 0, @intCast(recipes.items.len));
            // The process-wide instances, built on first use.
            try r.expect(i32, 0, @intCast(Manager.getInstance().getRecipeList().items.len));
            try std.testing.expectEqual(furnace.getSmeltingList().count(), mc.FurnaceRecipes.smelting().getSmeltingList().count());
        } else if (r.is("shaped")) {
            const recipe = recipes.items[@intCast(r.arg(i32, 0))];
            try std.testing.expect(recipe.instanceOf(mc.ShapedRecipes));
            const shaped: *mc.ShapedRecipes = @ptrCast(@alignCast(recipe.ptr));
            try r.expect(i32, 0, shaped.recipe_width);
            try r.expect(i32, 1, shaped.recipe_height);
            try r.expect(i32, 2, recipe.getRecipeSize());
            try expectInts(r, 3, &triple(recipe.getRecipeOutput().*));
            try expectStacks(r, 4, shaped.recipe_items);
        } else if (r.is("shapeless")) {
            const recipe = recipes.items[@intCast(r.arg(i32, 0))];
            try std.testing.expect(recipe.instanceOf(mc.ShapelessRecipes));
            const shapeless: *mc.ShapelessRecipes = @ptrCast(@alignCast(recipe.ptr));
            try r.expect(i32, 0, recipe.getRecipeSize());
            try expectInts(r, 1, &triple(recipe.getRecipeOutput().*));
            var stacks: [9]?ItemStack = undefined;
            for (shapeless.recipe_items, 0..) |s, i| stacks[i] = s;
            try expectStacks(r, 2, stacks[0..shapeless.recipe_items.len]);
        } else if (r.is("compare")) {
            const a = recipes.items[@intCast(r.arg(i32, 0))];
            const b = recipes.items[@intCast(r.arg(i32, 1))];
            try r.expect(i32, 0, sorter.compare(a, b));
        } else if (r.is("getSmeltingList")) {
            try r.expect(i32, 0, @intCast(furnace.getSmeltingList().count()));
        } else if (r.is("smeltingOrder")) {
            var keys: [16]i32 = undefined;
            var len: usize = 0;
            var entries = furnace.getSmeltingList().iterator();
            while (entries.next()) |node| : (len += 1) keys[len] = node.key;
            try expectInts(r, 0, keys[0..len]);
        } else if (r.is("getSmeltingResult")) {
            const result = furnace.getSmeltingResult(r.arg(i32, 0));
            try expectInts(r, 0, &triple(if (result) |s| s.* else null));
        } else if (r.is("findMatchingRecipe")) {
            var cells: [27]i32 = undefined;
            const flat = fixture.parseArray(i32, r.args[1], &cells);
            var stacks: [9]ItemStack = undefined;
            var list: [9]?*ItemStack = @splat(null);
            for (0..flat.len / 3) |i| {
                if (flat[i * 3] == 0) continue;
                stacks[i] = .init(flat[i * 3], flat[i * 3 + 1], flat[i * 3 + 2]);
                list[i] = &stacks[i];
            }
            // Matching reads only the stacks and the width.
            var grid: Grid = .{ .stack_list = list[0 .. flat.len / 3], .width = r.arg(i32, 0), .gpa = gpa, .event_handler = undefined };
            try expectInts(r, 0, &triple(manager.findMatchingRecipe(&grid)));
            var which: [256]i32 = undefined;
            var len: usize = 0;
            for (recipes.items, 0..) |recipe, i| {
                if (recipe.matches(&grid)) {
                    which[len] = @intCast(i);
                    len += 1;
                }
            }
            try expectInts(r, 1, which[0..len]);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
