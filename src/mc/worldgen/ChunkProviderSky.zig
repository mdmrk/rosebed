const std = @import("std");

const java = @import("java");
const oop = java.oop;

const BlockSand = @import("../block/BlockSand.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const IProgressUpdate = @import("../util/IProgressUpdate.zig");
const Chunk = @import("../world/Chunk.zig");
const World = @import("../world/World.zig");
const MapGenBase = @import("MapGenBase.zig");
const MapGenCaves = @import("MapGenCaves.zig");
const NoiseGeneratorOctaves = @import("NoiseGeneratorOctaves.zig");
const WorldChunkManager = @import("WorldChunkManager.zig");
const WorldGenBigTree = @import("WorldGenBigTree.zig");
const WorldGenCactus = @import("WorldGenCactus.zig");
const WorldGenClay = @import("WorldGenClay.zig");
const WorldGenDungeons = @import("WorldGenDungeons.zig");
const WorldGenerator = @import("WorldGenerator.zig");
const WorldGenFlowers = @import("WorldGenFlowers.zig");
const WorldGenForest = @import("WorldGenForest.zig");
const WorldGenLakes = @import("WorldGenLakes.zig");
const WorldGenLiquids = @import("WorldGenLiquids.zig");
const WorldGenMinable = @import("WorldGenMinable.zig");
const WorldGenPumpkin = @import("WorldGenPumpkin.zig");
const WorldGenReed = @import("WorldGenReed.zig");
const WorldGenTaiga1 = @import("WorldGenTaiga1.zig");
const WorldGenTaiga2 = @import("WorldGenTaiga2.zig");
const WorldGenTrees = @import("WorldGenTrees.zig");

const ChunkProviderSky = @This();

const BiomeGenBase = WorldChunkManager.BiomeGenBase;

// TODO(port: storage-2) the interface; nothing here reads the argument of that type.
const IChunkProvider = *anyopaque;

// The only size of noise field the game asks for.
const field_x = 3;
const field_y = 33;
const field_z = 3;

field_28087_j: java.Random,
field_28086_k: NoiseGeneratorOctaves,
field_28085_l: NoiseGeneratorOctaves,
field_28084_m: NoiseGeneratorOctaves,
field_28083_n: NoiseGeneratorOctaves,
field_28082_o: NoiseGeneratorOctaves,
field_28096_a: NoiseGeneratorOctaves,
field_28095_b: NoiseGeneratorOctaves,
field_28094_c: NoiseGeneratorOctaves,
field_28081_p: *World,
field_28080_q: [field_x * field_y * field_z]f64,
field_28079_r: [256]f64,
field_28078_s: [256]f64,
field_28077_t: [256]f64,
field_28076_u: MapGenCaves,
// This and field_28074_w are allocated by the world's chunk manager.
field_28075_v: ?[]BiomeGenBase,
field_28093_d: [field_x * field_y * field_z]f64,
field_28092_e: [field_x * field_y * field_z]f64,
field_28091_f: [field_x * field_y * field_z]f64,
field_28090_g: [field_x * field_z]f64,
field_28089_h: [field_x * field_z]f64,
field_28074_w: ?[]f64,

/// java: ChunkProviderSky.<init>(LWorld;J)V
pub fn init(self: *ChunkProviderSky, world: *World, seed: i64) void {
    self.field_28079_r = @splat(0.0);
    self.field_28078_s = @splat(0.0);
    self.field_28077_t = @splat(0.0);
    self.field_28076_u.init();
    self.field_28075_v = null;
    self.field_28074_w = null;
    self.field_28081_p = world;
    self.field_28087_j = .init(seed);
    self.field_28086_k = .init(&self.field_28087_j, 16);
    self.field_28085_l = .init(&self.field_28087_j, 16);
    self.field_28084_m = .init(&self.field_28087_j, 8);
    self.field_28083_n = .init(&self.field_28087_j, 4);
    self.field_28082_o = .init(&self.field_28087_j, 4);
    self.field_28096_a = .init(&self.field_28087_j, 10);
    self.field_28095_b = .init(&self.field_28087_j, 16);
    self.field_28094_c = .init(&self.field_28087_j, 8);
}

/// Frees what the chunk manager allocated; `gpa` is the manager's.
pub fn deinit(self: *ChunkProviderSky, gpa: std.mem.Allocator) void {
    if (self.field_28075_v) |biomes| gpa.free(biomes);
    if (self.field_28074_w) |temperatures| gpa.free(temperatures);
}

/// java: ChunkProviderSky.func_28071_a(II[B[LBiomeGenBase;[D)V
pub fn generateTerrain(self: *ChunkProviderSky, chunk_x: i32, chunk_z: i32, blocks: []i8) void {
    const cells: i32 = 2;
    const x_size: i32 = cells + 1;
    const y_size: i32 = 33;
    const z_size: i32 = cells + 1;
    self.initializeNoiseField(&self.field_28080_q, chunk_x *% cells, 0, chunk_z *% cells, x_size, y_size, z_size);
    const field = &self.field_28080_q;

    for (0..cells) |i| {
        for (0..cells) |k| {
            for (0..32) |j| {
                const y_step: f64 = 0.25;
                var v000 = field[((i + 0) * z_size + k + 0) * y_size + j + 0];
                var v001 = field[((i + 0) * z_size + k + 1) * y_size + j + 0];
                var v100 = field[((i + 1) * z_size + k + 0) * y_size + j + 0];
                var v101 = field[((i + 1) * z_size + k + 1) * y_size + j + 0];
                const d000 = (field[((i + 0) * z_size + k + 0) * y_size + j + 1] - v000) * y_step;
                const d001 = (field[((i + 0) * z_size + k + 1) * y_size + j + 1] - v001) * y_step;
                const d100 = (field[((i + 1) * z_size + k + 0) * y_size + j + 1] - v100) * y_step;
                const d101 = (field[((i + 1) * z_size + k + 1) * y_size + j + 1] - v101) * y_step;

                for (0..4) |dy| {
                    const x_step: f64 = 0.125;
                    var near = v000;
                    var far = v001;
                    const near_step = (v100 - v000) * x_step;
                    const far_step = (v101 - v001) * x_step;

                    for (0..8) |dx| {
                        var index: usize = ((dx + i * 8) << 11) | ((k * 8) << 7) | (j * 4 + dy);
                        const stride: usize = 128;
                        const z_step: f64 = 0.125;
                        var value = near;
                        const value_step = (far - near) * z_step;

                        for (0..8) |_| {
                            var id: i32 = 0;
                            if (value > 0.0) {
                                id = Blocks.id.stone;
                            }

                            blocks[index] = java.int.i2b(id);
                            index += stride;
                            value += value_step;
                        }

                        near += near_step;
                        far += far_step;
                    }

                    v000 += d000;
                    v001 += d001;
                    v100 += d100;
                    v101 += d101;
                }
            }
        }
    }
}

// TODO(port: biomes) BiomeGenBase.topBlock and fillerBlock.
pub fn topBlock(biome: BiomeGenBase) i8 {
    return java.int.i2b(if (biome == .desert or biome == .ice_desert) Blocks.id.sand else Blocks.id.grass);
}

pub fn fillerBlock(biome: BiomeGenBase) i8 {
    return java.int.i2b(if (biome == .desert or biome == .ice_desert) Blocks.id.sand else Blocks.id.dirt);
}

/// java: ChunkProviderSky.func_28072_a(II[B[LBiomeGenBase;)V
pub fn replaceSurface(self: *ChunkProviderSky, chunk_x: i32, chunk_z: i32, blocks: []i8, biomes: []const BiomeGenBase) void {
    const scale: f64 = @as(f64, 1.0) / @as(f64, 32.0);
    const x: f64 = @floatFromInt(chunk_x *% 16);
    const z: f64 = @floatFromInt(chunk_z *% 16);
    self.field_28083_n.generateNoiseOctaves(&self.field_28079_r, x, z, 0.0, 16, 16, 1, scale, scale, 1.0);
    self.field_28083_n.generateNoiseOctaves(&self.field_28078_s, x, 109.0134, z, 16, 1, 16, scale, 1.0, scale);
    self.field_28082_o.generateNoiseOctaves(&self.field_28077_t, x, z, 0.0, 16, 16, 1, scale * 2.0, scale * 2.0, scale * 2.0);

    for (0..16) |i| {
        for (0..16) |k| {
            const biome = biomes[i + k * 16];
            const depth = java.int.d2i(self.field_28077_t[i + k * 16] / 3.0 + 3.0 + self.field_28087_j.nextDouble() * 0.25);
            var remaining: i32 = -1;
            var top = topBlock(biome);
            var filler = fillerBlock(biome);

            var y: i32 = 127;
            while (y >= 0) : (y -= 1) {
                const index = (k * 16 + i) * 128 + @as(usize, @intCast(y));
                const block = blocks[index];
                if (block == 0) {
                    remaining = -1;
                } else if (block == Blocks.id.stone) {
                    if (remaining == -1) {
                        if (depth <= 0) {
                            top = 0;
                            filler = java.int.i2b(Blocks.id.stone);
                        }

                        remaining = depth;
                        if (y >= 0) {
                            blocks[index] = top;
                        } else {
                            blocks[index] = filler;
                        }
                    } else if (remaining > 0) {
                        remaining -= 1;
                        blocks[index] = filler;
                        if (remaining == 0 and filler == Blocks.id.sand) {
                            remaining = self.field_28087_j.nextIntBound(4);
                            filler = java.int.i2b(Blocks.id.sandStone);
                        }
                    }
                }
            }
        }
    }
}

/// java: ChunkProviderSky.prepareChunk(II)LChunk;
pub fn prepareChunk(self: *ChunkProviderSky, gpa: std.mem.Allocator, chunk_x: i32, chunk_z: i32) !*Chunk {
    return self.provideChunk(gpa, chunk_x, chunk_z);
}

/// java: ChunkProviderSky.provideChunk(II)LChunk;
pub fn provideChunk(self: *ChunkProviderSky, gpa: std.mem.Allocator, chunk_x: i32, chunk_z: i32) !*Chunk {
    self.field_28087_j.setSeed(@as(i64, chunk_x) *% 341873128712 +% @as(i64, chunk_z) *% 132897987541);
    const blocks = try gpa.create([32768]i8);
    errdefer gpa.destroy(blocks);
    @memset(blocks, 0);
    const chunk = try Chunk.initBlocks(gpa, self.field_28081_p, blocks, chunk_x, chunk_z);
    self.field_28075_v = oop.virtual(WorldChunkManager, "loadBlockGeneratorData", self.field_28081_p.getWorldChunkManager(), .{ self.field_28075_v, chunk_x *% 16, chunk_z *% 16, 16, 16 });
    self.generateTerrain(chunk_x, chunk_z, blocks);
    self.replaceSurface(chunk_x, chunk_z, blocks, self.field_28075_v.?);
    oop.virtual(MapGenBase, "generate", &self.field_28076_u.base, .{ self.field_28081_p, chunk_x, chunk_z, blocks });
    chunk.generateSkylightMap();
    return chunk;
}

/// java: ChunkProviderSky.func_28073_a([DIIIIII)[D
pub fn initializeNoiseField(self: *ChunkProviderSky, out: []f64, x: i32, y: i32, z: i32, x_size: i32, y_size: i32, z_size: i32) void {
    var horizontal: f64 = 684.412;
    const vertical: f64 = 684.412;
    const temperature = self.field_28081_p.getWorldChunkManager().temperature;
    const humidity = self.field_28081_p.getWorldChunkManager().humidity;
    const columns: usize = @intCast(x_size * z_size);
    const total: usize = @intCast(x_size * y_size * z_size);
    self.field_28096_a.generateNoiseOctaves2D(self.field_28090_g[0..columns], x, z, x_size, z_size, 1.121, 1.121, 0.5);
    self.field_28095_b.generateNoiseOctaves2D(self.field_28089_h[0..columns], x, z, x_size, z_size, 200.0, 200.0, 0.5);
    horizontal *= 2.0;
    const fx: f64 = @floatFromInt(x);
    const fy: f64 = @floatFromInt(y);
    const fz: f64 = @floatFromInt(z);
    self.field_28084_m.generateNoiseOctaves(self.field_28093_d[0..total], fx, fy, fz, x_size, y_size, z_size, horizontal / 80.0, vertical / 160.0, horizontal / 80.0);
    self.field_28086_k.generateNoiseOctaves(self.field_28092_e[0..total], fx, fy, fz, x_size, y_size, z_size, horizontal, vertical, horizontal);
    self.field_28085_l.generateNoiseOctaves(self.field_28091_f[0..total], fx, fy, fz, x_size, y_size, z_size, horizontal, vertical, horizontal);
    var n: usize = 0;
    var column: usize = 0;
    const step = java.int.idiv(16, x_size);

    var i: i32 = 0;
    while (i < x_size) : (i += 1) {
        const bx = i * step + java.int.idiv(step, 2);

        var k: i32 = 0;
        while (k < z_size) : (k += 1) {
            const bz = k * step + java.int.idiv(step, 2);
            const t = temperature[@intCast(bx * 16 + bz)];
            const h = humidity[@intCast(bx * 16 + bz)] * t;
            var wetness = 1.0 - h;
            wetness *= wetness;
            wetness *= wetness;
            wetness = 1.0 - wetness;
            var depth = (self.field_28090_g[column] + 256.0) / 512.0;
            depth *= wetness;
            if (depth > 1.0) {
                depth = 1.0;
            }

            var shape = self.field_28089_h[column] / 8000.0;
            if (shape < 0.0) {
                shape = -shape * 0.3;
            }

            shape = shape * 3.0 - 2.0;
            if (shape > 1.0) {
                shape = 1.0;
            }

            // b1.7.3 throws the shape away.
            shape /= 8.0;
            shape = 0.0;
            if (depth < 0.0) {
                depth = 0.0;
            }

            depth += 0.5;
            shape = shape * @as(f64, @floatFromInt(y_size)) / 16.0;
            column += 1;
            const middle = @as(f64, @floatFromInt(y_size)) / 2.0;

            var j: i32 = 0;
            while (j < y_size) : (j += 1) {
                var value: f64 = 0.0;
                // Never read.
                var bias = (@as(f64, @floatFromInt(j)) - middle) * 8.0 / depth;
                if (bias < 0.0) {
                    bias *= -1.0;
                }

                const low = self.field_28092_e[n] / 512.0;
                const high = self.field_28091_f[n] / 512.0;
                const mix = (self.field_28093_d[n] / 10.0 + 1.0) / 2.0;
                if (mix < 0.0) {
                    value = low;
                } else if (mix > 1.0) {
                    value = high;
                } else {
                    value = low + (high - low) * mix;
                }

                value -= 8.0;
                var edge: i32 = 32;
                if (j > y_size - edge) {
                    const fade: f64 = @as(f32, @floatFromInt(j - (y_size - edge))) / (@as(f32, @floatFromInt(edge)) - @as(f32, 1.0));
                    value = value * (1.0 - fade) + -30.0 * fade;
                }

                edge = 8;
                if (j < edge) {
                    const fade: f64 = @as(f32, @floatFromInt(edge - j)) / (@as(f32, @floatFromInt(edge)) - @as(f32, 1.0));
                    value = value * (1.0 - fade) + -30.0 * fade;
                }

                out[n] = value;
                n += 1;
            }
        }
    }
}

/// java: ChunkProviderSky.chunkExists(II)Z
pub fn chunkExists(_: *ChunkProviderSky, _: i32, _: i32) bool {
    return true;
}

fn plant(comptime Tree: type, world: *World, rand: *java.Random, x: i32, z: i32) void {
    var tree: Tree = undefined;
    tree.init();
    oop.virtual(WorldGenerator, "setGeneratorPosition", &tree.base, .{ 1.0, 1.0, 1.0 });
    _ = oop.virtual(WorldGenerator, "generate", &tree.base, .{ world, rand, x, world.getHeightValue(x, z), z });
}

// TODO(port: biomes) BiomeGenBase.getRandomWorldGenForTrees and its overrides, together with the
// setGeneratorPosition and generate calls made on what it returns.
pub fn plantTree(biome: BiomeGenBase, world: *World, rand: *java.Random, x: i32, z: i32) void {
    switch (biome) {
        .forest => if (rand.nextIntBound(5) == 0)
            plant(WorldGenForest, world, rand, x, z)
        else if (rand.nextIntBound(3) == 0)
            plant(WorldGenBigTree, world, rand, x, z)
        else
            plant(WorldGenTrees, world, rand, x, z),
        .rainforest => if (rand.nextIntBound(3) == 0)
            plant(WorldGenBigTree, world, rand, x, z)
        else
            plant(WorldGenTrees, world, rand, x, z),
        .taiga => if (rand.nextIntBound(3) == 0)
            plant(WorldGenTaiga1, world, rand, x, z)
        else
            plant(WorldGenTaiga2, world, rand, x, z),
        else => if (rand.nextIntBound(10) == 0)
            plant(WorldGenBigTree, world, rand, x, z)
        else
            plant(WorldGenTrees, world, rand, x, z),
    }
}

pub fn lake(world: *World, rand: *java.Random, block_id: i32, x: i32, y: i32, z: i32) void {
    var generator: WorldGenLakes = undefined;
    generator.init(block_id);
    _ = generator.generate(world, rand, x, y, z);
}

pub fn vein(world: *World, rand: *java.Random, block_id: i32, size: i32, x: i32, y: i32, z: i32) void {
    var generator: WorldGenMinable = undefined;
    generator.init(block_id, size);
    _ = generator.generate(world, rand, x, y, z);
}

pub fn flowers(world: *World, rand: *java.Random, block_id: i32, x: i32, y: i32, z: i32) void {
    var generator: WorldGenFlowers = undefined;
    generator.init(block_id);
    _ = generator.generate(world, rand, x, y, z);
}

pub fn spring(world: *World, rand: *java.Random, block_id: i32, x: i32, y: i32, z: i32) void {
    var generator: WorldGenLiquids = undefined;
    generator.init(block_id);
    _ = generator.generate(world, rand, x, y, z);
}

/// java: ChunkProviderSky.populate(LIChunkProvider;II)V
pub fn populate(self: *ChunkProviderSky, _: IChunkProvider, chunk_x: i32, chunk_z: i32) void {
    BlockSand.fall_instantly = true;
    const base_x = chunk_x *% 16;
    const base_z = chunk_z *% 16;
    const world = self.field_28081_p;
    const rand = &self.field_28087_j;
    const biome = oop.virtual(WorldChunkManager, "getBiomeGenAt", world.getWorldChunkManager(), .{ base_x +% 16, base_z +% 16 });
    rand.setSeed(world.getRandomSeed());
    const x_seed = java.int.ldiv(rand.nextLong(), 2) *% 2 +% 1;
    const z_seed = java.int.ldiv(rand.nextLong(), 2) *% 2 +% 1;
    rand.setSeed((@as(i64, chunk_x) *% x_seed +% @as(i64, chunk_z) *% z_seed) ^ world.getRandomSeed());

    if (rand.nextIntBound(4) == 0) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        lake(world, rand, Blocks.id.waterStill, x, y, z);
    }

    if (rand.nextIntBound(8) == 0) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(rand.nextIntBound(120) + 8);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        if (y < 64 or rand.nextIntBound(10) == 0) {
            lake(world, rand, Blocks.id.lavaStill, x, y, z);
        }
    }

    for (0..8) |_| {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        var dungeon: WorldGenDungeons = undefined;
        dungeon.init();
        _ = dungeon.generate(world, rand, x, y, z);
    }

    for (0..10) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16);
        var clay: WorldGenClay = undefined;
        clay.init(32);
        _ = clay.generate(world, rand, x, y, z);
    }

    for (0..20) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16);
        vein(world, rand, Blocks.id.dirt, 32, x, y, z);
    }

    for (0..10) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16);
        vein(world, rand, Blocks.id.gravel, 32, x, y, z);
    }

    for (0..20) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16);
        vein(world, rand, Blocks.id.oreCoal, 16, x, y, z);
    }

    for (0..20) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(64);
        const z = base_z +% rand.nextIntBound(16);
        vein(world, rand, Blocks.id.oreIron, 8, x, y, z);
    }

    for (0..2) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(32);
        const z = base_z +% rand.nextIntBound(16);
        vein(world, rand, Blocks.id.oreGold, 8, x, y, z);
    }

    for (0..8) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(16);
        const z = base_z +% rand.nextIntBound(16);
        vein(world, rand, Blocks.id.oreRedstone, 7, x, y, z);
    }

    for (0..1) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(16);
        const z = base_z +% rand.nextIntBound(16);
        vein(world, rand, Blocks.id.oreDiamond, 7, x, y, z);
    }

    for (0..1) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(16) + rand.nextIntBound(16);
        const z = base_z +% rand.nextIntBound(16);
        vein(world, rand, Blocks.id.oreLapis, 6, x, y, z);
    }

    const tree_scale: f64 = 0.5;
    const density = java.int.d2i((self.field_28094_c.noise2D(@as(f64, @floatFromInt(base_x)) * tree_scale, @as(f64, @floatFromInt(base_z)) * tree_scale) / 8.0 + rand.nextDouble() * 4.0 + 4.0) / 3.0);
    var trees: i32 = 0;
    if (rand.nextIntBound(10) == 0) {
        trees += 1;
    }

    if (biome == .forest) {
        trees +%= density +% 5;
    }

    if (biome == .rainforest) {
        trees +%= density +% 5;
    }

    if (biome == .seasonal_forest) {
        trees +%= density +% 2;
    }

    if (biome == .taiga) {
        trees +%= density +% 5;
    }

    if (biome == .desert) {
        trees -%= 20;
    }

    if (biome == .tundra) {
        trees -%= 20;
    }

    if (biome == .plains) {
        trees -%= 20;
    }

    var n: i32 = 0;
    while (n < trees) : (n += 1) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const z = base_z +% rand.nextIntBound(16) +% 8;
        plantTree(biome, world, rand, x, z);
    }

    for (0..2) |_| {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        flowers(world, rand, Blocks.id.plantYellow, x, y, z);
    }

    if (rand.nextIntBound(2) == 0) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        flowers(world, rand, Blocks.id.plantRed, x, y, z);
    }

    if (rand.nextIntBound(4) == 0) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        flowers(world, rand, Blocks.id.mushroomBrown, x, y, z);
    }

    if (rand.nextIntBound(8) == 0) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        flowers(world, rand, Blocks.id.mushroomRed, x, y, z);
    }

    for (0..10) |_| {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        var reed: WorldGenReed = undefined;
        reed.init();
        _ = reed.generate(world, rand, x, y, z);
    }

    if (rand.nextIntBound(32) == 0) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        var pumpkin: WorldGenPumpkin = undefined;
        pumpkin.init();
        _ = pumpkin.generate(world, rand, x, y, z);
    }

    var cacti: i32 = 0;
    if (biome == .desert) {
        cacti += 10;
    }

    n = 0;
    while (n < cacti) : (n += 1) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        var cactus: WorldGenCactus = undefined;
        cactus.init();
        _ = cactus.generate(world, rand, x, y, z);
    }

    for (0..50) |_| {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(rand.nextIntBound(120) + 8);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        spring(world, rand, Blocks.id.waterMoving, x, y, z);
    }

    for (0..20) |_| {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(rand.nextIntBound(rand.nextIntBound(112) + 8) + 8);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        spring(world, rand, Blocks.id.lavaMoving, x, y, z);
    }

    self.field_28074_w = oop.virtual(WorldChunkManager, "getTemperatures", world.getWorldChunkManager(), .{ self.field_28074_w, base_x +% 8, base_z +% 8, 16, 16 });
    const temperatures = self.field_28074_w.?;

    var x = base_x +% 8;
    while (x < base_x +% 8 +% 16) : (x +%= 1) {
        var z = base_z +% 8;
        while (z < base_z +% 8 +% 16) : (z +%= 1) {
            const i = x -% (base_x +% 8);
            const k = z -% (base_z +% 8);
            const y = world.findTopSolidBlock(x, z);
            const temperature = temperatures[@intCast(i * 16 + k)] - @as(f64, @floatFromInt(y -% 64)) / 64.0 * 0.3;
            if (temperature < 0.5 and y > 0 and y < 128 and world.isAirBlock(x, y, z) and oop.virtual(Material, "getIsSolid", world.getBlockMaterial(x, y - 1, z), .{}) and world.getBlockMaterial(x, y - 1, z) != Material.ice) {
                _ = world.setBlockWithNotify(x, y, z, Blocks.id.snow);
            }
        }
    }

    BlockSand.fall_instantly = false;
}

/// java: ChunkProviderSky.saveChunks(ZLIProgressUpdate;)Z
pub fn saveChunks(_: *ChunkProviderSky, _: bool, _: ?IProgressUpdate) bool {
    return true;
}

/// java: ChunkProviderSky.unload100OldestChunks()Z
pub fn unload100OldestChunks(_: *ChunkProviderSky) bool {
    return false;
}

/// java: ChunkProviderSky.canSave()Z
pub fn canSave(_: *ChunkProviderSky) bool {
    return true;
}

/// java: ChunkProviderSky.makeString()Ljava/lang/String;
pub fn makeString(_: *ChunkProviderSky) []const u8 {
    return "RandomLevelSource";
}
