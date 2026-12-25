const oop = @import("java").oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const StatList = @import("../stats/StatList.zig");
const Item = @import("Item.zig");

// `Item.<name>.shiftedIndex` of the items Item.<clinit> creates.
pub const id = struct {
    pub const shovelSteel: i32 = 256 + 0;
    pub const pickaxeSteel: i32 = 256 + 1;
    pub const axeSteel: i32 = 256 + 2;
    pub const flintAndSteel: i32 = 256 + 3;
    pub const appleRed: i32 = 256 + 4;
    pub const bow: i32 = 256 + 5;
    pub const arrow: i32 = 256 + 6;
    pub const coal: i32 = 256 + 7;
    pub const diamond: i32 = 256 + 8;
    pub const ingotIron: i32 = 256 + 9;
    pub const ingotGold: i32 = 256 + 10;
    pub const swordSteel: i32 = 256 + 11;
    pub const swordWood: i32 = 256 + 12;
    pub const shovelWood: i32 = 256 + 13;
    pub const pickaxeWood: i32 = 256 + 14;
    pub const axeWood: i32 = 256 + 15;
    pub const swordStone: i32 = 256 + 16;
    pub const shovelStone: i32 = 256 + 17;
    pub const pickaxeStone: i32 = 256 + 18;
    pub const axeStone: i32 = 256 + 19;
    pub const swordDiamond: i32 = 256 + 20;
    pub const shovelDiamond: i32 = 256 + 21;
    pub const pickaxeDiamond: i32 = 256 + 22;
    pub const axeDiamond: i32 = 256 + 23;
    pub const stick: i32 = 256 + 24;
    pub const bowlEmpty: i32 = 256 + 25;
    pub const bowlSoup: i32 = 256 + 26;
    pub const swordGold: i32 = 256 + 27;
    pub const shovelGold: i32 = 256 + 28;
    pub const pickaxeGold: i32 = 256 + 29;
    pub const axeGold: i32 = 256 + 30;
    pub const silk: i32 = 256 + 31;
    pub const feather: i32 = 256 + 32;
    pub const gunpowder: i32 = 256 + 33;
    pub const hoeWood: i32 = 256 + 34;
    pub const hoeStone: i32 = 256 + 35;
    pub const hoeSteel: i32 = 256 + 36;
    pub const hoeDiamond: i32 = 256 + 37;
    pub const hoeGold: i32 = 256 + 38;
    pub const seeds: i32 = 256 + 39;
    pub const wheat: i32 = 256 + 40;
    pub const bread: i32 = 256 + 41;
    pub const helmetLeather: i32 = 256 + 42;
    pub const plateLeather: i32 = 256 + 43;
    pub const legsLeather: i32 = 256 + 44;
    pub const bootsLeather: i32 = 256 + 45;
    pub const helmetChain: i32 = 256 + 46;
    pub const plateChain: i32 = 256 + 47;
    pub const legsChain: i32 = 256 + 48;
    pub const bootsChain: i32 = 256 + 49;
    pub const helmetSteel: i32 = 256 + 50;
    pub const plateSteel: i32 = 256 + 51;
    pub const legsSteel: i32 = 256 + 52;
    pub const bootsSteel: i32 = 256 + 53;
    pub const helmetDiamond: i32 = 256 + 54;
    pub const plateDiamond: i32 = 256 + 55;
    pub const legsDiamond: i32 = 256 + 56;
    pub const bootsDiamond: i32 = 256 + 57;
    pub const helmetGold: i32 = 256 + 58;
    pub const plateGold: i32 = 256 + 59;
    pub const legsGold: i32 = 256 + 60;
    pub const bootsGold: i32 = 256 + 61;
    pub const flint: i32 = 256 + 62;
    pub const porkRaw: i32 = 256 + 63;
    pub const porkCooked: i32 = 256 + 64;
    pub const painting: i32 = 256 + 65;
    pub const appleGold: i32 = 256 + 66;
    pub const sign: i32 = 256 + 67;
    pub const doorWood: i32 = 256 + 68;
    pub const bucketEmpty: i32 = 256 + 69;
    pub const bucketWater: i32 = 256 + 70;
    pub const bucketLava: i32 = 256 + 71;
    pub const minecartEmpty: i32 = 256 + 72;
    pub const saddle: i32 = 256 + 73;
    pub const doorSteel: i32 = 256 + 74;
    pub const redstone: i32 = 256 + 75;
    pub const snowball: i32 = 256 + 76;
    pub const boat: i32 = 256 + 77;
    pub const leather: i32 = 256 + 78;
    pub const bucketMilk: i32 = 256 + 79;
    pub const brick: i32 = 256 + 80;
    pub const clay: i32 = 256 + 81;
    pub const reed: i32 = 256 + 82;
    pub const paper: i32 = 256 + 83;
    pub const book: i32 = 256 + 84;
    pub const slimeBall: i32 = 256 + 85;
    pub const minecartCrate: i32 = 256 + 86;
    pub const minecartPowered: i32 = 256 + 87;
    pub const egg: i32 = 256 + 88;
    pub const compass: i32 = 256 + 89;
    pub const fishingRod: i32 = 256 + 90;
    pub const pocketSundial: i32 = 256 + 91;
    pub const lightStoneDust: i32 = 256 + 92;
    pub const fishRaw: i32 = 256 + 93;
    pub const fishCooked: i32 = 256 + 94;
    pub const dyePowder: i32 = 256 + 95;
    pub const bone: i32 = 256 + 96;
    pub const sugar: i32 = 256 + 97;
    pub const cake: i32 = 256 + 98;
    pub const bed: i32 = 256 + 99;
    pub const redstoneRepeater: i32 = 256 + 100;
    pub const cookie: i32 = 256 + 101;
    pub const mapItem: i32 = 256 + 102;
    pub const shears: i32 = 256 + 103;
    pub const record13: i32 = 256 + 2000;
    pub const recordCat: i32 = 256 + 2001;
};

fn new(comptime kind: Item.Kind, args: anytype) *Item {
    const T = kind.Type();
    // Block items sit below 0 and records at 2000: slots are per kind, in creation order.
    const storage = struct {
        const _ = kind;
        var items: [if (kind == .block) 256 else 64]T = undefined;
        var used: usize = 0;
    };
    const slot = &storage.items[storage.used];
    storage.used += 1;
    if (kind == .plain) @call(.auto, Item.init, .{ slot, .plain } ++ args) else @call(.auto, T.init, .{slot} ++ args);
    return oop.cast(Item, slot);
}

/// java: Item.<clinit>()V
fn clinitItems() void {
    _ = new(.spade, .{ 0, .iron }).setIconCoord(2, 5).setItemName("shovelIron");
    _ = new(.pickaxe, .{ 1, .iron }).setIconCoord(2, 6).setItemName("pickaxeIron");
    _ = new(.axe, .{ 2, .iron }).setIconCoord(2, 7).setItemName("hatchetIron");
    _ = new(.flint_and_steel, .{3}).setIconCoord(5, 0).setItemName("flintAndSteel");
    _ = new(.food, .{ 4, 4, false }).setIconCoord(10, 0).setItemName("apple");
    _ = new(.bow, .{5}).setIconCoord(5, 1).setItemName("bow");
    _ = new(.plain, .{6}).setIconCoord(5, 2).setItemName("arrow");
    _ = new(.coal, .{7}).setIconCoord(7, 0).setItemName("coal");
    _ = new(.plain, .{8}).setIconCoord(7, 3).setItemName("emerald");
    _ = new(.plain, .{9}).setIconCoord(7, 1).setItemName("ingotIron");
    _ = new(.plain, .{10}).setIconCoord(7, 2).setItemName("ingotGold");
    _ = new(.sword, .{ 11, .iron }).setIconCoord(2, 4).setItemName("swordIron");
    _ = new(.sword, .{ 12, .wood }).setIconCoord(0, 4).setItemName("swordWood");
    _ = new(.spade, .{ 13, .wood }).setIconCoord(0, 5).setItemName("shovelWood");
    _ = new(.pickaxe, .{ 14, .wood }).setIconCoord(0, 6).setItemName("pickaxeWood");
    _ = new(.axe, .{ 15, .wood }).setIconCoord(0, 7).setItemName("hatchetWood");
    _ = new(.sword, .{ 16, .stone }).setIconCoord(1, 4).setItemName("swordStone");
    _ = new(.spade, .{ 17, .stone }).setIconCoord(1, 5).setItemName("shovelStone");
    _ = new(.pickaxe, .{ 18, .stone }).setIconCoord(1, 6).setItemName("pickaxeStone");
    _ = new(.axe, .{ 19, .stone }).setIconCoord(1, 7).setItemName("hatchetStone");
    _ = new(.sword, .{ 20, .emerald }).setIconCoord(3, 4).setItemName("swordDiamond");
    _ = new(.spade, .{ 21, .emerald }).setIconCoord(3, 5).setItemName("shovelDiamond");
    _ = new(.pickaxe, .{ 22, .emerald }).setIconCoord(3, 6).setItemName("pickaxeDiamond");
    _ = new(.axe, .{ 23, .emerald }).setIconCoord(3, 7).setItemName("hatchetDiamond");
    _ = new(.plain, .{24}).setIconCoord(5, 3).setFull3D().setItemName("stick");
    _ = new(.plain, .{25}).setIconCoord(7, 4).setItemName("bowl");
    _ = new(.soup, .{ 26, 10 }).setIconCoord(8, 4).setItemName("mushroomStew");
    _ = new(.sword, .{ 27, .gold }).setIconCoord(4, 4).setItemName("swordGold");
    _ = new(.spade, .{ 28, .gold }).setIconCoord(4, 5).setItemName("shovelGold");
    _ = new(.pickaxe, .{ 29, .gold }).setIconCoord(4, 6).setItemName("pickaxeGold");
    _ = new(.axe, .{ 30, .gold }).setIconCoord(4, 7).setItemName("hatchetGold");
    _ = new(.plain, .{31}).setIconCoord(8, 0).setItemName("string");
    _ = new(.plain, .{32}).setIconCoord(8, 1).setItemName("feather");
    _ = new(.plain, .{33}).setIconCoord(8, 2).setItemName("sulphur");
    _ = new(.hoe, .{ 34, .wood }).setIconCoord(0, 8).setItemName("hoeWood");
    _ = new(.hoe, .{ 35, .stone }).setIconCoord(1, 8).setItemName("hoeStone");
    _ = new(.hoe, .{ 36, .iron }).setIconCoord(2, 8).setItemName("hoeIron");
    _ = new(.hoe, .{ 37, .emerald }).setIconCoord(3, 8).setItemName("hoeDiamond");
    _ = new(.hoe, .{ 38, .gold }).setIconCoord(4, 8).setItemName("hoeGold");
    _ = new(.seeds, .{ 39, Blocks.id.crops }).setIconCoord(9, 0).setItemName("seeds");
    _ = new(.plain, .{40}).setIconCoord(9, 1).setItemName("wheat");
    _ = new(.food, .{ 41, 5, false }).setIconCoord(9, 2).setItemName("bread");
    _ = new(.armor, .{ 42, 0, 0, 0 }).setIconCoord(0, 0).setItemName("helmetCloth");
    _ = new(.armor, .{ 43, 0, 0, 1 }).setIconCoord(0, 1).setItemName("chestplateCloth");
    _ = new(.armor, .{ 44, 0, 0, 2 }).setIconCoord(0, 2).setItemName("leggingsCloth");
    _ = new(.armor, .{ 45, 0, 0, 3 }).setIconCoord(0, 3).setItemName("bootsCloth");
    _ = new(.armor, .{ 46, 1, 1, 0 }).setIconCoord(1, 0).setItemName("helmetChain");
    _ = new(.armor, .{ 47, 1, 1, 1 }).setIconCoord(1, 1).setItemName("chestplateChain");
    _ = new(.armor, .{ 48, 1, 1, 2 }).setIconCoord(1, 2).setItemName("leggingsChain");
    _ = new(.armor, .{ 49, 1, 1, 3 }).setIconCoord(1, 3).setItemName("bootsChain");
    _ = new(.armor, .{ 50, 2, 2, 0 }).setIconCoord(2, 0).setItemName("helmetIron");
    _ = new(.armor, .{ 51, 2, 2, 1 }).setIconCoord(2, 1).setItemName("chestplateIron");
    _ = new(.armor, .{ 52, 2, 2, 2 }).setIconCoord(2, 2).setItemName("leggingsIron");
    _ = new(.armor, .{ 53, 2, 2, 3 }).setIconCoord(2, 3).setItemName("bootsIron");
    _ = new(.armor, .{ 54, 3, 3, 0 }).setIconCoord(3, 0).setItemName("helmetDiamond");
    _ = new(.armor, .{ 55, 3, 3, 1 }).setIconCoord(3, 1).setItemName("chestplateDiamond");
    _ = new(.armor, .{ 56, 3, 3, 2 }).setIconCoord(3, 2).setItemName("leggingsDiamond");
    _ = new(.armor, .{ 57, 3, 3, 3 }).setIconCoord(3, 3).setItemName("bootsDiamond");
    _ = new(.armor, .{ 58, 1, 4, 0 }).setIconCoord(4, 0).setItemName("helmetGold");
    _ = new(.armor, .{ 59, 1, 4, 1 }).setIconCoord(4, 1).setItemName("chestplateGold");
    _ = new(.armor, .{ 60, 1, 4, 2 }).setIconCoord(4, 2).setItemName("leggingsGold");
    _ = new(.armor, .{ 61, 1, 4, 3 }).setIconCoord(4, 3).setItemName("bootsGold");
    _ = new(.plain, .{62}).setIconCoord(6, 0).setItemName("flint");
    _ = new(.food, .{ 63, 3, true }).setIconCoord(7, 5).setItemName("porkchopRaw");
    _ = new(.food, .{ 64, 8, true }).setIconCoord(8, 5).setItemName("porkchopCooked");
    _ = new(.painting, .{65}).setIconCoord(10, 1).setItemName("painting");
    _ = new(.food, .{ 66, 42, false }).setIconCoord(11, 0).setItemName("appleGold");
    _ = new(.sign, .{67}).setIconCoord(10, 2).setItemName("sign");
    _ = new(.door, .{ 68, Material.wood }).setIconCoord(11, 2).setItemName("doorWood");
    _ = new(.bucket, .{ 69, 0 }).setIconCoord(10, 4).setItemName("bucket");
    _ = new(.bucket, .{ 70, Blocks.id.waterMoving }).setIconCoord(11, 4).setItemName("bucketWater").setContainerItem(Item.itemsList[id.bucketEmpty]);
    _ = new(.bucket, .{ 71, Blocks.id.lavaMoving }).setIconCoord(12, 4).setItemName("bucketLava").setContainerItem(Item.itemsList[id.bucketEmpty]);
    _ = new(.minecart, .{ 72, 0 }).setIconCoord(7, 8).setItemName("minecart");
    _ = new(.saddle, .{73}).setIconCoord(8, 6).setItemName("saddle");
    _ = new(.door, .{ 74, Material.iron }).setIconCoord(12, 2).setItemName("doorIron");
    _ = new(.redstone, .{75}).setIconCoord(8, 3).setItemName("redstone");
    _ = new(.snowball, .{76}).setIconCoord(14, 0).setItemName("snowball");
    _ = new(.boat, .{77}).setIconCoord(8, 8).setItemName("boat");
    _ = new(.plain, .{78}).setIconCoord(7, 6).setItemName("leather");
    _ = new(.bucket, .{ 79, -1 }).setIconCoord(13, 4).setItemName("milk").setContainerItem(Item.itemsList[id.bucketEmpty]);
    _ = new(.plain, .{80}).setIconCoord(6, 1).setItemName("brick");
    _ = new(.plain, .{81}).setIconCoord(9, 3).setItemName("clay");
    _ = new(.reed, .{ 82, Block.blocksList[Blocks.id.reed].? }).setIconCoord(11, 1).setItemName("reeds");
    _ = new(.plain, .{83}).setIconCoord(10, 3).setItemName("paper");
    _ = new(.plain, .{84}).setIconCoord(11, 3).setItemName("book");
    _ = new(.plain, .{85}).setIconCoord(14, 1).setItemName("slimeball");
    _ = new(.minecart, .{ 86, 1 }).setIconCoord(7, 9).setItemName("minecartChest");
    _ = new(.minecart, .{ 87, 2 }).setIconCoord(7, 10).setItemName("minecartFurnace");
    _ = new(.egg, .{88}).setIconCoord(12, 0).setItemName("egg");
    _ = new(.plain, .{89}).setIconCoord(6, 3).setItemName("compass");
    _ = new(.fishing_rod, .{90}).setIconCoord(5, 4).setItemName("fishingRod");
    _ = new(.plain, .{91}).setIconCoord(6, 4).setItemName("clock");
    _ = new(.plain, .{92}).setIconCoord(9, 4).setItemName("yellowDust");
    _ = new(.food, .{ 93, 2, false }).setIconCoord(9, 5).setItemName("fishRaw");
    _ = new(.food, .{ 94, 5, false }).setIconCoord(10, 5).setItemName("fishCooked");
    _ = new(.dye, .{95}).setIconCoord(14, 4).setItemName("dyePowder");
    _ = new(.plain, .{96}).setIconCoord(12, 1).setItemName("bone").setFull3D();
    _ = new(.plain, .{97}).setIconCoord(13, 0).setItemName("sugar").setFull3D();
    _ = new(.reed, .{ 98, Block.blocksList[Blocks.id.cake].? }).setMaxStackSize(1).setIconCoord(13, 1).setItemName("cake");
    _ = new(.bed, .{99}).setMaxStackSize(1).setIconCoord(13, 2).setItemName("bed");
    _ = new(.reed, .{ 100, Block.blocksList[Blocks.id.redstoneRepeaterIdle].? }).setIconCoord(6, 5).setItemName("diode");
    _ = new(.cookie, .{ 101, 1, false, 8 }).setIconCoord(12, 5).setItemName("cookie");
    _ = new(.map, .{102}).setIconCoord(12, 3).setItemName("map");
    _ = new(.shears, .{103}).setIconCoord(13, 5).setItemName("shears");
    _ = new(.record, .{ 2000, "13" }).setIconCoord(0, 15).setItemName("record");
    _ = new(.record, .{ 2001, "cat" }).setIconCoord(1, 15).setItemName("record");

    StatList.func_25151_b();
}

// The end of Block.<clinit>. Its initializeBlock calls are in Blocks.clinit.
fn clinitBlockItems() void {
    _ = new(.cloth, .{Blocks.id.cloth - 256}).setItemName("cloth");
    _ = new(.log, .{Blocks.id.wood - 256}).setItemName("log");
    _ = new(.slab, .{Blocks.id.stairSingle - 256}).setItemName("stoneSlab");
    _ = new(.sapling, .{Blocks.id.sapling - 256}).setItemName("sapling");
    _ = new(.leaves, .{Blocks.id.leaves - 256}).setItemName("leaves");
    _ = new(.piston, .{Blocks.id.pistonBase - 256});
    _ = new(.piston, .{Blocks.id.pistonStickyBase - 256});

    for (Block.blocksList, 0..) |block, n| {
        if (block != null and Item.itemsList[n] == null) _ = new(.block, .{@as(i32, @intCast(n)) - 256});
    }

    StatList.func_25154_a();
}

/// Builds the whole registry, blocks included. Call it once, before anything else of the game.
pub fn clinit() void {
    Material.clinit();
    Blocks.clinit();
    Item.itemRand = .initUnseededOrZero();
    clinitItems();
    clinitBlockItems();
}
