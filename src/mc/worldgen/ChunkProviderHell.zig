const std = @import("std");

const java = @import("java");
const oop = java.oop;

const BlockSand = @import("../block/BlockSand.zig");
const Blocks = @import("../block/Blocks.zig");
const IProgressUpdate = @import("../util/IProgressUpdate.zig");
const Chunk = @import("../world/Chunk.zig");
const World = @import("../world/World.zig");
const MapGenBase = @import("MapGenBase.zig");
const MapGenCavesHell = @import("MapGenCavesHell.zig");
const NoiseGeneratorOctaves = @import("NoiseGeneratorOctaves.zig");
const WorldGenFire = @import("WorldGenFire.zig");
const WorldGenFlowers = @import("WorldGenFlowers.zig");
const WorldGenGlowStone1 = @import("WorldGenGlowStone1.zig");
const WorldGenGlowStone2 = @import("WorldGenGlowStone2.zig");
const WorldGenHellLava = @import("WorldGenHellLava.zig");

const ChunkProviderHell = @This();

// TODO(port: storage-2) the interface; nothing here reads the argument of that type.
const IChunkProvider = *anyopaque;

// The only size of noise field the game asks for.
const field_x = 5;
const field_y = 17;
const field_z = 5;

hell_rng: java.Random,
field_4169_i: NoiseGeneratorOctaves,
field_4168_j: NoiseGeneratorOctaves,
field_4167_k: NoiseGeneratorOctaves,
field_4166_l: NoiseGeneratorOctaves,
field_4165_m: NoiseGeneratorOctaves,
field_4177_a: NoiseGeneratorOctaves,
field_4176_b: NoiseGeneratorOctaves,
world_obj: *World,
field_4163_o: [field_x * field_y * field_z]f64,
field_4162_p: [256]f64,
field_4161_q: [256]f64,
field_4160_r: [256]f64,
field_4159_s: MapGenCavesHell,
field_4175_c: [field_x * field_y * field_z]f64,
field_4174_d: [field_x * field_y * field_z]f64,
field_4173_e: [field_x * field_y * field_z]f64,
field_4172_f: [field_x * field_z]f64,
field_4171_g: [field_x * field_z]f64,

/// java: ChunkProviderHell.<init>(LWorld;J)V
pub fn init(self: *ChunkProviderHell, world: *World, seed: i64) void {
    self.field_4162_p = @splat(0.0);
    self.field_4161_q = @splat(0.0);
    self.field_4160_r = @splat(0.0);
    self.field_4159_s.init();
    self.world_obj = world;
    self.hell_rng = .init(seed);
    self.field_4169_i = .init(&self.hell_rng, 16);
    self.field_4168_j = .init(&self.hell_rng, 16);
    self.field_4167_k = .init(&self.hell_rng, 8);
    self.field_4166_l = .init(&self.hell_rng, 4);
    self.field_4165_m = .init(&self.hell_rng, 4);
    self.field_4177_a = .init(&self.hell_rng, 10);
    self.field_4176_b = .init(&self.hell_rng, 16);
}

/// java: ChunkProviderHell.func_4059_a(II[B)V
pub fn generateTerrain(self: *ChunkProviderHell, chunk_x: i32, chunk_z: i32, blocks: []i8) void {
    const cells: i32 = 4;
    const lava_level: i32 = 32;
    const x_size: i32 = cells + 1;
    const y_size: i32 = 17;
    const z_size: i32 = cells + 1;
    self.initializeNoiseField(&self.field_4163_o, chunk_x *% cells, 0, chunk_z *% cells, x_size, y_size, z_size);
    const field = &self.field_4163_o;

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

                        for (0..4) |_| {
                            var id: i32 = 0;
                            if (@as(i32, @intCast(j * 8 + dy)) < lava_level) {
                                id = Blocks.id.lavaStill;
                            }

                            if (value > 0.0) {
                                id = Blocks.id.netherrack;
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

/// java: ChunkProviderHell.func_4058_b(II[B)V
pub fn replaceSurface(self: *ChunkProviderHell, chunk_x: i32, chunk_z: i32, blocks: []i8) void {
    const sea_level: i32 = 64;
    const scale: f64 = @as(f64, 1.0) / @as(f64, 32.0);
    const x: f64 = @floatFromInt(chunk_x *% 16);
    const z: f64 = @floatFromInt(chunk_z *% 16);
    self.field_4166_l.generateNoiseOctaves(&self.field_4162_p, x, z, 0.0, 16, 16, 1, scale, scale, 1.0);
    self.field_4166_l.generateNoiseOctaves(&self.field_4161_q, x, 109.0134, z, 16, 1, 16, scale, 1.0, scale);
    self.field_4165_m.generateNoiseOctaves(&self.field_4160_r, x, z, 0.0, 16, 16, 1, scale * 2.0, scale * 2.0, scale * 2.0);

    const netherrack = java.int.i2b(Blocks.id.netherrack);

    for (0..16) |i| {
        for (0..16) |k| {
            const soul_sand = self.field_4162_p[i + k * 16] + self.hell_rng.nextDouble() * 0.2 > 0.0;
            const gravel = self.field_4161_q[i + k * 16] + self.hell_rng.nextDouble() * 0.2 > 0.0;
            const depth = java.int.d2i(self.field_4160_r[i + k * 16] / 3.0 + 3.0 + self.hell_rng.nextDouble() * 0.25);
            var remaining: i32 = -1;
            var top: i8 = netherrack;
            var filler: i8 = netherrack;

            var y: i32 = 127;
            while (y >= 0) : (y -= 1) {
                const index = (k * 16 + i) * 128 + @as(usize, @intCast(y));
                if (y >= 127 - self.hell_rng.nextIntBound(5)) {
                    blocks[index] = java.int.i2b(Blocks.id.bedrock);
                } else if (y <= 0 + self.hell_rng.nextIntBound(5)) {
                    blocks[index] = java.int.i2b(Blocks.id.bedrock);
                } else {
                    const block = blocks[index];
                    if (block == 0) {
                        remaining = -1;
                    } else if (block == Blocks.id.netherrack) {
                        if (remaining == -1) {
                            if (depth <= 0) {
                                top = 0;
                                filler = netherrack;
                            } else if (y >= sea_level - 4 and y <= sea_level + 1) {
                                top = netherrack;
                                filler = netherrack;
                                if (gravel) {
                                    top = java.int.i2b(Blocks.id.gravel);
                                }

                                if (gravel) {
                                    filler = netherrack;
                                }

                                if (soul_sand) {
                                    top = java.int.i2b(Blocks.id.slowSand);
                                }

                                if (soul_sand) {
                                    filler = java.int.i2b(Blocks.id.slowSand);
                                }
                            }

                            if (y < sea_level and top == 0) {
                                top = java.int.i2b(Blocks.id.lavaStill);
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
                        }
                    }
                }
            }
        }
    }
}

/// java: ChunkProviderHell.prepareChunk(II)LChunk;
pub fn prepareChunk(self: *ChunkProviderHell, gpa: std.mem.Allocator, chunk_x: i32, chunk_z: i32) !*Chunk {
    return self.provideChunk(gpa, chunk_x, chunk_z);
}

/// java: ChunkProviderHell.provideChunk(II)LChunk;
pub fn provideChunk(self: *ChunkProviderHell, gpa: std.mem.Allocator, chunk_x: i32, chunk_z: i32) !*Chunk {
    self.hell_rng.setSeed(@as(i64, chunk_x) *% 341873128712 +% @as(i64, chunk_z) *% 132897987541);
    const blocks = try gpa.create([32768]i8);
    errdefer gpa.destroy(blocks);
    @memset(blocks, 0);
    self.generateTerrain(chunk_x, chunk_z, blocks);
    self.replaceSurface(chunk_x, chunk_z, blocks);
    oop.virtual(MapGenBase, "generate", &self.field_4159_s.base, .{ self.world_obj, chunk_x, chunk_z, blocks });
    return Chunk.initBlocks(gpa, self.world_obj, blocks, chunk_x, chunk_z);
}

/// java: ChunkProviderHell.func_4057_a([DIIIIII)[D
pub fn initializeNoiseField(self: *ChunkProviderHell, out: []f64, x: i32, y: i32, z: i32, x_size: i32, y_size: i32, z_size: i32) void {
    const horizontal: f64 = 684.412;
    const vertical: f64 = 2053.236;
    const fx: f64 = @floatFromInt(x);
    const fy: f64 = @floatFromInt(y);
    const fz: f64 = @floatFromInt(z);
    const columns: usize = @intCast(x_size * z_size);
    const total: usize = @intCast(x_size * y_size * z_size);
    self.field_4177_a.generateNoiseOctaves(self.field_4172_f[0..columns], fx, fy, fz, x_size, 1, z_size, 1.0, 0.0, 1.0);
    self.field_4176_b.generateNoiseOctaves(self.field_4171_g[0..columns], fx, fy, fz, x_size, 1, z_size, 100.0, 0.0, 100.0);
    self.field_4167_k.generateNoiseOctaves(self.field_4175_c[0..total], fx, fy, fz, x_size, y_size, z_size, horizontal / 80.0, vertical / 60.0, horizontal / 80.0);
    self.field_4169_i.generateNoiseOctaves(self.field_4174_d[0..total], fx, fy, fz, x_size, y_size, z_size, horizontal, vertical, horizontal);
    self.field_4168_j.generateNoiseOctaves(self.field_4173_e[0..total], fx, fy, fz, x_size, y_size, z_size, horizontal, vertical, horizontal);
    var n: usize = 0;
    var column: usize = 0;
    var curve_buf: [field_y]f64 = undefined;
    const curve = curve_buf[0..@intCast(y_size)];

    for (curve, 0..) |*c, j_index| {
        const j: i32 = @intCast(j_index);
        c.* = java.Math.cos(@as(f64, @floatFromInt(j)) * @as(f64, std.math.pi) * 6.0 / @as(f64, @floatFromInt(y_size))) * 2.0;
        var edge: f64 = @floatFromInt(j);
        if (j > java.int.idiv(y_size, 2)) {
            edge = @floatFromInt(y_size - 1 - j);
        }

        if (edge < 4.0) {
            edge = 4.0 - edge;
            c.* -= edge * edge * edge * 10.0;
        }
    }

    for (0..@intCast(x_size)) |_| {
        for (0..@intCast(z_size)) |_| {
            var depth = (self.field_4172_f[column] + 256.0) / 512.0;
            if (depth > 1.0) {
                depth = 1.0;
            }

            const floor: f64 = 0.0;
            var shape = self.field_4171_g[column] / 8000.0;
            if (shape < 0.0) {
                shape = -shape;
            }

            shape = shape * 3.0 - 3.0;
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

                shape /= 6.0;
            }

            // Neither is read again: b1.7.3 computes them and leaves them unused.
            depth += 0.5;
            shape = shape * @as(f64, @floatFromInt(y_size)) / 16.0;
            column += 1;

            var j: i32 = 0;
            while (j < y_size) : (j += 1) {
                var value: f64 = 0.0;
                const bias = curve[@intCast(j)];
                const low = self.field_4174_d[n] / 512.0;
                const high = self.field_4173_e[n] / 512.0;
                const mix = (self.field_4175_c[n] / 10.0 + 1.0) / 2.0;
                if (mix < 0.0) {
                    value = low;
                } else if (mix > 1.0) {
                    value = high;
                } else {
                    value = low + (high - low) * mix;
                }

                value -= bias;
                if (j > y_size - 4) {
                    const t: f64 = @as(f32, @floatFromInt(j - (y_size - 4))) / @as(f32, 3.0);
                    value = value * (1.0 - t) + -10.0 * t;
                }

                if (@as(f64, @floatFromInt(j)) < floor) {
                    var t = (floor - @as(f64, @floatFromInt(j))) / 4.0;
                    if (t < 0.0) {
                        t = 0.0;
                    }

                    if (t > 1.0) {
                        t = 1.0;
                    }

                    value = value * (1.0 - t) + -10.0 * t;
                }

                out[n] = value;
                n += 1;
            }
        }
    }
}

/// java: ChunkProviderHell.chunkExists(II)Z
pub fn chunkExists(_: *ChunkProviderHell, _: i32, _: i32) bool {
    return true;
}

/// java: ChunkProviderHell.populate(LIChunkProvider;II)V
pub fn populate(self: *ChunkProviderHell, _: IChunkProvider, chunk_x: i32, chunk_z: i32) void {
    BlockSand.fall_instantly = true;
    const base_x = chunk_x *% 16;
    const base_z = chunk_z *% 16;
    const world = self.world_obj;
    const rand = &self.hell_rng;

    for (0..8) |_| {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(120) + 4;
        const z = base_z +% rand.nextIntBound(16) +% 8;
        var lava: WorldGenHellLava = undefined;
        lava.init(Blocks.id.lavaMoving);
        _ = lava.generate(world, rand, x, y, z);
    }

    var count = rand.nextIntBound(rand.nextIntBound(10) + 1) + 1;

    var n: i32 = 0;
    while (n < count) : (n += 1) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(120) + 4;
        const z = base_z +% rand.nextIntBound(16) +% 8;
        var fire: WorldGenFire = undefined;
        fire.init();
        _ = fire.generate(world, rand, x, y, z);
    }

    count = rand.nextIntBound(rand.nextIntBound(10) + 1);

    n = 0;
    while (n < count) : (n += 1) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(120) + 4;
        const z = base_z +% rand.nextIntBound(16) +% 8;
        var glow_stone: WorldGenGlowStone1 = undefined;
        glow_stone.init();
        _ = glow_stone.generate(world, rand, x, y, z);
    }

    for (0..10) |_| {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        var glow_stone: WorldGenGlowStone2 = undefined;
        glow_stone.init();
        _ = glow_stone.generate(world, rand, x, y, z);
    }

    if (rand.nextIntBound(1) == 0) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        var mushroom: WorldGenFlowers = undefined;
        mushroom.init(Blocks.id.mushroomBrown);
        _ = mushroom.generate(world, rand, x, y, z);
    }

    if (rand.nextIntBound(1) == 0) {
        const x = base_x +% rand.nextIntBound(16) +% 8;
        const y = rand.nextIntBound(128);
        const z = base_z +% rand.nextIntBound(16) +% 8;
        var mushroom: WorldGenFlowers = undefined;
        mushroom.init(Blocks.id.mushroomRed);
        _ = mushroom.generate(world, rand, x, y, z);
    }

    BlockSand.fall_instantly = false;
}

/// java: ChunkProviderHell.saveChunks(ZLIProgressUpdate;)Z
pub fn saveChunks(_: *ChunkProviderHell, _: bool, _: ?IProgressUpdate) bool {
    return true;
}

/// java: ChunkProviderHell.unload100OldestChunks()Z
pub fn unload100OldestChunks(_: *ChunkProviderHell) bool {
    return false;
}

/// java: ChunkProviderHell.canSave()Z
pub fn canSave(_: *ChunkProviderHell) bool {
    return true;
}

/// java: ChunkProviderHell.makeString()Ljava/lang/String;
pub fn makeString(_: *ChunkProviderHell) []const u8 {
    return "HellRandomLevelSource";
}
