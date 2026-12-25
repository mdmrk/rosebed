const std = @import("std");

const oop = @import("java").oop;

const Block = @import("Block.zig");
const Material = @import("Material.zig");

// The block instances of Block.<clinit>, in its order. A class counts once `Block.Kind` has its
// tag, so the table fills up as the classes are ported; <clinit> is done when all of them are.
// Every block class has `init(self, kind, <the Java arguments>)`; a BlockSign takes no TileEntity class.

pub const id = struct {
    pub const stone: i32 = 1;
    pub const grass: i32 = 2;
    pub const dirt: i32 = 3;
    pub const cobblestone: i32 = 4;
    pub const planks: i32 = 5;
    pub const sapling: i32 = 6;
    pub const bedrock: i32 = 7;
    pub const waterMoving: i32 = 8;
    pub const waterStill: i32 = 9;
    pub const lavaMoving: i32 = 10;
    pub const lavaStill: i32 = 11;
    pub const sand: i32 = 12;
    pub const gravel: i32 = 13;
    pub const oreGold: i32 = 14;
    pub const oreIron: i32 = 15;
    pub const oreCoal: i32 = 16;
    pub const wood: i32 = 17;
    pub const leaves: i32 = 18;
    pub const sponge: i32 = 19;
    pub const glass: i32 = 20;
    pub const oreLapis: i32 = 21;
    pub const blockLapis: i32 = 22;
    pub const dispenser: i32 = 23;
    pub const sandStone: i32 = 24;
    pub const musicBlock: i32 = 25;
    pub const blockBed: i32 = 26;
    pub const railPowered: i32 = 27;
    pub const railDetector: i32 = 28;
    pub const pistonStickyBase: i32 = 29;
    pub const web: i32 = 30;
    pub const tallGrass: i32 = 31;
    pub const deadBush: i32 = 32;
    pub const pistonBase: i32 = 33;
    pub const pistonExtension: i32 = 34;
    pub const cloth: i32 = 35;
    pub const pistonMoving: i32 = 36;
    pub const plantYellow: i32 = 37;
    pub const plantRed: i32 = 38;
    pub const mushroomBrown: i32 = 39;
    pub const mushroomRed: i32 = 40;
    pub const blockGold: i32 = 41;
    pub const blockSteel: i32 = 42;
    pub const stairDouble: i32 = 43;
    pub const stairSingle: i32 = 44;
    pub const brick: i32 = 45;
    pub const tnt: i32 = 46;
    pub const bookShelf: i32 = 47;
    pub const cobblestoneMossy: i32 = 48;
    pub const obsidian: i32 = 49;
    pub const torchWood: i32 = 50;
    pub const fire: i32 = 51;
    pub const mobSpawner: i32 = 52;
    pub const stairCompactPlanks: i32 = 53;
    pub const chest: i32 = 54;
    pub const redstoneWire: i32 = 55;
    pub const oreDiamond: i32 = 56;
    pub const blockDiamond: i32 = 57;
    pub const workbench: i32 = 58;
    pub const crops: i32 = 59;
    pub const tilledField: i32 = 60;
    pub const stoneOvenIdle: i32 = 61;
    pub const stoneOvenActive: i32 = 62;
    pub const signPost: i32 = 63;
    pub const doorWood: i32 = 64;
    pub const ladder: i32 = 65;
    pub const rail: i32 = 66;
    pub const stairCompactCobblestone: i32 = 67;
    pub const signWall: i32 = 68;
    pub const lever: i32 = 69;
    pub const pressurePlateStone: i32 = 70;
    pub const doorSteel: i32 = 71;
    pub const pressurePlatePlanks: i32 = 72;
    pub const oreRedstone: i32 = 73;
    pub const oreRedstoneGlowing: i32 = 74;
    pub const torchRedstoneIdle: i32 = 75;
    pub const torchRedstoneActive: i32 = 76;
    pub const button: i32 = 77;
    pub const snow: i32 = 78;
    pub const ice: i32 = 79;
    pub const blockSnow: i32 = 80;
    pub const cactus: i32 = 81;
    pub const blockClay: i32 = 82;
    pub const reed: i32 = 83;
    pub const jukebox: i32 = 84;
    pub const fence: i32 = 85;
    pub const pumpkin: i32 = 86;
    pub const netherrack: i32 = 87;
    pub const slowSand: i32 = 88;
    pub const glowStone: i32 = 89;
    pub const portal: i32 = 90;
    pub const pumpkinLantern: i32 = 91;
    pub const cake: i32 = 92;
    pub const redstoneRepeaterIdle: i32 = 93;
    pub const redstoneRepeaterActive: i32 = 94;
    pub const lockedChest: i32 = 95;
    pub const trapdoor: i32 = 96;
};

pub fn has(comptime class: []const u8) bool {
    return @hasField(Block.Kind, class);
}

fn plain(block_id: i32, texture: i32, material: *Material) *Block {
    const block = &plain_storage[@intCast(block_id)];
    block.initWithTexture(.plain, block_id, texture, material);
    return block;
}

var plain_storage: [256]Block = undefined;

// The field initializers of the class and its ancestors; Block.init sets its own.
fn defaults(comptime T: type, block: *T) void {
    if (T == Block) return;
    defaults(T.Base, &block.base);
    const info = @typeInfo(T).@"struct";
    inline for (info.field_names, info.field_types, info.field_attrs) |name, Field, attrs| {
        if (comptime attrs.defaultValue(Field)) |value| @field(block, name) = value;
    }
}

fn new(comptime class: []const u8, args: anytype) *Block {
    const kind = @field(Block.Kind, class);
    const T = kind.Type();
    const block_id = if (args.len == 0) id.cloth else args[0];
    const storage = struct {
        const _ = class;
        var blocks: [256]T = undefined;
    };
    const block = &storage.blocks[@intCast(block_id)];
    defaults(T, block);
    @call(.auto, T.init, .{ block, kind } ++ args);
    return oop.cast(Block, block);
}

/// java: Block.<clinit>()V (its items: Items.zig)
pub fn clinit() void {
    if (comptime has("BlockStone")) _ = new("BlockStone", .{ id.stone, 1 }).setHardness(1.5).setResistance(10.0).setStepSound(Block.soundStoneFootstep).setBlockName("stone");
    if (comptime has("BlockGrass")) _ = new("BlockGrass", .{id.grass}).setHardness(0.6).setStepSound(Block.soundGrassFootstep).setBlockName("grass");
    if (comptime has("BlockDirt")) _ = new("BlockDirt", .{ id.dirt, 2 }).setHardness(0.5).setStepSound(Block.soundGravelFootstep).setBlockName("dirt");
    _ = plain(id.cobblestone, 16, Material.rock).setHardness(2.0).setResistance(10.0).setStepSound(Block.soundStoneFootstep).setBlockName("stonebrick");
    _ = plain(id.planks, 4, Material.wood).setHardness(2.0).setResistance(5.0).setStepSound(Block.soundWoodFootstep).setBlockName("wood").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockSapling")) _ = new("BlockSapling", .{ id.sapling, 15 }).setHardness(0.0).setStepSound(Block.soundGrassFootstep).setBlockName("sapling").disableNeighborNotifyOnMetadataChange();
    _ = plain(id.bedrock, 17, Material.rock).setBlockUnbreakable().setResistance(6000000.0).setStepSound(Block.soundStoneFootstep).setBlockName("bedrock").disableStats();
    if (comptime has("BlockFlowing")) _ = new("BlockFlowing", .{ id.waterMoving, Material.water }).setHardness(100.0).setLightOpacity(3).setBlockName("water").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockStationary")) _ = new("BlockStationary", .{ id.waterStill, Material.water }).setHardness(100.0).setLightOpacity(3).setBlockName("water").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockFlowing")) _ = new("BlockFlowing", .{ id.lavaMoving, Material.lava }).setHardness(0.0).setLightValue(1.0).setLightOpacity(255).setBlockName("lava").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockStationary")) _ = new("BlockStationary", .{ id.lavaStill, Material.lava }).setHardness(100.0).setLightValue(1.0).setLightOpacity(255).setBlockName("lava").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockSand")) _ = new("BlockSand", .{ id.sand, 18 }).setHardness(0.5).setStepSound(Block.soundSandFootstep).setBlockName("sand");
    if (comptime has("BlockGravel")) _ = new("BlockGravel", .{ id.gravel, 19 }).setHardness(0.6).setStepSound(Block.soundGravelFootstep).setBlockName("gravel");
    if (comptime has("BlockOre")) _ = new("BlockOre", .{ id.oreGold, 32 }).setHardness(3.0).setResistance(5.0).setStepSound(Block.soundStoneFootstep).setBlockName("oreGold");
    if (comptime has("BlockOre")) _ = new("BlockOre", .{ id.oreIron, 33 }).setHardness(3.0).setResistance(5.0).setStepSound(Block.soundStoneFootstep).setBlockName("oreIron");
    if (comptime has("BlockOre")) _ = new("BlockOre", .{ id.oreCoal, 34 }).setHardness(3.0).setResistance(5.0).setStepSound(Block.soundStoneFootstep).setBlockName("oreCoal");
    if (comptime has("BlockLog")) _ = new("BlockLog", .{id.wood}).setHardness(2.0).setStepSound(Block.soundWoodFootstep).setBlockName("log").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockLeaves")) _ = new("BlockLeaves", .{ id.leaves, 52 }).setHardness(0.2).setLightOpacity(1).setStepSound(Block.soundGrassFootstep).setBlockName("leaves").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockSponge")) _ = new("BlockSponge", .{id.sponge}).setHardness(0.6).setStepSound(Block.soundGrassFootstep).setBlockName("sponge");
    if (comptime has("BlockGlass")) _ = new("BlockGlass", .{ id.glass, 49, Material.glass, false }).setHardness(0.3).setStepSound(Block.soundGlassFootstep).setBlockName("glass");
    if (comptime has("BlockOre")) _ = new("BlockOre", .{ id.oreLapis, 160 }).setHardness(3.0).setResistance(5.0).setStepSound(Block.soundStoneFootstep).setBlockName("oreLapis");
    _ = plain(id.blockLapis, 144, Material.rock).setHardness(3.0).setResistance(5.0).setStepSound(Block.soundStoneFootstep).setBlockName("blockLapis");
    if (comptime has("BlockDispenser")) _ = new("BlockDispenser", .{id.dispenser}).setHardness(3.5).setStepSound(Block.soundStoneFootstep).setBlockName("dispenser").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockSandStone")) _ = new("BlockSandStone", .{id.sandStone}).setStepSound(Block.soundStoneFootstep).setHardness(0.8).setBlockName("sandStone");
    if (comptime has("BlockNote")) _ = new("BlockNote", .{id.musicBlock}).setHardness(0.8).setBlockName("musicBlock").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockBed")) _ = new("BlockBed", .{id.blockBed}).setHardness(0.2).setBlockName("bed").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockRail")) _ = new("BlockRail", .{ id.railPowered, 179, true }).setHardness(0.7).setStepSound(Block.soundMetalFootstep).setBlockName("goldenRail").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockDetectorRail")) _ = new("BlockDetectorRail", .{ id.railDetector, 195 }).setHardness(0.7).setStepSound(Block.soundMetalFootstep).setBlockName("detectorRail").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockPistonBase")) _ = new("BlockPistonBase", .{ id.pistonStickyBase, 106, true }).setBlockName("pistonStickyBase").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockWeb")) _ = new("BlockWeb", .{ id.web, 11 }).setLightOpacity(1).setHardness(4.0).setBlockName("web");
    if (comptime has("BlockTallGrass")) _ = new("BlockTallGrass", .{ id.tallGrass, 39 }).setHardness(0.0).setStepSound(Block.soundGrassFootstep).setBlockName("tallgrass");
    if (comptime has("BlockDeadBush")) _ = new("BlockDeadBush", .{ id.deadBush, 55 }).setHardness(0.0).setStepSound(Block.soundGrassFootstep).setBlockName("deadbush");
    if (comptime has("BlockPistonBase")) _ = new("BlockPistonBase", .{ id.pistonBase, 107, false }).setBlockName("pistonBase").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockPistonExtension")) _ = new("BlockPistonExtension", .{ id.pistonExtension, 107 }).disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockCloth")) _ = new("BlockCloth", .{}).setHardness(0.8).setStepSound(Block.soundClothFootstep).setBlockName("cloth").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockPistonMoving")) _ = new("BlockPistonMoving", .{id.pistonMoving});
    if (comptime has("BlockFlower")) _ = new("BlockFlower", .{ id.plantYellow, 13 }).setHardness(0.0).setStepSound(Block.soundGrassFootstep).setBlockName("flower");
    if (comptime has("BlockFlower")) _ = new("BlockFlower", .{ id.plantRed, 12 }).setHardness(0.0).setStepSound(Block.soundGrassFootstep).setBlockName("rose");
    if (comptime has("BlockMushroom")) _ = new("BlockMushroom", .{ id.mushroomBrown, 29 }).setHardness(0.0).setStepSound(Block.soundGrassFootstep).setLightValue(2.0 / 16.0).setBlockName("mushroom");
    if (comptime has("BlockMushroom")) _ = new("BlockMushroom", .{ id.mushroomRed, 28 }).setHardness(0.0).setStepSound(Block.soundGrassFootstep).setBlockName("mushroom");
    if (comptime has("BlockOreStorage")) _ = new("BlockOreStorage", .{ id.blockGold, 23 }).setHardness(3.0).setResistance(10.0).setStepSound(Block.soundMetalFootstep).setBlockName("blockGold");
    if (comptime has("BlockOreStorage")) _ = new("BlockOreStorage", .{ id.blockSteel, 22 }).setHardness(5.0).setResistance(10.0).setStepSound(Block.soundMetalFootstep).setBlockName("blockIron");
    if (comptime has("BlockStep")) _ = new("BlockStep", .{ id.stairDouble, true }).setHardness(2.0).setResistance(10.0).setStepSound(Block.soundStoneFootstep).setBlockName("stoneSlab");
    if (comptime has("BlockStep")) _ = new("BlockStep", .{ id.stairSingle, false }).setHardness(2.0).setResistance(10.0).setStepSound(Block.soundStoneFootstep).setBlockName("stoneSlab");
    _ = plain(id.brick, 7, Material.rock).setHardness(2.0).setResistance(10.0).setStepSound(Block.soundStoneFootstep).setBlockName("brick");
    if (comptime has("BlockTNT")) _ = new("BlockTNT", .{ id.tnt, 8 }).setHardness(0.0).setStepSound(Block.soundGrassFootstep).setBlockName("tnt");
    if (comptime has("BlockBookshelf")) _ = new("BlockBookshelf", .{ id.bookShelf, 35 }).setHardness(1.5).setStepSound(Block.soundWoodFootstep).setBlockName("bookshelf");
    _ = plain(id.cobblestoneMossy, 36, Material.rock).setHardness(2.0).setResistance(10.0).setStepSound(Block.soundStoneFootstep).setBlockName("stoneMoss");
    if (comptime has("BlockObsidian")) _ = new("BlockObsidian", .{ id.obsidian, 37 }).setHardness(10.0).setResistance(2000.0).setStepSound(Block.soundStoneFootstep).setBlockName("obsidian");
    if (comptime has("BlockTorch")) _ = new("BlockTorch", .{ id.torchWood, 80 }).setHardness(0.0).setLightValue(15.0 / 16.0).setStepSound(Block.soundWoodFootstep).setBlockName("torch").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockFire")) _ = new("BlockFire", .{ id.fire, 31 }).setHardness(0.0).setLightValue(1.0).setStepSound(Block.soundWoodFootstep).setBlockName("fire").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockMobSpawner")) _ = new("BlockMobSpawner", .{ id.mobSpawner, 65 }).setHardness(5.0).setStepSound(Block.soundMetalFootstep).setBlockName("mobSpawner").disableStats();
    if (comptime has("BlockStairs")) _ = new("BlockStairs", .{ id.stairCompactPlanks, Block.blocksList[id.planks].? }).setBlockName("stairsWood").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockChest")) _ = new("BlockChest", .{id.chest}).setHardness(2.5).setStepSound(Block.soundWoodFootstep).setBlockName("chest").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockRedstoneWire")) _ = new("BlockRedstoneWire", .{ id.redstoneWire, 164 }).setHardness(0.0).setStepSound(Block.soundPowderFootstep).setBlockName("redstoneDust").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockOre")) _ = new("BlockOre", .{ id.oreDiamond, 50 }).setHardness(3.0).setResistance(5.0).setStepSound(Block.soundStoneFootstep).setBlockName("oreDiamond");
    if (comptime has("BlockOreStorage")) _ = new("BlockOreStorage", .{ id.blockDiamond, 24 }).setHardness(5.0).setResistance(10.0).setStepSound(Block.soundMetalFootstep).setBlockName("blockDiamond");
    if (comptime has("BlockWorkbench")) _ = new("BlockWorkbench", .{id.workbench}).setHardness(2.5).setStepSound(Block.soundWoodFootstep).setBlockName("workbench");
    if (comptime has("BlockCrops")) _ = new("BlockCrops", .{ id.crops, 88 }).setHardness(0.0).setStepSound(Block.soundGrassFootstep).setBlockName("crops").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockFarmland")) _ = new("BlockFarmland", .{id.tilledField}).setHardness(0.6).setStepSound(Block.soundGravelFootstep).setBlockName("farmland");
    if (comptime has("BlockFurnace")) _ = new("BlockFurnace", .{ id.stoneOvenIdle, false }).setHardness(3.5).setStepSound(Block.soundStoneFootstep).setBlockName("furnace").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockFurnace")) _ = new("BlockFurnace", .{ id.stoneOvenActive, true }).setHardness(3.5).setStepSound(Block.soundStoneFootstep).setLightValue(14.0 / 16.0).setBlockName("furnace").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockSign")) _ = new("BlockSign", .{ id.signPost, true }).setHardness(1.0).setStepSound(Block.soundWoodFootstep).setBlockName("sign").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockDoor")) _ = new("BlockDoor", .{ id.doorWood, Material.wood }).setHardness(3.0).setStepSound(Block.soundWoodFootstep).setBlockName("doorWood").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockLadder")) _ = new("BlockLadder", .{ id.ladder, 83 }).setHardness(0.4).setStepSound(Block.soundWoodFootstep).setBlockName("ladder").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockRail")) _ = new("BlockRail", .{ id.rail, 128, false }).setHardness(0.7).setStepSound(Block.soundMetalFootstep).setBlockName("rail").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockStairs")) _ = new("BlockStairs", .{ id.stairCompactCobblestone, Block.blocksList[id.cobblestone].? }).setBlockName("stairsStone").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockSign")) _ = new("BlockSign", .{ id.signWall, false }).setHardness(1.0).setStepSound(Block.soundWoodFootstep).setBlockName("sign").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockLever")) _ = new("BlockLever", .{ id.lever, 96 }).setHardness(0.5).setStepSound(Block.soundWoodFootstep).setBlockName("lever").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockPressurePlate")) _ = new("BlockPressurePlate", .{ id.pressurePlateStone, Block.blocksList[id.stone].?.block_index_in_texture, .mobs, Material.rock }).setHardness(0.5).setStepSound(Block.soundStoneFootstep).setBlockName("pressurePlate").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockDoor")) _ = new("BlockDoor", .{ id.doorSteel, Material.iron }).setHardness(5.0).setStepSound(Block.soundMetalFootstep).setBlockName("doorIron").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockPressurePlate")) _ = new("BlockPressurePlate", .{ id.pressurePlatePlanks, Block.blocksList[id.planks].?.block_index_in_texture, .everything, Material.wood }).setHardness(0.5).setStepSound(Block.soundWoodFootstep).setBlockName("pressurePlate").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockRedstoneOre")) _ = new("BlockRedstoneOre", .{ id.oreRedstone, 51, false }).setHardness(3.0).setResistance(5.0).setStepSound(Block.soundStoneFootstep).setBlockName("oreRedstone").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockRedstoneOre")) _ = new("BlockRedstoneOre", .{ id.oreRedstoneGlowing, 51, true }).setLightValue(10.0 / 16.0).setHardness(3.0).setResistance(5.0).setStepSound(Block.soundStoneFootstep).setBlockName("oreRedstone").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockRedstoneTorch")) _ = new("BlockRedstoneTorch", .{ id.torchRedstoneIdle, 115, false }).setHardness(0.0).setStepSound(Block.soundWoodFootstep).setBlockName("notGate").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockRedstoneTorch")) _ = new("BlockRedstoneTorch", .{ id.torchRedstoneActive, 99, true }).setHardness(0.0).setLightValue(0.5).setStepSound(Block.soundWoodFootstep).setBlockName("notGate").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockButton")) _ = new("BlockButton", .{ id.button, Block.blocksList[id.stone].?.block_index_in_texture }).setHardness(0.5).setStepSound(Block.soundStoneFootstep).setBlockName("button").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockSnow")) _ = new("BlockSnow", .{ id.snow, 66 }).setHardness(0.1).setStepSound(Block.soundClothFootstep).setBlockName("snow");
    if (comptime has("BlockIce")) _ = new("BlockIce", .{ id.ice, 67 }).setHardness(0.5).setLightOpacity(3).setStepSound(Block.soundGlassFootstep).setBlockName("ice");
    if (comptime has("BlockSnowBlock")) _ = new("BlockSnowBlock", .{ id.blockSnow, 66 }).setHardness(0.2).setStepSound(Block.soundClothFootstep).setBlockName("snow");
    if (comptime has("BlockCactus")) _ = new("BlockCactus", .{ id.cactus, 70 }).setHardness(0.4).setStepSound(Block.soundClothFootstep).setBlockName("cactus");
    if (comptime has("BlockClay")) _ = new("BlockClay", .{ id.blockClay, 72 }).setHardness(0.6).setStepSound(Block.soundGravelFootstep).setBlockName("clay");
    if (comptime has("BlockReed")) _ = new("BlockReed", .{ id.reed, 73 }).setHardness(0.0).setStepSound(Block.soundGrassFootstep).setBlockName("reeds").disableStats();
    if (comptime has("BlockJukeBox")) _ = new("BlockJukeBox", .{ id.jukebox, 74 }).setHardness(2.0).setResistance(10.0).setStepSound(Block.soundStoneFootstep).setBlockName("jukebox").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockFence")) _ = new("BlockFence", .{ id.fence, 4 }).setHardness(2.0).setResistance(5.0).setStepSound(Block.soundWoodFootstep).setBlockName("fence").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockPumpkin")) _ = new("BlockPumpkin", .{ id.pumpkin, 102, false }).setHardness(1.0).setStepSound(Block.soundWoodFootstep).setBlockName("pumpkin").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockNetherrack")) _ = new("BlockNetherrack", .{ id.netherrack, 103 }).setHardness(0.4).setStepSound(Block.soundStoneFootstep).setBlockName("hellrock");
    if (comptime has("BlockSoulSand")) _ = new("BlockSoulSand", .{ id.slowSand, 104 }).setHardness(0.5).setStepSound(Block.soundSandFootstep).setBlockName("hellsand");
    if (comptime has("BlockGlowStone")) _ = new("BlockGlowStone", .{ id.glowStone, 105, Material.rock }).setHardness(0.3).setStepSound(Block.soundGlassFootstep).setLightValue(1.0).setBlockName("lightgem");
    if (comptime has("BlockPortal")) _ = new("BlockPortal", .{ id.portal, 14 }).setHardness(-1.0).setStepSound(Block.soundGlassFootstep).setLightValue(12.0 / 16.0).setBlockName("portal");
    if (comptime has("BlockPumpkin")) _ = new("BlockPumpkin", .{ id.pumpkinLantern, 102, true }).setHardness(1.0).setStepSound(Block.soundWoodFootstep).setLightValue(1.0).setBlockName("litpumpkin").disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockCake")) _ = new("BlockCake", .{ id.cake, 121 }).setHardness(0.5).setStepSound(Block.soundClothFootstep).setBlockName("cake").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockRedstoneRepeater")) _ = new("BlockRedstoneRepeater", .{ id.redstoneRepeaterIdle, false }).setHardness(0.0).setStepSound(Block.soundWoodFootstep).setBlockName("diode").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockRedstoneRepeater")) _ = new("BlockRedstoneRepeater", .{ id.redstoneRepeaterActive, true }).setHardness(0.0).setLightValue(10.0 / 16.0).setStepSound(Block.soundWoodFootstep).setBlockName("diode").disableStats().disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockLockedChest")) _ = new("BlockLockedChest", .{id.lockedChest}).setHardness(0.0).setLightValue(1.0).setStepSound(Block.soundWoodFootstep).setBlockName("lockedchest").setTickOnLoad(true).disableNeighborNotifyOnMetadataChange();
    if (comptime has("BlockTrapDoor")) _ = new("BlockTrapDoor", .{ id.trapdoor, Material.wood }).setHardness(3.0).setStepSound(Block.soundWoodFootstep).setBlockName("trapdoor").disableStats().disableNeighborNotifyOnMetadataChange();

    for (Block.blocksList, 0..) |maybe, n| {
        const block = maybe orelse continue;
        // These have an item of their own (ItemCloth, ItemLog…), so Java skips them.
        switch (n) {
            id.cloth, id.wood, id.stairSingle, id.sapling, id.leaves, id.pistonBase, id.pistonStickyBase => {},
            else => oop.virtual(Block, "initializeBlock", block, .{}),
        }
    }
    Block.canBlockGrass[0] = true;
}

test "every table entry has a distinct id" {
    var seen: [256]bool = @splat(false);
    inline for (comptime std.meta.declarations(id)) |name| {
        const n: usize = @intCast(@field(id, name));
        try std.testing.expect(!seen[n]);
        seen[n] = true;
    }
}
