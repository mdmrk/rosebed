const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const StatCollector = @import("../misc/StatCollector.zig");
const World = @import("../world/World.zig");
const ItemStack = @import("ItemStack.zig");

const Item = @This();

pub const Kind = enum {
    plain,
    armor,
    bed,
    block,
    boat,
    bow,
    bucket,
    coal,
    door,
    dye,
    egg,
    fishing_rod,
    flint_and_steel,
    food,
    hoe,
    map_base,
    minecart,
    painting,
    record,
    redstone,
    reed,
    saddle,
    seeds,
    shears,
    sign,
    axe,
    cloth,
    cookie,
    leaves,
    log,
    pickaxe,
    snowball,
    spade,
    sword,
    piston,
    sapling,
    slab,
    soup,
    map,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => Item,
            .armor => @import("ItemArmor.zig"),
            .bed => @import("ItemBed.zig"),
            .block => @import("ItemBlock.zig"),
            .boat => @import("ItemBoat.zig"),
            .bow => @import("ItemBow.zig"),
            .bucket => @import("ItemBucket.zig"),
            .coal => @import("ItemCoal.zig"),
            .door => @import("ItemDoor.zig"),
            .dye => @import("ItemDye.zig"),
            .egg => @import("ItemEgg.zig"),
            .fishing_rod => @import("ItemFishingRod.zig"),
            .flint_and_steel => @import("ItemFlintAndSteel.zig"),
            .food => @import("ItemFood.zig"),
            .hoe => @import("ItemHoe.zig"),
            .map_base => @import("ItemMapBase.zig"),
            .minecart => @import("ItemMinecart.zig"),
            .painting => @import("ItemPainting.zig"),
            .record => @import("ItemRecord.zig"),
            .redstone => @import("ItemRedstone.zig"),
            .reed => @import("ItemReed.zig"),
            .saddle => @import("ItemSaddle.zig"),
            .seeds => @import("ItemSeeds.zig"),
            .shears => @import("ItemShears.zig"),
            .sign => @import("ItemSign.zig"),
            .axe => @import("ItemAxe.zig"),
            .cloth => @import("ItemCloth.zig"),
            .cookie => @import("ItemCookie.zig"),
            .leaves => @import("ItemLeaves.zig"),
            .log => @import("ItemLog.zig"),
            .pickaxe => @import("ItemPickaxe.zig"),
            .snowball => @import("ItemSnowball.zig"),
            .spade => @import("ItemSpade.zig"),
            .sword => @import("ItemSword.zig"),
            .piston => @import("ItemPiston.zig"),
            .sapling => @import("ItemSapling.zig"),
            .slab => @import("ItemSlab.zig"),
            .soup => @import("ItemSoup.zig"),
            .map => @import("ItemMap.zig"),
        };
    }
};

pub const name_buf_len = 96;

// Java seeds this from the clock; nothing observable depends on the seed.
pub var itemRand: java.Random = .init(0);
pub var itemsList: [32000]?*Item = @splat(null);

kind: Kind,
shifted_index: i32 = 0,
max_stack_size: i32 = 64,
max_damage: i32 = 0,
icon_index: i32 = 0,
b_full_3d: bool = false,
has_subtypes: bool = false,
container_item: ?*Item = null,
item_name: ?[]const u8 = null,

// Items have identity (itemsList holds them), so the constructor initialises storage the caller pinned.
/// java: Item.<init>(I)V
pub fn init(self: *Item, kind: Kind, id: i32) void {
    self.* = .{ .kind = kind };
    self.shifted_index = 256 +% id;
    if (itemsList[@intCast(256 +% id)] != null) {
        std.debug.print("CONFLICT @ {d}\n", .{id});
    }
    itemsList[@intCast(256 +% id)] = self;
}

/// java: Item.setIconIndex(I)LItem;
pub fn setIconIndex(self: *Item, index: i32) *Item {
    self.icon_index = index;
    return self;
}

/// java: Item.setMaxStackSize(I)LItem;
pub fn setMaxStackSize(self: *Item, size: i32) *Item {
    self.max_stack_size = size;
    return self;
}

/// java: Item.setIconCoord(II)LItem;
pub fn setIconCoord(self: *Item, x: i32, y: i32) *Item {
    self.icon_index = x +% (y *% 16);
    return self;
}

/// java: Item.getIconFromDamage(I)I (client only)
pub fn getIconFromDamage(self: *Item, _: i32) i32 {
    return self.icon_index;
}

/// java: Item.getIconIndex(LItemStack;)I (client only)
pub fn getIconIndex(self: *Item, stack: ItemStack) i32 {
    return oop.virtual(Item, "getIconFromDamage", self, .{stack.getItemDamage()});
}

/// java: Item.onItemUse(LItemStack;LEntityPlayer;LWorld;IIII)Z
pub fn onItemUse(_: *Item, _: *ItemStack, _: *EntityPlayer, _: *World, _: i32, _: i32, _: i32, _: i32) bool {
    return false;
}

/// java: Item.getStrVsBlock(LItemStack;LBlock;)F
pub fn getStrVsBlock(_: *Item, _: *ItemStack, _: *Block) f32 {
    return 1.0;
}

/// java: Item.onItemRightClick(LItemStack;LWorld;LEntityPlayer;)LItemStack;
pub fn onItemRightClick(_: *Item, stack: *ItemStack, _: *World, _: *EntityPlayer) *ItemStack {
    return stack;
}

/// java: Item.getItemStackLimit()I
pub fn getItemStackLimit(self: *Item) i32 {
    return self.max_stack_size;
}

// Server name: getMetadata.
/// java: Item.getPlacedBlockMetadata(I)I
pub fn getPlacedBlockMetadata(_: *Item, _: i32) i32 {
    return 0;
}

/// java: Item.getHasSubtypes()Z
pub fn getHasSubtypes(self: *Item) bool {
    return self.has_subtypes;
}

/// java: Item.setHasSubtypes(Z)LItem;
pub fn setHasSubtypes(self: *Item, has: bool) *Item {
    self.has_subtypes = has;
    return self;
}

/// java: Item.getMaxDamage()I
pub fn getMaxDamage(self: *Item) i32 {
    return self.max_damage;
}

/// java: Item.setMaxDamage(I)LItem;
pub fn setMaxDamage(self: *Item, damage: i32) *Item {
    self.max_damage = damage;
    return self;
}

// Server name: func_25005_e.
/// java: Item.isDamagable()Z
pub fn isDamagable(self: *Item) bool {
    return self.max_damage > 0 and !self.has_subtypes;
}

/// java: Item.hitEntity(LItemStack;LEntityLiving;LEntityLiving;)Z
pub fn hitEntity(_: *Item, _: *ItemStack, _: *EntityLiving, _: *EntityLiving) bool {
    return false;
}

// Server name: func_25007_a.
/// java: Item.onBlockDestroyed(LItemStack;IIIILEntityLiving;)Z
pub fn onBlockDestroyed(_: *Item, _: *ItemStack, _: i32, _: i32, _: i32, _: i32, _: *EntityLiving) bool {
    return false;
}

/// java: Item.getDamageVsEntity(LEntity;)I
pub fn getDamageVsEntity(_: *Item, _: *Entity) i32 {
    return 1;
}

/// java: Item.canHarvestBlock(LBlock;)Z
pub fn canHarvestBlock(_: *Item, _: *Block) bool {
    return false;
}

/// java: Item.saddleEntity(LItemStack;LEntityLiving;)V
pub fn saddleEntity(_: *Item, _: *ItemStack, _: *EntityLiving) void {}

/// java: Item.setFull3D()LItem;
pub fn setFull3D(self: *Item) *Item {
    self.b_full_3d = true;
    return self;
}

/// java: Item.isFull3D()Z (client only)
pub fn isFull3D(self: *Item) bool {
    return self.b_full_3d;
}

/// java: Item.shouldRotateAroundWhenRendering()Z
pub fn shouldRotateAroundWhenRendering(_: *Item) bool {
    return false;
}

// The server's Item.func_28019_b, which the manifest pairs with the method above because both are
// the constant false; the client's is overridden by the fishing rod, this one by the maps.
pub fn func_28019_b(_: *Item) bool {
    return false;
}

// The name is always a literal, so "item." + name is joined at compile time.
/// java: Item.setItemName(Ljava/lang/String;)LItem;
pub fn setItemName(self: *Item, comptime name: []const u8) *Item {
    self.item_name = "item." ++ name;
    return self;
}

/// java: Item.getItemName()Ljava/lang/String;
pub fn getItemName(self: *Item) ?[]const u8 {
    return self.item_name;
}

/// java: Item.getItemNameIS(LItemStack;)Ljava/lang/String; (client only)
pub fn getItemNameIS(self: *Item, _: *ItemStack) ?[]const u8 {
    return self.item_name;
}

/// java: Item.setContainerItem(LItem;)LItem;
pub fn setContainerItem(self: *Item, container: ?*Item) *Item {
    if (self.max_stack_size > 1) {
        @panic("Max stack size must be 1 for items with crafting results"); // IllegalArgumentException
    } else {
        self.container_item = container;
        return self;
    }
}

/// java: Item.getContainerItem()LItem;
pub fn getContainerItem(self: *Item) ?*Item {
    return self.container_item;
}

/// java: Item.hasContainerItem()Z
pub fn hasContainerItem(self: *Item) bool {
    return self.container_item != null;
}

// The concatenation is built in the caller's buffer instead of a new String.
// Server name: func_25006_i.
/// java: Item.getStatName()Ljava/lang/String;
pub fn getStatName(self: *Item, buf: *[name_buf_len]u8) []const u8 {
    const key = std.fmt.bufPrint(buf, "{s}.name", .{oop.virtual(Item, "getItemName", self, .{}) orelse "null"}) catch unreachable;
    return StatCollector.translateToLocal(key);
}

/// java: Item.getColorFromDamage(I)I (client only)
pub fn getColorFromDamage(_: *Item, _: i32) i32 {
    return 16777215;
}

// Server name: func_28018_a.
/// java: Item.onUpdate(LItemStack;LWorld;LEntity;IZ)V
pub fn onUpdate(_: *Item, _: *ItemStack, _: *World, _: *Entity, _: i32, _: bool) void {}

// Server name: func_28020_c.
/// java: Item.onCreated(LItemStack;LWorld;LEntityPlayer;)V
pub fn onCreated(_: *Item, _: *ItemStack, _: *World, _: *EntityPlayer) void {}
