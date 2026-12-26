const std = @import("std");

const Blocks = @import("../block/Blocks.zig");
const ItemStack = @import("../item/ItemStack.zig");
const Items = @import("../item/Items.zig");
const Achievement = @import("Achievement.zig");

pub var minDisplayColumn: i32 = 0;
pub var minDisplayRow: i32 = 0;
pub var maxDisplayColumn: i32 = 0;
pub var maxDisplayRow: i32 = 0;
pub var achievementList: std.ArrayList(*Achievement) = .empty;
pub var openInventory: ?*Achievement = null;
pub var mineWood: ?*Achievement = null;
pub var buildWorkBench: ?*Achievement = null;
pub var buildPickaxe: ?*Achievement = null;
pub var buildFurnace: ?*Achievement = null;
pub var acquireIron: ?*Achievement = null;
pub var buildHoe: ?*Achievement = null;
pub var makeBread: ?*Achievement = null;
pub var bakeCake: ?*Achievement = null;
pub var buildBetterPickaxe: ?*Achievement = null;
pub var cookFish: ?*Achievement = null;
pub var onARail: ?*Achievement = null;
pub var buildSword: ?*Achievement = null;
pub var killEnemy: ?*Achievement = null;
pub var killCow: ?*Achievement = null;
pub var flyPig: ?*Achievement = null;

var initialised = false;

// `new ItemStack(item)` and `new ItemStack(block)`, by id: the registries need not exist.
fn new(id: i32, name: []const u8, column: i32, row: i32, stack_id: i32, parent: ?*Achievement) *Achievement {
    return Achievement.init(id, name, column, row, ItemStack.init(stack_id, 1, 0), parent);
}

/// java: AchievementList.<clinit>()V
fn clinit() void {
    if (initialised) return;
    initialised = true;
    const item = Items.id;
    const block = Blocks.id;
    openInventory = new(0, "openInventory", 0, 0, item.book, null).func_27089_a().registerAchievement();
    mineWood = new(1, "mineWood", 2, 1, block.wood, openInventory).registerAchievement();
    buildWorkBench = new(2, "buildWorkBench", 4, -1, block.workbench, mineWood).registerAchievement();
    buildPickaxe = new(3, "buildPickaxe", 4, 2, item.pickaxeWood, buildWorkBench).registerAchievement();
    buildFurnace = new(4, "buildFurnace", 3, 4, block.stoneOvenActive, buildPickaxe).registerAchievement();
    acquireIron = new(5, "acquireIron", 1, 4, item.ingotIron, buildFurnace).registerAchievement();
    buildHoe = new(6, "buildHoe", 2, -3, item.hoeWood, buildWorkBench).registerAchievement();
    makeBread = new(7, "makeBread", -1, -3, item.bread, buildHoe).registerAchievement();
    bakeCake = new(8, "bakeCake", 0, -5, item.cake, buildHoe).registerAchievement();
    buildBetterPickaxe = new(9, "buildBetterPickaxe", 6, 2, item.pickaxeStone, buildPickaxe).registerAchievement();
    cookFish = new(10, "cookFish", 2, 6, item.fishCooked, buildFurnace).registerAchievement();
    onARail = new(11, "onARail", 2, 3, block.rail, acquireIron).setSpecial().registerAchievement();
    buildSword = new(12, "buildSword", 6, -1, item.swordWood, buildWorkBench).registerAchievement();
    killEnemy = new(13, "killEnemy", 8, -1, item.bone, buildSword).registerAchievement();
    killCow = new(14, "killCow", 7, -3, item.leather, buildSword).registerAchievement();
    flyPig = new(15, "flyPig", 8, -4, item.saddle, killCow).setSpecial().registerAchievement();
    std.log.scoped(.stdout).info("{d} achievements", .{achievementList.items.len});
}

/// java: AchievementList.<init>()V
pub fn init() void {}

/// java: AchievementList.func_27374_a()V
pub fn func_27374_a() void {
    clinit();
}

/// Forgets the class initialisation, for `StatList.reset`.
pub fn reset() void {
    initialised = false;
    achievementList = .empty;
    minDisplayColumn = 0;
    minDisplayRow = 0;
    maxDisplayColumn = 0;
    maxDisplayRow = 0;
    inline for (.{ &openInventory, &mineWood, &buildWorkBench, &buildPickaxe, &buildFurnace, &acquireIron, &buildHoe, &makeBread, &bakeCake, &buildBetterPickaxe, &cookFish, &onARail, &buildSword, &killEnemy, &killCow, &flyPig }) |a| a.* = null;
}
