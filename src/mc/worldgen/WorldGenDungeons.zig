const java = @import("java");
const oop = java.oop;

const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const TileEntityChest = @import("../block/TileEntityChest.zig");
const TileEntityMobSpawner = @import("../block/TileEntityMobSpawner.zig");
const Items = @import("../item/Items.zig");
const ItemStack = @import("../item/ItemStack.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenDungeons = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,

/// java: WorldGenDungeons.<init>()V
pub fn init(self: *WorldGenDungeons) void {
    self.base.init();
    self.base.kind = .dungeons;
}

/// java: WorldGenDungeons.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenDungeons, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    const room_height = 3;
    const size_x = rand.nextIntBound(2) + 2;
    const size_z = rand.nextIntBound(2) + 2;
    const x0 = x -% size_x -% 1;
    const x1 = x +% size_x +% 1;
    const y0 = y -% 1;
    const y1 = y +% room_height +% 1;
    const z0 = z -% size_z -% 1;
    const z1 = z +% size_z +% 1;

    var openings: i32 = 0;
    var bx = x0;
    while (bx <= x1) : (bx +%= 1) {
        var by = y0;
        while (by <= y1) : (by +%= 1) {
            var bz = z0;
            while (bz <= z1) : (bz +%= 1) {
                const solid = isSolid(world, bx, by, bz);
                if ((by == y0 or by == y1) and !solid) return false;
                if ((bx == x0 or bx == x1 or bz == z0 or bz == z1) and by == y and world.isAirBlock(bx, by, bz) and world.isAirBlock(bx, by +% 1, bz)) openings += 1;
            }
        }
    }
    if (openings < 1 or openings > 5) return false;

    bx = x0;
    while (bx <= x1) : (bx +%= 1) {
        var by = y +% room_height;
        while (by >= y0) : (by -%= 1) {
            var bz = z0;
            while (bz <= z1) : (bz +%= 1) {
                if (bx != x0 and by != y0 and bz != z0 and bx != x1 and by != y1 and bz != z1) {
                    _ = world.setBlockWithNotify(bx, by, bz, 0);
                } else if (by >= 0 and !isSolid(world, bx, by -% 1, bz)) {
                    _ = world.setBlockWithNotify(bx, by, bz, 0);
                } else if (isSolid(world, bx, by, bz)) {
                    const mossy = by == y0 and rand.nextIntBound(4) != 0;
                    _ = world.setBlockWithNotify(bx, by, bz, if (mossy) Blocks.id.cobblestoneMossy else Blocks.id.cobblestone);
                }
            }
        }
    }

    for (0..2) |_| {
        for (0..3) |_| {
            const chest_x = x +% rand.nextIntBound(size_x * 2 + 1) -% size_x;
            const chest_z = z +% rand.nextIntBound(size_z * 2 + 1) -% size_z;
            if (!world.isAirBlock(chest_x, y, chest_z)) continue;
            var walls: i32 = 0;
            if (isSolid(world, chest_x -% 1, y, chest_z)) walls += 1;
            if (isSolid(world, chest_x +% 1, y, chest_z)) walls += 1;
            if (isSolid(world, chest_x, y, chest_z -% 1)) walls += 1;
            if (isSolid(world, chest_x, y, chest_z +% 1)) walls += 1;
            if (walls != 1) continue;

            _ = world.setBlockWithNotify(chest_x, y, chest_z, Blocks.id.chest);
            const chest = oop.cast(TileEntityChest, world.getBlockTileEntity(chest_x, y, chest_z).?);
            for (0..8) |_| {
                const loot = self.pickCheckLootItem(rand) orelse continue;
                const stack = chest.gpa.create(ItemStack) catch @panic("OOM");
                stack.* = loot;
                chest.setInventorySlotContents(rand.nextIntBound(chest.getSizeInventory()), stack);
            }
            break;
        }
    }

    _ = world.setBlockWithNotify(x, y, z, Blocks.id.mobSpawner);
    const spawner = oop.cast(TileEntityMobSpawner, world.getBlockTileEntity(x, y, z).?);
    spawner.setMobID(self.pickMobSpawner(rand));
    return true;
}

fn isSolid(world: *World, x: i32, y: i32, z: i32) bool {
    return oop.virtual(Material, "isSolid", world.getBlockMaterial(x, y, z), .{});
}

/// java: WorldGenDungeons.pickCheckLootItem(Ljava/util/Random;)LItemStack;
fn pickCheckLootItem(_: *WorldGenDungeons, rand: *java.Random) ?ItemStack {
    const id = Items.id;
    return switch (rand.nextIntBound(11)) {
        0 => .init(id.saddle, 1, 0),
        1 => .init(id.ingotIron, rand.nextIntBound(4) + 1, 0),
        2 => .init(id.bread, 1, 0),
        3 => .init(id.wheat, rand.nextIntBound(4) + 1, 0),
        4 => .init(id.gunpowder, rand.nextIntBound(4) + 1, 0),
        5 => .init(id.silk, rand.nextIntBound(4) + 1, 0),
        6 => .init(id.bucketEmpty, 1, 0),
        7 => if (rand.nextIntBound(100) == 0) .init(id.appleGold, 1, 0) else null,
        8 => if (rand.nextIntBound(2) == 0) .init(id.redstone, rand.nextIntBound(4) + 1, 0) else null,
        9 => if (rand.nextIntBound(10) == 0) .init(id.record13 + rand.nextIntBound(2), 1, 0) else null,
        10 => .init(id.dyePowder, 1, 3),
        else => null,
    };
}

/// java: WorldGenDungeons.pickMobSpawner(Ljava/util/Random;)Ljava/lang/String;
fn pickMobSpawner(_: *WorldGenDungeons, rand: *java.Random) []const u8 {
    return switch (rand.nextIntBound(4)) {
        0 => "Skeleton",
        1, 2 => "Zombie",
        3 => "Spider",
        else => "",
    };
}
