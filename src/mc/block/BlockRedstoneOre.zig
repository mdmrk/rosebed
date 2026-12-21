const java = @import("java");
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Items = @import("../item/Items.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockRedstoneOre = @This();

pub const Base = Block;

base: Block,
glowing: bool = false,

/// java: BlockRedstoneOre.<init>(IIZ)V
pub fn init(self: *BlockRedstoneOre, kind: Block.Kind, id: i32, texture: i32, glowing: bool) void {
    self.base.initWithTexture(kind, id, texture, Material.rock);
    if (glowing) {
        _ = self.base.setTickOnLoad(true);
    }
    self.glowing = glowing;
}

/// java: BlockRedstoneOre.tickRate()I
pub fn tickRate(_: *BlockRedstoneOre) i32 {
    return 30;
}

/// java: BlockRedstoneOre.onBlockClicked(LWorld;IIILEntityPlayer;)V
pub fn onBlockClicked(self: *BlockRedstoneOre, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) void {
    self.onBlockClickedImpl(world, x, y, z);
    oop.super(BlockRedstoneOre, "onBlockClicked", self, .{ world, x, y, z, player });
}

/// java: BlockRedstoneOre.onEntityWalking(LWorld;IIILEntity;)V
pub fn onEntityWalking(self: *BlockRedstoneOre, world: *World, x: i32, y: i32, z: i32, entity: *Entity) void {
    self.onBlockClickedImpl(world, x, y, z);
    oop.super(BlockRedstoneOre, "onEntityWalking", self, .{ world, x, y, z, entity });
}

/// java: BlockRedstoneOre.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(self: *BlockRedstoneOre, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) bool {
    self.onBlockClickedImpl(world, x, y, z);
    return oop.super(BlockRedstoneOre, "blockActivated", self, .{ world, x, y, z, player });
}

/// java: BlockRedstoneOre.func_320_h(LWorld;III)V (client)
/// java: BlockRedstoneOre.func_321_g(LWorld;III)V (server)
fn onBlockClickedImpl(self: *BlockRedstoneOre, world: *World, x: i32, y: i32, z: i32) void {
    self.spawnReddust(world, x, y, z);
    if (self.base.block_id == Blocks.id.oreRedstone) {
        _ = world.setBlockWithNotify(x, y, z, Blocks.id.oreRedstoneGlowing);
    }
}

/// java: BlockRedstoneOre.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockRedstoneOre, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    if (self.base.block_id == Blocks.id.oreRedstoneGlowing) {
        _ = world.setBlockWithNotify(x, y, z, Blocks.id.oreRedstone);
    }
}

/// java: BlockRedstoneOre.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockRedstoneOre, _: i32, _: *java.Random) i32 {
    return Items.id.redstone;
}

/// java: BlockRedstoneOre.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockRedstoneOre, rand: *java.Random) i32 {
    return 4 + rand.nextIntBound(2);
}

/// java: BlockRedstoneOre.randomDisplayTick(LWorld;IIILjava/util/Random;)V
pub fn randomDisplayTick(self: *BlockRedstoneOre, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    if (self.glowing) {
        self.spawnReddust(world, x, y, z);
    }
}

/// java: BlockRedstoneOre.func_319_i(LWorld;III)V
fn spawnReddust(self: *BlockRedstoneOre, world: *World, x: i32, y: i32, z: i32) void {
    _ = self;
    const rand = &world.rand;
    const offset: f64 = 1.0 / 16.0;

    var i: i32 = 0;
    while (i < 6) : (i += 1) {
        var px: f64 = @as(f32, @floatFromInt(x)) + rand.nextFloat();
        var py: f64 = @as(f32, @floatFromInt(y)) + rand.nextFloat();
        var pz: f64 = @as(f32, @floatFromInt(z)) + rand.nextFloat();

        if (i == 0 and !world.isBlockOpaqueCube(x, y + 1, z)) {
            py = @as(f64, @floatFromInt(y + 1)) + offset;
        }
        if (i == 1 and !world.isBlockOpaqueCube(x, y - 1, z)) {
            py = @as(f64, @floatFromInt(y + 0)) - offset;
        }
        if (i == 2 and !world.isBlockOpaqueCube(x, y, z + 1)) {
            pz = @as(f64, @floatFromInt(z + 1)) + offset;
        }
        if (i == 3 and !world.isBlockOpaqueCube(x, y, z - 1)) {
            pz = @as(f64, @floatFromInt(z + 0)) - offset;
        }
        if (i == 4 and !world.isBlockOpaqueCube(x + 1, y, z)) {
            px = @as(f64, @floatFromInt(x + 1)) + offset;
        }
        if (i == 5 and !world.isBlockOpaqueCube(x - 1, y, z)) {
            px = @as(f64, @floatFromInt(x + 0)) - offset;
        }

        if (px < @as(f64, @floatFromInt(x)) or
            px > @as(f64, @floatFromInt(x + 1)) or
            py < 0.0 or
            py > @as(f64, @floatFromInt(y + 1)) or
            pz < @as(f64, @floatFromInt(z)) or
            pz > @as(f64, @floatFromInt(z + 1)))
        {
            world.spawnParticle("reddust", px, py, pz, 0.0, 0.0, 0.0);
        }
    }
}
