const java = @import("java");
const std = @import("std");

const Blocks = @import("../block/Blocks.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const MapGenBase = @import("MapGenBase.zig");

const MapGenCaves = @This();

pub const Base = MapGenBase;

base: MapGenBase,

/// java: MapGenCaves.<init>()V
pub fn init(self: *MapGenCaves) void {
    self.base.init();
    self.base.kind = .caves;
}

/// java: MapGenCaves.func_868_a(LWorld;IIII[B)V
pub fn recursiveGenerate(self: *MapGenCaves, world: *World, chunk_x: i32, chunk_z: i32, center_chunk_x: i32, center_chunk_z: i32, blocks: []i8) void {
    _ = world;
    var count = self.base.rand.nextIntBound(@as(i32, self.base.rand.nextIntBound(@as(i32, self.base.rand.nextIntBound(40) +% 1)) +% 1));
    if (self.base.rand.nextIntBound(15) != 0) {
        count = 0;
    }

    var var8: i32 = 0;
    while (var8 < count) : (var8 += 1) {
        const var9: f64 = @as(f64, @floatFromInt(chunk_x *% 16 +% self.base.rand.nextIntBound(16)));
        const var11: f64 = @as(f64, @floatFromInt(self.base.rand.nextIntBound(self.base.rand.nextIntBound(120) +% 8)));
        const var13: f64 = @as(f64, @floatFromInt(chunk_z *% 16 +% self.base.rand.nextIntBound(16)));
        var var15: i32 = 1;
        if (self.base.rand.nextIntBound(4) == 0) {
            self.carveRoom(center_chunk_x, center_chunk_z, blocks, var9, var11, var13);
            var15 +%= self.base.rand.nextIntBound(4);
        }

        var var16: i32 = 0;
        while (var16 < var15) : (var16 += 1) {
            const var17: f32 = self.base.rand.nextFloat() * @as(f32, @as(f32, std.math.pi)) * @as(f32, 2.0);
            const var18: f32 = (self.base.rand.nextFloat() - @as(f32, 0.5)) * @as(f32, 2.0) / @as(f32, 8.0);
            const var19: f32 = self.base.rand.nextFloat() * @as(f32, 2.0) + self.base.rand.nextFloat();
            self.carveTunnel(center_chunk_x, center_chunk_z, blocks, var9, var11, var13, var19, var17, var18, 0, 0, @as(f64, 1.0));
        }
    }
}

/// java: MapGenCaves.func_870_a(II[BDDD)V
fn carveRoom(self: *MapGenCaves, chunk_x: i32, chunk_z: i32, blocks: []i8, x: f64, y: f64, z: f64) void {
    self.carveTunnel(chunk_x, chunk_z, blocks, x, y, z, @as(f32, 1.0) + self.base.rand.nextFloat() * @as(f32, 6.0), @as(f32, 0.0), @as(f32, 0.0), -1, -1, @as(f64, 0.5));
}

/// java: MapGenCaves.releaseEntitySkin(II[BDDDFFFIID)V
fn carveTunnel(self: *MapGenCaves, chunk_x: i32, chunk_z: i32, blocks: []i8, x_in: f64, y_in: f64, z_in: f64, width_in: f32, angle_in: f32, pitch_in: f32, start_in: i32, length_in: i32, width_scale_in: f64) void {
    var x: f64 = x_in;
    var y: f64 = y_in;
    var z: f64 = z_in;
    const width: f32 = width_in;
    var angle: f32 = angle_in;
    var pitch: f32 = pitch_in;
    var start: i32 = start_in;
    var length: i32 = length_in;
    const width_scale: f64 = width_scale_in;

    const center_x: f64 = @as(f64, @floatFromInt(chunk_x *% 16 +% 8));
    const center_z: f64 = @as(f64, @floatFromInt(chunk_z *% 16 +% 8));
    var drift_h: f32 = 0.0;
    var drift_v: f32 = 0.0;
    var tunnel_rand = java.Random.init(self.base.rand.nextLong());

    if (length <= 0) {
        const max_len = self.base.range *% 16 -% 16;
        length = max_len -% tunnel_rand.nextIntBound(@divTrunc(max_len, 4));
    }

    var is_main_tunnel = false;
    if (start == -1) {
        start = @divTrunc(length, 2);
        is_main_tunnel = true;
    }

    const branch_point = tunnel_rand.nextIntBound(@divTrunc(length, 2)) +% @divTrunc(length, 4);

    const is_wavy = tunnel_rand.nextIntBound(6) == 0;
    while (start < length) : (start +%= 1) {
        const radius: f64 = @as(f64, 1.5) + @as(f64, @as(f32, MathHelper.sin(@as(f32, @floatFromInt(start)) * @as(f32, @as(f32, std.math.pi)) / @as(f32, @floatFromInt(length))) * width * @as(f32, 1.0)));
        const height: f64 = radius * width_scale;
        const cos_pitch: f32 = MathHelper.cos(pitch);
        const sin_pitch: f32 = MathHelper.sin(pitch);
        x += @as(f64, @as(f32, MathHelper.cos(angle) * cos_pitch));
        y += @as(f64, @as(f32, sin_pitch));
        z += @as(f64, @as(f32, MathHelper.sin(angle) * cos_pitch));

        if (is_wavy) {
            pitch *= @as(f32, 0.92);
        } else {
            pitch *= @as(f32, 0.7);
        }

        pitch += drift_v * @as(f32, 0.1);
        angle += drift_h * @as(f32, 0.1);
        drift_v *= @as(f32, 0.9);
        drift_h *= @as(f32, 12.0) / @as(f32, 16.0);
        drift_v += (tunnel_rand.nextFloat() - tunnel_rand.nextFloat()) * tunnel_rand.nextFloat() * @as(f32, 2.0);
        drift_h += (tunnel_rand.nextFloat() - tunnel_rand.nextFloat()) * tunnel_rand.nextFloat() * @as(f32, 4.0);

        if (!is_main_tunnel and start == branch_point and width > @as(f32, 1.0)) {
            self.carveTunnel(chunk_x, chunk_z, blocks, x, y, z, tunnel_rand.nextFloat() * @as(f32, 0.5) + @as(f32, 0.5), angle - @as(f32, @as(f32, std.math.pi)) * @as(f32, 0.5), pitch / @as(f32, 3.0), start, length, @as(f64, 1.0));
            self.carveTunnel(chunk_x, chunk_z, blocks, x, y, z, tunnel_rand.nextFloat() * @as(f32, 0.5) + @as(f32, 0.5), angle + @as(f32, @as(f32, std.math.pi)) * @as(f32, 0.5), pitch / @as(f32, 3.0), start, length, @as(f64, 1.0));
            return;
        }

        if (is_main_tunnel or tunnel_rand.nextIntBound(4) != 0) {
            const dx: f64 = x - center_x;
            const dz: f64 = z - center_z;
            const dist_sq: f64 = @as(f64, @floatFromInt(length -% start));
            const reach: f64 = @as(f64, width + @as(f32, 2.0) + @as(f32, 16.0));
            if (dx * dx + dz * dz - dist_sq * dist_sq > reach * reach) {
                return;
            }

            if (x >= center_x - @as(f64, 16.0) - radius * @as(f64, 2.0) and
                z >= center_z - @as(f64, 16.0) - radius * @as(f64, 2.0) and
                x <= center_x + @as(f64, 16.0) + radius * @as(f64, 2.0) and
                z <= center_z + @as(f64, 16.0) + radius * @as(f64, 2.0))
            {
                const min_bx = MathHelper.floorDouble(x - radius) - chunk_x * 16 - 1;
                const max_bx = MathHelper.floorDouble(x + radius) - chunk_x * 16 + 1;
                const min_by = MathHelper.floorDouble(y - height) - 1;
                const max_by = MathHelper.floorDouble(y + height) + 1;
                const min_bz = MathHelper.floorDouble(z - radius) - chunk_z * 16 - 1;
                const max_bz = MathHelper.floorDouble(z + radius) - chunk_z * 16 + 1;

                var bx0 = min_bx;
                var bx1 = max_bx;
                var bz0 = min_bz;
                var bz1 = max_bz;
                var by0 = min_by;
                var by1 = max_by;

                if (bx0 < 0) bx0 = 0;
                if (bx1 > 16) bx1 = 16;
                if (by0 < 1) by0 = 1;
                if (by1 > 120) by1 = 120;
                if (bz0 < 0) bz0 = 0;
                if (bz1 > 16) bz1 = 16;

                var found_water = false;

                var bx: i32 = bx0;
                while (!found_water and bx < bx1) : (bx +%= 1) {
                    var bz: i32 = bz0;
                    while (!found_water and bz < bz1) : (bz +%= 1) {
                        var by: i32 = by1 + 1;
                        while (!found_water and by >= by0 - 1) : (by -%= 1) {
                            const idx = (bx *% 16 +% bz) *% 128 +% by;
                            if (by >= 0 and by < 128) {
                                const block_id = blocks[@intCast(idx)];
                                if (block_id == Blocks.id.waterMoving or block_id == Blocks.id.waterStill) {
                                    found_water = true;
                                }

                                if (by != by0 - 1 and bx != bx0 and bx != bx1 - 1 and bz != bz0 and bz != bz1 - 1) {
                                    by = by0;
                                }
                            }
                        }
                    }
                }

                if (!found_water) {
                    bx = bx0;
                    while (bx < bx1) : (bx +%= 1) {
                        const norm_x: f64 = (@as(f64, @floatFromInt(bx +% chunk_x *% 16)) + @as(f64, 0.5) - x) / radius;

                        var bz: i32 = bz0;
                        while (bz < bz1) : (bz +%= 1) {
                            const norm_z: f64 = (@as(f64, @floatFromInt(bz +% chunk_z *% 16)) + @as(f64, 0.5) - z) / radius;
                            var idx: i32 = (bx *% 16 +% bz) *% 128 +% by1;
                            var replaced_grass = false;
                            if (norm_x * norm_x + norm_z * norm_z < @as(f64, 1.0)) {
                                var by2: i32 = by1 - 1;
                                while (by2 >= by0) : (by2 -%= 1) {
                                    const norm_y: f64 = (@as(f64, @floatFromInt(by2)) + @as(f64, 0.5) - y) / height;
                                    if (norm_y > @as(f64, -0.7) and norm_x * norm_x + norm_y * norm_y + norm_z * norm_z < @as(f64, 1.0)) {
                                        const block_id = blocks[@intCast(idx)];
                                        if (block_id == Blocks.id.grass) {
                                            replaced_grass = true;
                                        }

                                        if (block_id == Blocks.id.stone or block_id == Blocks.id.dirt or block_id == Blocks.id.grass) {
                                            if (by2 < 10) {
                                                blocks[@intCast(idx)] = @intCast(Blocks.id.lavaMoving);
                                            } else {
                                                blocks[@intCast(idx)] = 0;
                                                if (replaced_grass and blocks[@intCast(idx - 1)] == Blocks.id.dirt) {
                                                    blocks[@intCast(idx - 1)] = @intCast(Blocks.id.grass);
                                                }
                                            }
                                        }
                                    }

                                    idx -%= 1;
                                }
                            }
                        }
                    }

                    if (is_main_tunnel) {
                        break;
                    }
                }
            }
        }
    }
}
