const java = @import("java");
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityItem = @import("../entity/EntityItem.zig");
const ItemStack = @import("../item/ItemStack.zig");
const Items = @import("../item/Items.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const BlockFlower = @import("BlockFlower.zig");
const Blocks = @import("Blocks.zig");

const BlockCrops = @This();

pub const Base = BlockFlower;

base: BlockFlower,

/// java: BlockCrops.<init>(II)V
pub fn init(self: *BlockCrops, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.init(kind, id, texture);
    self.base.base.block_index_in_texture = texture;
    _ = self.base.base.setTickOnLoad(true);
    const inset: f32 = 0.5;
    self.base.base.setBlockBounds(0.5 - inset, 0.0, 0.5 - inset, 0.5 + inset, 0.25, 0.5 + inset);
}

/// java: BlockCrops.canThisPlantGrowOnThisBlockID(I)Z
pub fn canThisPlantGrowOnThisBlockID(_: *BlockCrops, id: i32) bool {
    return id == Blocks.id.tilledField;
}

/// java: BlockCrops.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockCrops, world: *World, x: i32, y: i32, z: i32, random: *java.Random) void {
    oop.super(BlockCrops, "updateTick", self, .{ world, x, y, z, random });
    if (world.getBlockLightValue(x, y +% 1, z) >= 9) {
        var meta = world.getBlockMetadata(x, y, z);
        if (meta < 7) {
            const rate = self.getGrowthRate(world, x, y, z);
            if (random.nextIntBound(java.int.f2i(100.0 / rate)) == 0) {
                meta +%= 1;
                world.setBlockMetadataWithNotify(x, y, z, meta);
            }
        }
    }
}

/// java: BlockCrops.fertilize(LWorld;III)V
pub fn fertilize(_: *BlockCrops, world: *World, x: i32, y: i32, z: i32) void {
    world.setBlockMetadataWithNotify(x, y, z, 7);
}

/// java: BlockCrops.getGrowthRate(LWorld;III)F
fn getGrowthRate(self: *BlockCrops, world: *World, x: i32, y: i32, z: i32) f32 {
    var rate: f32 = 1.0;
    const north = world.getBlockId(x, y, z -% 1);
    const south = world.getBlockId(x, y, z +% 1);
    const west = world.getBlockId(x -% 1, y, z);
    const east = world.getBlockId(x +% 1, y, z);
    const north_west = world.getBlockId(x -% 1, y, z -% 1);
    const north_east = world.getBlockId(x +% 1, y, z -% 1);
    const south_east = world.getBlockId(x +% 1, y, z +% 1);
    const south_west = world.getBlockId(x -% 1, y, z +% 1);
    const own = self.base.base.block_id;
    const along_x = west == own or east == own;
    const along_z = north == own or south == own;
    const diagonal = north_west == own or north_east == own or south_east == own or south_west == own;

    var i = x -% 1;
    while (i <= x +% 1) : (i +%= 1) {
        var k = z -% 1;
        while (k <= z +% 1) : (k +%= 1) {
            const below = world.getBlockId(i, y -% 1, k);
            var bonus: f32 = 0.0;
            if (below == Blocks.id.tilledField) {
                bonus = 1.0;
                if (world.getBlockMetadata(i, y -% 1, k) > 0) {
                    bonus = 3.0;
                }
            }

            if (i != x or k != z) {
                bonus /= 4.0;
            }

            rate += bonus;
        }
    }

    if (diagonal or (along_x and along_z)) {
        rate /= 2.0;
    }

    return rate;
}

/// java: BlockCrops.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockCrops, _: i32, meta: i32) i32 {
    var stage = meta;
    if (stage < 0) {
        stage = 7;
    }

    return self.base.base.block_index_in_texture +% stage;
}

/// java: BlockCrops.getRenderType()I
pub fn getRenderType(_: *BlockCrops) i32 {
    return 6;
}

/// java: BlockCrops.dropBlockAsItemWithChance(LWorld;IIIIF)V
pub fn dropBlockAsItemWithChance(self: *BlockCrops, world: *World, x: i32, y: i32, z: i32, meta: i32, chance: f32) void {
    oop.super(BlockCrops, "dropBlockAsItemWithChance", self, .{ world, x, y, z, meta, chance });
    if (!world.isMultiplayerWorld()) {
        for (0..3) |_| {
            if (world.rand.nextIntBound(15) <= meta) {
                const spread: f32 = 0.7;
                const dx = world.rand.nextFloat() * spread + (@as(f32, 1.0) - spread) * 0.5;
                const dy = world.rand.nextFloat() * spread + (@as(f32, 1.0) - spread) * 0.5;
                const dz = world.rand.nextFloat() * spread + (@as(f32, 1.0) - spread) * 0.5;
                const item = EntityItem.create(world, @as(f32, @floatFromInt(x)) + dx, @as(f32, @floatFromInt(y)) + dy, @as(f32, @floatFromInt(z)) + dz, ItemStack.init(Items.id.seeds, 1, 0));
                item.delay_before_can_pickup = 10;
                _ = world.entityJoinedWorld(oop.cast(Entity, item));
            }
        }
    }
}

/// java: BlockCrops.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockCrops, meta: i32, _: *java.Random) i32 {
    return if (meta == 7) Items.id.wheat else -1;
}

/// java: BlockCrops.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockCrops, _: *java.Random) i32 {
    return 1;
}
