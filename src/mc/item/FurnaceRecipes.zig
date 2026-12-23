const std = @import("std");

const java = @import("java");

const Blocks = @import("../block/Blocks.zig");
const ItemStack = @import("ItemStack.zig");
const Items = @import("Items.zig");

const FurnaceRecipes = @This();

const Map = java.HashMap(i32, *ItemStack, java.IntegerContext);

var smelting_base: ?FurnaceRecipes = null;

smelting_list: Map = .empty,
gpa: std.mem.Allocator,

// Java initialises the class on first use; the singleton lives for the whole process.
/// java: FurnaceRecipes.<clinit>()V
fn clinit() void {
    smelting_base = init(std.heap.smp_allocator) catch @panic("OOM");
}

/// java: FurnaceRecipes.smelting()LFurnaceRecipes;
pub fn smelting() *FurnaceRecipes {
    if (smelting_base == null) clinit();
    return &smelting_base.?;
}

/// java: FurnaceRecipes.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!FurnaceRecipes {
    var self: FurnaceRecipes = .{ .gpa = gpa };
    errdefer self.deinit();
    try self.addSmelting(Blocks.id.oreIron, .init(Items.id.ingotIron, 1, 0));
    try self.addSmelting(Blocks.id.oreGold, .init(Items.id.ingotGold, 1, 0));
    try self.addSmelting(Blocks.id.oreDiamond, .init(Items.id.diamond, 1, 0));
    try self.addSmelting(Blocks.id.sand, .init(Blocks.id.glass, 1, 0));
    try self.addSmelting(Items.id.porkRaw, .init(Items.id.porkCooked, 1, 0));
    try self.addSmelting(Items.id.fishRaw, .init(Items.id.fishCooked, 1, 0));
    try self.addSmelting(Blocks.id.cobblestone, .init(Blocks.id.stone, 1, 0));
    try self.addSmelting(Items.id.clay, .init(Items.id.brick, 1, 0));
    try self.addSmelting(Blocks.id.cactus, .init(Items.id.dyePowder, 1, 2));
    try self.addSmelting(Blocks.id.wood, .init(Items.id.coal, 1, 1));
    return self;
}

pub fn deinit(self: *FurnaceRecipes) void {
    var it = self.smelting_list.iterator();
    while (it.next()) |node| self.gpa.destroy(node.value);
    self.smelting_list.deinit(self.gpa);
}

/// java: FurnaceRecipes.addSmelting(ILItemStack;)V
pub fn addSmelting(self: *FurnaceRecipes, input: i32, output: ItemStack) std.mem.Allocator.Error!void {
    const stack = try self.gpa.create(ItemStack);
    errdefer self.gpa.destroy(stack);
    stack.* = output;
    if (try self.smelting_list.put(self.gpa, input, stack)) |old| self.gpa.destroy(old);
}

/// java: FurnaceRecipes.getSmeltingResult(I)LItemStack;
pub fn getSmeltingResult(self: *FurnaceRecipes, input: i32) ?*ItemStack {
    return self.smelting_list.get(input);
}

/// java: FurnaceRecipes.getSmeltingList()Ljava/util/Map;
pub fn getSmeltingList(self: *FurnaceRecipes) *Map {
    return &self.smelting_list;
}
