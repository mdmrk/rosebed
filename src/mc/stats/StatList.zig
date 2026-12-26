const side = @import("mc_options").side;
const std = @import("std");

const java = @import("java");

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const CraftingManager = @import("../item/CraftingManager.zig");
const FurnaceRecipes = @import("../item/FurnaceRecipes.zig");
const Item = @import("../item/Item.zig");
const StatCollector = @import("../misc/StatCollector.zig");
const AchievementList = @import("AchievementList.zig");
const StatBase = @import("StatBase.zig");
const StatBasic = @import("StatBasic.zig");
const StatCrafting = @import("StatCrafting.zig");

const oop = java.oop;

pub var field_25169_C: std.AutoHashMapUnmanaged(i32, *StatBase) = .empty;
pub var field_25188_a: std.ArrayList(*StatBase) = .empty;
pub var field_25187_b: std.ArrayList(*StatBase) = .empty;
pub var field_25186_c: std.ArrayList(*StatBase) = .empty;
pub var field_25185_d: std.ArrayList(*StatBase) = .empty;
pub var startGameStat: ?*StatBase = null;
pub var createWorldStat: ?*StatBase = null;
pub var loadWorldStat: ?*StatBase = null;
pub var joinMultiplayerStat: ?*StatBase = null;
pub var leaveGameStat: ?*StatBase = null;
pub var minutesPlayedStat: ?*StatBase = null;
pub var distanceWalkedStat: ?*StatBase = null;
pub var distanceSwumStat: ?*StatBase = null;
pub var distanceFallenStat: ?*StatBase = null;
pub var distanceClimbedStat: ?*StatBase = null;
pub var distanceFlownStat: ?*StatBase = null;
pub var distanceDoveStat: ?*StatBase = null;
pub var distanceByMinecartStat: ?*StatBase = null;
pub var distanceByBoatStat: ?*StatBase = null;
pub var distanceByPigStat: ?*StatBase = null;
pub var jumpStat: ?*StatBase = null;
pub var dropStat: ?*StatBase = null;
pub var damageDealtStat: ?*StatBase = null;
pub var damageTakenStat: ?*StatBase = null;
pub var deathsStat: ?*StatBase = null;
pub var mobKillsStat: ?*StatBase = null;
pub var playerKillsStat: ?*StatBase = null;
pub var fishCaughtStat: ?*StatBase = null;
pub var mineBlockStatArray: [256]?*StatBase = @splat(null);
// Java creates these arrays on first use; an absent one and an empty one behave the same.
pub var field_25158_z: [32000]?*StatBase = @splat(null);
pub var field_25172_A: [32000]?*StatBase = @splat(null);
pub var field_25170_B: [32000]?*StatBase = @splat(null);
var field_25166_D: bool = false;
var field_25164_E: bool = false;

var initialised = false;
// Stats live as long as the class that holds them.
var arena: std.heap.ArenaAllocator = .init(std.heap.smp_allocator);

/// The allocator of every stat and of the lists that hold them.
pub fn allocator() std.mem.Allocator {
    return arena.allocator();
}

fn basic(id: i32, key: []const u8) *StatBase {
    return &StatBasic.init(id, StatCollector.translateToLocal(key)).base;
}

fn typed(id: i32, key: []const u8, stat_type: @TypeOf(StatBase.field_27085_k)) *StatBase {
    return &StatBasic.initTyped(id, StatCollector.translateToLocal(key), stat_type).base;
}

fn register(stat: *StatBase) *StatBase {
    return oop.virtual(StatBase, "registerStat", stat, .{});
}

fn independent(stat: *StatBase) *StatBase {
    return register(oop.virtual(StatBase, "func_27082_h", stat, .{}));
}

/// java: StatList.<clinit>()V
fn clinit() void {
    if (initialised) return;
    initialised = true;
    startGameStat = independent(basic(1000, "stat.startGame"));
    createWorldStat = independent(basic(1001, "stat.createWorld"));
    loadWorldStat = independent(basic(1002, "stat.loadWorld"));
    joinMultiplayerStat = independent(basic(1003, "stat.joinMultiplayer"));
    leaveGameStat = independent(basic(1004, "stat.leaveGame"));
    minutesPlayedStat = independent(typed(1100, "stat.playOneMinute", StatBase.field_27086_j));
    distanceWalkedStat = independent(typed(2000, "stat.walkOneCm", StatBase.field_27085_k));
    distanceSwumStat = independent(typed(2001, "stat.swimOneCm", StatBase.field_27085_k));
    distanceFallenStat = independent(typed(2002, "stat.fallOneCm", StatBase.field_27085_k));
    distanceClimbedStat = independent(typed(2003, "stat.climbOneCm", StatBase.field_27085_k));
    distanceFlownStat = independent(typed(2004, "stat.flyOneCm", StatBase.field_27085_k));
    distanceDoveStat = independent(typed(2005, "stat.diveOneCm", StatBase.field_27085_k));
    distanceByMinecartStat = independent(typed(2006, "stat.minecartOneCm", StatBase.field_27085_k));
    distanceByBoatStat = independent(typed(2007, "stat.boatOneCm", StatBase.field_27085_k));
    distanceByPigStat = independent(typed(2008, "stat.pigOneCm", StatBase.field_27085_k));
    jumpStat = independent(basic(2010, "stat.jump"));
    dropStat = independent(basic(2011, "stat.drop"));
    damageDealtStat = register(basic(2020, "stat.damageDealt"));
    damageTakenStat = register(basic(2021, "stat.damageTaken"));
    deathsStat = register(basic(2022, "stat.deaths"));
    mobKillsStat = register(basic(2023, "stat.mobKills"));
    playerKillsStat = register(basic(2024, "stat.playerKills"));
    fishCaughtStat = register(basic(2025, "stat.fishCaught"));
    mineBlockStatArray = func_25153_a("stat.mineBlock", 16777216);
    if (side == .client) AchievementList.func_27374_a();
    field_25166_D = false;
    field_25164_E = false;
}

/// java: StatList.<init>()V
pub fn init() void {}

/// java: StatList.func_27360_a()V
pub fn func_27360_a() void {
    clinit();
}

/// java: StatList.func_25154_a()V
pub fn func_25154_a() void {
    clinit();
    func_25155_a(&field_25172_A, "stat.useItem", 16908288, 0, Block.blocksList.len);
    func_25149_b(&field_25170_B, "stat.breakItem", 16973824, 0, Block.blocksList.len);
    field_25166_D = true;
    func_25157_c();
}

/// java: StatList.func_25151_b()V
pub fn func_25151_b() void {
    clinit();
    func_25155_a(&field_25172_A, "stat.useItem", 16908288, Block.blocksList.len, 32000);
    func_25149_b(&field_25170_B, "stat.breakItem", 16973824, Block.blocksList.len, 32000);
    field_25164_E = true;
    func_25157_c();
}

/// java: StatList.func_25157_c()V
pub fn func_25157_c() void {
    clinit();
    if (!(field_25166_D and field_25164_E)) return;
    const gpa = allocator();
    var outputs: java.HashSet(i32, java.IntegerContext) = .empty;
    defer outputs.deinit(gpa);
    for (CraftingManager.getInstance().getRecipeList().items) |recipe| {
        _ = outputs.add(gpa, recipe.getRecipeOutput().item_id) catch @panic("OOM");
    }
    var smelted = FurnaceRecipes.smelting().getSmeltingList().iterator();
    while (smelted.next()) |node| {
        _ = outputs.add(gpa, node.value.item_id) catch @panic("OOM");
    }

    field_25158_z = @splat(null);
    var it = outputs.iterator();
    while (it.next()) |node| {
        const id: usize = @intCast(node.key);
        if (Item.itemsList[id]) |item| {
            var buf: [Item.name_buf_len]u8 = undefined;
            const name = formatted("stat.craftItem", item.getStatName(&buf));
            field_25158_z[id] = register(&StatCrafting.init(16842752 +% node.key, name, node.key).base);
        }
    }
    replaceAllSimilarBlocks(&field_25158_z);
    // The server loads this class before any other, so its blocks, items and recipes are made halfway through
    // clinit, before the achievements. The client loads AchievementList first.
    if (side == .server) AchievementList.func_27374_a();
}

fn formatted(key: []const u8, arg: []const u8) []const u8 {
    return StatCollector.translateToLocalFormatted(allocator(), key, &.{.{ .string = arg }}) catch |e| std.debug.panic("{s}: {t}", .{ key, e });
}

/// java: StatList.func_25153_a(Ljava/lang/String;I)[LStatBase;
fn func_25153_a(key: []const u8, base_id: i32) [256]?*StatBase {
    var stats: [256]?*StatBase = @splat(null);
    for (0..256) |i| {
        const block = Block.blocksList[i] orelse continue;
        if (!block.getEnableStats()) continue;
        var buf: [Block.name_buf_len]u8 = undefined;
        const name = formatted(key, block.translateBlockName(&buf));
        const id: i32 = @intCast(i);
        const stat = register(&StatCrafting.init(base_id +% id, name, id).base);
        stats[i] = stat;
        field_25185_d.append(allocator(), stat) catch @panic("OOM");
    }
    replaceAllSimilarBlocks(&stats);
    return stats;
}

/// java: StatList.func_25155_a([LStatBase;Ljava/lang/String;III)[LStatBase;
fn func_25155_a(stats: []?*StatBase, key: []const u8, base_id: i32, from: usize, to: usize) void {
    for (from..to) |i| {
        const item = Item.itemsList[i] orelse continue;
        var buf: [Item.name_buf_len]u8 = undefined;
        const name = formatted(key, item.getStatName(&buf));
        const id: i32 = @intCast(i);
        const stat = register(&StatCrafting.init(base_id +% id, name, id).base);
        stats[i] = stat;
        if (i >= Block.blocksList.len) field_25186_c.append(allocator(), stat) catch @panic("OOM");
    }
    replaceAllSimilarBlocks(stats);
}

/// java: StatList.func_25149_b([LStatBase;Ljava/lang/String;III)[LStatBase;
fn func_25149_b(stats: []?*StatBase, key: []const u8, base_id: i32, from: usize, to: usize) void {
    for (from..to) |i| {
        const item = Item.itemsList[i] orelse continue;
        if (!item.isDamagable()) continue;
        var buf: [Item.name_buf_len]u8 = undefined;
        const name = formatted(key, item.getStatName(&buf));
        const id: i32 = @intCast(i);
        stats[i] = register(&StatCrafting.init(base_id +% id, name, id).base);
    }
    replaceAllSimilarBlocks(stats);
}

/// java: StatList.replaceAllSimilarBlocks([LStatBase;)V
fn replaceAllSimilarBlocks(stats: []?*StatBase) void {
    const id = Blocks.id;
    replaceSimilarBlocks(stats, id.waterStill, id.waterMoving);
    replaceSimilarBlocks(stats, id.lavaStill, id.lavaStill);
    replaceSimilarBlocks(stats, id.pumpkinLantern, id.pumpkin);
    replaceSimilarBlocks(stats, id.stoneOvenActive, id.stoneOvenIdle);
    replaceSimilarBlocks(stats, id.oreRedstoneGlowing, id.oreRedstone);
    replaceSimilarBlocks(stats, id.redstoneRepeaterActive, id.redstoneRepeaterIdle);
    replaceSimilarBlocks(stats, id.torchRedstoneActive, id.torchRedstoneIdle);
    replaceSimilarBlocks(stats, id.mushroomRed, id.mushroomBrown);
    replaceSimilarBlocks(stats, id.stairDouble, id.stairSingle);
    replaceSimilarBlocks(stats, id.grass, id.dirt);
    replaceSimilarBlocks(stats, id.tilledField, id.dirt);
}

/// java: StatList.replaceSimilarBlocks([LStatBase;II)V
fn replaceSimilarBlocks(stats: []?*StatBase, a: i32, b: i32) void {
    const from: usize = @intCast(a);
    const to: usize = @intCast(b);
    if (stats[from] != null and stats[to] == null) {
        stats[to] = stats[from];
    } else {
        remove(&field_25188_a, stats[from]);
        remove(&field_25185_d, stats[from]);
        remove(&field_25187_b, stats[from]);
        stats[from] = stats[to];
    }
}

// List.remove(Object): the first occurrence. The lists never hold null.
fn remove(list: *std.ArrayList(*StatBase), stat: ?*StatBase) void {
    const target = stat orelse return;
    if (std.mem.indexOfScalar(*StatBase, list.items, target)) |i| _ = list.orderedRemove(i);
}

/// java: StatList.func_27361_a(I)LStatBase;
pub fn func_27361_a(id: i32) ?*StatBase {
    clinit();
    return field_25169_C.get(id);
}

/// Drops every stat and forgets the class initialisation, so that tests can build them again.
pub fn reset() void {
    initialised = false;
    field_25169_C = .empty;
    field_25188_a = .empty;
    field_25187_b = .empty;
    field_25186_c = .empty;
    field_25185_d = .empty;
    mineBlockStatArray = @splat(null);
    field_25158_z = @splat(null);
    field_25172_A = @splat(null);
    field_25170_B = @splat(null);
    inline for (.{ &startGameStat, &createWorldStat, &loadWorldStat, &joinMultiplayerStat, &leaveGameStat, &minutesPlayedStat, &distanceWalkedStat, &distanceSwumStat, &distanceFallenStat, &distanceClimbedStat, &distanceFlownStat, &distanceDoveStat, &distanceByMinecartStat, &distanceByBoatStat, &distanceByPigStat, &jumpStat, &dropStat, &damageDealtStat, &damageTakenStat, &deathsStat, &mobKillsStat, &playerKillsStat, &fishCaughtStat }) |s| s.* = null;
    field_25166_D = false;
    field_25164_E = false;
    AchievementList.reset();
    _ = arena.reset(.free_all);
}
