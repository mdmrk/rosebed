const std = @import("std");

const java = @import("java");
const oop = java.oop;

const BlockSand = @import("../block/BlockSand.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const IProgressUpdate = @import("../util/IProgressUpdate.zig");
const Chunk = @import("../world/Chunk.zig");
const World = @import("../world/World.zig");
const ChunkProviderSky = @import("ChunkProviderSky.zig");
const MapGenBase = @import("MapGenBase.zig");
const MapGenCaves = @import("MapGenCaves.zig");
const NoiseGeneratorOctaves = @import("NoiseGeneratorOctaves.zig");
const WorldChunkManager = @import("WorldChunkManager.zig");
const WorldGenCactus = @import("WorldGenCactus.zig");
const WorldGenClay = @import("WorldGenClay.zig");
const WorldGenDeadBush = @import("WorldGenDeadBush.zig");
const WorldGenDungeons = @import("WorldGenDungeons.zig");
const WorldGenPumpkin = @import("WorldGenPumpkin.zig");
const WorldGenReed = @import("WorldGenReed.zig");
const WorldGenTallGrass = @import("WorldGenTallGrass.zig");

const ChunkProviderGenerate = @This();

const BiomeGenBase = WorldChunkManager.BiomeGenBase;

// TODO(port: storage-2) the interface; nothing here reads the argument of that type.
const IChunkProvider = *anyopaque;

// The only size of noise field the game asks for.
const field_x = 5;
const field_y = 17;
const field_z = 5;

rand: java.Random,
field_912_k: NoiseGeneratorOctaves,
field_911_l: NoiseGeneratorOctaves,
field_910_m: NoiseGeneratorOctaves,
field_909_n: NoiseGeneratorOctaves,
field_908_o: NoiseGeneratorOctaves,
field_922_a: NoiseGeneratorOctaves,
field_921_b: NoiseGeneratorOctaves,
mob_spawner_noise: NoiseGeneratorOctaves,
world_obj: *World,
field_4180_q: [field_x * field_y * field_z]f64,
sand_noise: [256]f64,
gravel_noise: [256]f64,
stone_noise: [256]f64,
field_902_u: MapGenCaves,
// This and generated_temperatures are allocated by the world's chunk manager.
biomes_for_generation: ?[]*BiomeGenBase,
field_4185_d: [field_x * field_y * field_z]f64,
field_4184_e: [field_x * field_y * field_z]f64,
field_4183_f: [field_x * field_y * field_z]f64,
field_4182_g: [field_x * field_z]f64,
field_4181_h: [field_x * field_z]f64,
field_914_i: [32][32]i32,
generated_temperatures: ?[]f64,

/// java: ChunkProviderGenerate.<init>(LWorld;J)V
pub fn init(self: *ChunkProviderGenerate, world: *World, seed: i64) void {
    self.sand_noise = @splat(0.0);
    self.gravel_noise = @splat(0.0);
    self.stone_noise = @splat(0.0);
    self.field_902_u.init();
    self.field_914_i = @splat(@splat(0));
    self.biomes_for_generation = null;
    self.generated_temperatures = null;
    self.world_obj = world;
    self.rand = .init(seed);
    self.field_912_k = .init(&self.rand, 16);
    self.field_911_l = .init(&self.rand, 16);
    self.field_910_m = .init(&self.rand, 8);
    self.field_909_n = .init(&self.rand, 4);
    self.field_908_o = .init(&self.rand, 4);
    self.field_922_a = .init(&self.rand, 10);
    self.field_921_b = .init(&self.rand, 16);
    self.mob_spawner_noise = .init(&self.rand, 8);
}

/// Frees what the chunk manager allocated; `gpa` is the manager's.
pub fn deinit(self: *ChunkProviderGenerate, gpa: std.mem.Allocator) void {
    if (self.biomes_for_generation) |biomes| gpa.free(biomes);
    if (self.generated_temperatures) |temperatures| gpa.free(temperatures);
}

/// java: ChunkProviderGenerate.generateTerrain(II[B[LBiomeGenBase;[D)V
pub fn generateTerrain(self: *ChunkProviderGenerate, chunk_x: i32, chunk_z: i32, blocks: []i8, temperatures: []const f64) void {
    const cells: i32 = 4;
    const sea_level: usize = 64;
    const x_size: i32 = cells + 1;
    const y_size: i32 = 17;
    const z_size: i32 = cells + 1;
    self.initializeNoiseField(&self.field_4180_q, chunk_x *% cells, 0, chunk_z *% cells, x_size, y_size, z_size);
    const field = &self.field_4180_q;

    for (0..cells) |i| {
        for (0..cells) |k| {
            for (0..16) |j| {
                const y_step: f64 = 0.125;
                var v000 = field[((i + 0) * z_size + k + 0) * y_size + j + 0];
                var v001 = field[((i + 0) * z_size + k + 1) * y_size + j + 0];
                var v100 = field[((i + 1) * z_size + k + 0) * y_size + j + 0];
                var v101 = field[((i + 1) * z_size + k + 1) * y_size + j + 0];
                const d000 = (field[((i + 0) * z_size + k + 0) * y_size + j + 1] - v000) * y_step;
                const d001 = (field[((i + 0) * z_size + k + 1) * y_size + j + 1] - v001) * y_step;
                const d100 = (field[((i + 1) * z_size + k + 0) * y_size + j + 1] - v100) * y_step;
                const d101 = (field[((i + 1) * z_size + k + 1) * y_size + j + 1] - v101) * y_step;

                for (0..8) |dy| {
                    const x_step: f64 = 0.25;
                    var near = v000;
                    var far = v001;
                    const near_step = (v100 - v000) * x_step;
                    const far_step = (v101 - v001) * x_step;

                    for (0..4) |dx| {
                        var index: usize = ((dx + i * 4) << 11) | ((k * 4) << 7) | (j * 8 + dy);
                        const stride: usize = 128;
                        const z_step: f64 = 0.25;
                        var value = near;
                        const value_step = (far - near) * z_step;

                        for (0..4) |dz| {
                            const temperature = temperatures[(i * 4 + dx) * 16 + k * 4 + dz];
                            var id: i32 = 0;
                            if (j * 8 + dy < sea_level) {
                                if (temperature < 0.5 and j * 8 + dy >= sea_level - 1) {
                                    id = Blocks.id.ice;
                                } else {
                                    id = Blocks.id.waterStill;
                                }
                            }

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

/// java: ChunkProviderGenerate.replaceBlocksForBiome(II[B[LBiomeGenBase;)V
pub fn replaceBlocksForBiome(self: *ChunkProviderGenerate, chunk_x: i32, chunk_z: i32, blocks: []i8, biomes: []const *BiomeGenBase) void {
    const sea_level: i32 = 64;
    const scale: f64 = @as(f64, 1.0) / @as(f64, 32.0);
    const x: f64 = @floatFromInt(chunk_x *% 16);
    const z: f64 = @floatFromInt(chunk_z *% 16);
    self.field_909_n.generateNoiseOctaves(&self.sand_noise, x, z, 0.0, 16, 16, 1, scale, scale, 1.0);
    self.field_909_n.generateNoiseOctaves(&self.gravel_noise, x, 109.0134, z, 16, 1, 16, scale, 1.0, scale);
    self.field_908_o.generateNoiseOctaves(&self.stone_noise, x, z, 0.0, 16, 16, 1, scale * 2.0, scale * 2.0, scale * 2.0);

    for (0..16) |i| {
        for (0..16) |k| {
            const biome = biomes[i + k * 16];
            const sandy = self.sand_noise[i + k * 16] + self.rand.nextDouble() * 0.2 > 0.0;
            const gravelly = self.gravel_noise[i + k * 16] + self.rand.nextDouble() * 0.2 > 3.0;
            const depth = java.int.d2i(self.stone_noise[i + k * 16] / 3.0 + 3.0 + self.rand.nextDouble() * 0.25);
            var remaining: i32 = -1;
            var top = biome.top_block;
            var filler = biome.filler_block;

            var y: i32 = 127;
            while (y >= 0) : (y -= 1) {
                const index = (k * 16 + i) * 128 + @as(usize, @intCast(y));
                if (y <= 0 + self.rand.nextIntBound(5)) {
                    blocks[index] = java.int.i2b(Blocks.id.bedrock);
                } else {
                    const block = blocks[index];
                    if (block == 0) {
                        remaining = -1;
                    } else if (block == Blocks.id.stone) {
                        if (remaining == -1) {
                            if (depth <= 0) {
                                top = 0;
                                filler = java.int.i2b(Blocks.id.stone);
                            } else if (y >= sea_level - 4 and y <= sea_level + 1) {
                                top = biome.top_block;
                                filler = biome.filler_block;
                                if (gravelly) {
                                    top = 0;
                                }

                                if (gravelly) {
                                    filler = java.int.i2b(Blocks.id.gravel);
                                }

                                if (sandy) {
                                    top = java.int.i2b(Blocks.id.sand);
                                }

                                if (sandy) {
                                    filler = java.int.i2b(Blocks.id.sand);
                                }
                            }

                            if (y < sea_level and top == 0) {
                                top = java.int.i2b(Blocks.id.waterStill);
                            }

                            remaining = depth;
                            if (y >= sea_level - 1) {
                                blocks[index] = top;
                            } else {
                                blocks[index] = filler;
                            }
                        } else if (remaining > 0) {
                            remaining -= 1;
                            blocks[index] = filler;
                            if (remaining == 0 and filler == Blocks.id.sand) {
                                remaining = self.rand.nextIntBound(4);
                                filler = java.int.i2b(Blocks.id.sandStone);
                            }
                        }
                    }
                }
            }
        }
    }
}

/// java: ChunkProviderGenerate.prepareChunk(II)LChunk;
pub fn prepareChunk(self: *ChunkProviderGenerate, gpa: std.mem.Allocator, chunk_x: i32, chunk_z: i32) !*Chunk {
    return self.provideChunk(gpa, chunk_x, chunk_z);
}

/// java: ChunkProviderGenerate.provideChunk(II)LChunk;
pub fn provideChunk(self: *ChunkProviderGenerate, gpa: std.mem.Allocator, chunk_x: i32, chunk_z: i32) !*Chunk {
    self.rand.setSeed(@as(i64, chunk_x) *% 341873128712 +% @as(i64, chunk_z) *% 132897987541);
    const blocks = try gpa.create([32768]i8);
    errdefer gpa.destroy(blocks);
    @memset(blocks, 0);
    const chunk = try Chunk.initBlocks(gpa, self.world_obj, blocks, chunk_x, chunk_z);
    self.biomes_for_generation = oop.virtual(WorldChunkManager, "loadBlockGeneratorData", self.world_obj.getWorldChunkManager(), .{ self.biomes_for_generation, chunk_x *% 16, chunk_z *% 16, 16, 16 });
    const temperatures = self.world_obj.getWorldChunkManager().temperature;
    self.generateTerrain(chunk_x, chunk_z, blocks, temperatures);
    self.replaceBlocksForBiome(chunk_x, chunk_z, blocks, self.biomes_for_generation.?);
    oop.virtual(MapGenBase, "generate", &self.field_902_u.base, .{ self.world_obj, chunk_x, chunk_z, blocks });
    chunk.generateSkylightMap();
    return chunk;
}

/// java: ChunkProviderGenerate.func_4061_a([DIIIIII)[D
pub fn initializeNoiseField(self: *ChunkProviderGenerate, out: []f64, x: i32, y: i32, z: i32, x_size: i32, y_size: i32, z_size: i32) void {
    const horizontal: f64 = 684.412;
    const vertical: f64 = 684.412;
    const temperature = self.world_obj.getWorldChunkManager().temperature;
    const humidity = self.world_obj.getWorldChunkManager().humidity;
    const columns: usize = @intCast(x_size * z_size);
    const total: usize = @intCast(x_size * y_size * z_size);
    self.field_922_a.generateNoiseOctaves2D(self.field_4182_g[0..columns], x, z, x_size, z_size, 1.121, 1.121, 0.5);
    self.field_921_b.generateNoiseOctaves2D(self.field_4181_h[0..columns], x, z, x_size, z_size, 200.0, 200.0, 0.5);
    const fx: f64 = @floatFromInt(x);
    const fy: f64 = @floatFromInt(y);
    const fz: f64 = @floatFromInt(z);
    self.field_910_m.generateNoiseOctaves(self.field_4185_d[0..total], fx, fy, fz, x_size, y_size, z_size, horizontal / 80.0, vertical / 160.0, horizontal / 80.0);
    self.field_912_k.generateNoiseOctaves(self.field_4184_e[0..total], fx, fy, fz, x_size, y_size, z_size, horizontal, vertical, horizontal);
    self.field_911_l.generateNoiseOctaves(self.field_4183_f[0..total], fx, fy, fz, x_size, y_size, z_size, horizontal, vertical, horizontal);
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
            var depth = (self.field_4182_g[column] + 256.0) / 512.0;
            depth *= wetness;
            if (depth > 1.0) {
                depth = 1.0;
            }

            var shape = self.field_4181_h[column] / 8000.0;
            if (shape < 0.0) {
                shape = -shape * 0.3;
            }

            shape = shape * 3.0 - 2.0;
            if (shape < 0.0) {
                shape /= 2.0;
                if (shape < -1.0) {
                    shape = -1.0;
                }

                shape /= 1.4;
                shape /= 2.0;
                depth = 0.0;
            } else {
                if (shape > 1.0) {
                    shape = 1.0;
                }

                shape /= 8.0;
            }

            if (depth < 0.0) {
                depth = 0.0;
            }

            depth += 0.5;
            shape = shape * @as(f64, @floatFromInt(y_size)) / 16.0;
            const middle = @as(f64, @floatFromInt(y_size)) / 2.0 + shape * 4.0;
            column += 1;

            var j: i32 = 0;
            while (j < y_size) : (j += 1) {
                var value: f64 = 0.0;
                var bias = (@as(f64, @floatFromInt(j)) - middle) * 12.0 / depth;
                if (bias < 0.0) {
                    bias *= 4.0;
                }

                const low = self.field_4184_e[n] / 512.0;
                const high = self.field_4183_f[n] / 512.0;
                const mix = (self.field_4185_d[n] / 10.0 + 1.0) / 2.0;
                if (mix < 0.0) {
                    value = low;
                } else if (mix > 1.0) {
                    value = high;
                } else {
                    value = low + (high - low) * mix;
                }

                value -= bias;
                if (j > y_size - 4) {
                    const fade: f64 = @as(f32, @floatFromInt(j - (y_size - 4))) / @as(f32, 3.0);
                    value = value * (1.0 - fade) + -10.0 * fade;
                }

                out[n] = value;
                n += 1;
            }
        }
    }
}

/// java: ChunkProviderGenerate.chunkExists(II)Z
pub fn chunkExists(_: *ChunkProviderGenerate, _: i32, _: i32) bool {
    return true;
}

/// java: ChunkProviderGenerate.populate(LIChunkProvider;II)V
pub fn populate(self: *ChunkProviderGenerate, _: IChunkProvider, chunk_x: i32, chunk_z: i32) void {
    BlockSand.fall_instantly = true;
    const base_x = chunk_x *% 16;
    const base_z = chunk_z *% 16;
    const world = self.world_obj;
    const rand = &self.rand;
    const biome = oop.virtual(WorldChunkManager, "getBiomeGenAt", world.getWorldChunkManager(), .{ base_x +% 16, base_z +% 16 });
    rand.setSeed(world.getRandomSeed());
    const x_seed = java.int.ldiv(rand.nextLong(), 2) *% 2 +% 1;
    const z_seed = java.int.ldiv(rand.nextLong(), 2) *% 2 +% 1;
    rand.setSeed((@as(i64, chunk_x) *% x_seed +% @as(i64, chunk_z) *% z_seed) ^ world.getRandomSeed());

    if (rand.nextIntBound(4) == 0) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        ChunkProviderSky.lake(world, rand, Blocks.id.waterStill, x, y, z);
    }

    if (rand.nextIntBound(8) == 0) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(rand.nextIntBound(120) + 8);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        if (y < 64 or rand.nextIntBound(10) == 0) {
            ChunkProviderSky.lake(world, rand, Blocks.id.lavaStill, x, y, z);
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
        ChunkProviderSky.vein(world, rand, Blocks.id.dirt, 32, x, y, z);
    }

    for (0..10) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16);
        ChunkProviderSky.vein(world, rand, Blocks.id.gravel, 32, x, y, z);
    }

    for (0..20) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16);
        ChunkProviderSky.vein(world, rand, Blocks.id.oreCoal, 16, x, y, z);
    }

    for (0..20) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(64);
        const z = base_z +% rand.nextIntBound(16);
        ChunkProviderSky.vein(world, rand, Blocks.id.oreIron, 8, x, y, z);
    }

    for (0..2) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(32);
        const z = base_z +% rand.nextIntBound(16);
        ChunkProviderSky.vein(world, rand, Blocks.id.oreGold, 8, x, y, z);
    }

    for (0..8) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(16);
        const z = base_z +% rand.nextIntBound(16);
        ChunkProviderSky.vein(world, rand, Blocks.id.oreRedstone, 7, x, y, z);
    }

    for (0..1) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(16);
        const z = base_z +% rand.nextIntBound(16);
        ChunkProviderSky.vein(world, rand, Blocks.id.oreDiamond, 7, x, y, z);
    }

    for (0..1) |_| {
        const x = base_x +% rand.nextIntBound(16);
        const y = rand.nextIntBound(16) + rand.nextIntBound(16);
        const z = base_z +% rand.nextIntBound(16);
        ChunkProviderSky.vein(world, rand, Blocks.id.oreLapis, 6, x, y, z);
    }

    const tree_scale: f64 = 0.5;
    const density = java.int.d2i((self.mob_spawner_noise.noise2D(@as(f64, @floatFromInt(base_x)) * tree_scale, @as(f64, @floatFromInt(base_z)) * tree_scale) / 8.0 + rand.nextDouble() * 4.0 + 4.0) / 3.0);
    var trees: i32 = 0;
    if (rand.nextIntBound(10) == 0) {
        trees += 1;
    }

    if (biome == BiomeGenBase.forest) {
        trees +%= density +% 5;
    }

    if (biome == BiomeGenBase.rainforest) {
        trees +%= density +% 5;
    }

    if (biome == BiomeGenBase.seasonalForest) {
        trees +%= density +% 2;
    }

    if (biome == BiomeGenBase.taiga) {
        trees +%= density +% 5;
    }

    if (biome == BiomeGenBase.desert) {
        trees -%= 20;
    }

    if (biome == BiomeGenBase.tundra) {
        trees -%= 20;
    }

    if (biome == BiomeGenBase.plains) {
        trees -%= 20;
    }

    var n: i32 = 0;
    while (n < trees) : (n += 1) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const z = base_z +% rand.nextIntBound(16) +% 8;
        ChunkProviderSky.plantTree(biome, world, rand, x, z);
    }

    var yellow: i32 = 0;
    if (biome == BiomeGenBase.forest) {
        yellow = 2;
    }

    if (biome == BiomeGenBase.seasonalForest) {
        yellow = 4;
    }

    if (biome == BiomeGenBase.taiga) {
        yellow = 2;
    }

    if (biome == BiomeGenBase.plains) {
        yellow = 3;
    }

    n = 0;
    while (n < yellow) : (n += 1) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        ChunkProviderSky.flowers(world, rand, Blocks.id.plantYellow, x, y, z);
    }

    var grass: i32 = 0;
    if (biome == BiomeGenBase.forest) {
        grass = 2;
    }

    if (biome == BiomeGenBase.rainforest) {
        grass = 10;
    }

    if (biome == BiomeGenBase.seasonalForest) {
        grass = 2;
    }

    if (biome == BiomeGenBase.taiga) {
        grass = 1;
    }

    if (biome == BiomeGenBase.plains) {
        grass = 10;
    }

    n = 0;
    while (n < grass) : (n += 1) {
        var meta: i32 = 1;
        if (biome == BiomeGenBase.rainforest and rand.nextIntBound(3) != 0) {
            meta = 2;
        }

        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        var tall_grass: WorldGenTallGrass = undefined;
        tall_grass.init(Blocks.id.tallGrass, meta);
        _ = tall_grass.generate(world, rand, x, y, z);
    }

    grass = 0;
    if (biome == BiomeGenBase.desert) {
        grass = 2;
    }

    n = 0;
    while (n < grass) : (n += 1) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        var dead_bush: WorldGenDeadBush = undefined;
        dead_bush.init(Blocks.id.deadBush);
        _ = dead_bush.generate(world, rand, x, y, z);
    }

    if (rand.nextIntBound(2) == 0) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        ChunkProviderSky.flowers(world, rand, Blocks.id.plantRed, x, y, z);
    }

    if (rand.nextIntBound(4) == 0) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        ChunkProviderSky.flowers(world, rand, Blocks.id.mushroomBrown, x, y, z);
    }

    if (rand.nextIntBound(8) == 0) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        ChunkProviderSky.flowers(world, rand, Blocks.id.mushroomRed, x, y, z);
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
    if (biome == BiomeGenBase.desert) {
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
        ChunkProviderSky.spring(world, rand, Blocks.id.waterMoving, x, y, z);
    }

    for (0..20) |_| {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(rand.nextIntBound(rand.nextIntBound(112) + 8) + 8);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        ChunkProviderSky.spring(world, rand, Blocks.id.lavaMoving, x, y, z);
    }

    self.generated_temperatures = oop.virtual(WorldChunkManager, "getTemperatures", world.getWorldChunkManager(), .{ self.generated_temperatures, base_x +% 8, base_z +% 8, 16, 16 });
    const temperatures = self.generated_temperatures.?;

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

/// java: ChunkProviderGenerate.saveChunks(ZLIProgressUpdate;)Z
pub fn saveChunks(_: *ChunkProviderGenerate, _: bool, _: ?IProgressUpdate) bool {
    return true;
}

/// java: ChunkProviderGenerate.unload100OldestChunks()Z
pub fn unload100OldestChunks(_: *ChunkProviderGenerate) bool {
    return false;
}

/// java: ChunkProviderGenerate.canSave()Z
pub fn canSave(_: *ChunkProviderGenerate) bool {
    return true;
}

/// java: ChunkProviderGenerate.makeString()Ljava/lang/String;
pub fn makeString(_: *ChunkProviderGenerate) []const u8 {
    return "RandomLevelSource";
}
