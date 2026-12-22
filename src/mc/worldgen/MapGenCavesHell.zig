const java = @import("java");
const std = @import("std");

const Blocks = @import("../block/Blocks.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const MapGenBase = @import("MapGenBase.zig");

const MapGenCavesHell = @This();

pub const Base = MapGenBase;

base: MapGenBase,

/// java: MapGenCavesHell.<init>()V
pub fn init(self: *MapGenCavesHell) void {
    self.base.init();
    self.base.kind = .caves_hell;
}

/// java: MapGenCavesHell.func_4129_a(II[BDDD)V
fn carveRoom(self: *MapGenCavesHell, chunk_x: i32, chunk_z: i32, blocks: []i8, x: f64, y: f64, z: f64) void {
    self.carveTunnel(chunk_x, chunk_z, blocks, x, y, z, @as(f32, 1.0) + self.base.rand.nextFloat() * @as(f32, 6.0), 0.0, 0.0, -1, -1, 0.5);
}

/// java: MapGenCavesHell.func_4128_a(II[BDDDFFFIID)V
fn carveTunnel(self: *MapGenCavesHell, chunk_x: i32, chunk_z: i32, blocks: []i8, x_in: f64, y_in: f64, z_in: f64, width: f32, angle_in: f32, pitch_in: f32, start_in: i32, length_in: i32, width_scale: f64) void {
    var x = x_in;
    var y = y_in;
    var z = z_in;
    var angle = angle_in;
    var pitch = pitch_in;
    var start = start_in;
    var length = length_in;

    const center_x: f64 = @floatFromInt(chunk_x *% 16 +% 8);
    const center_z: f64 = @floatFromInt(chunk_z *% 16 +% 8);
    var angle_drift: f32 = 0.0;
    var pitch_drift: f32 = 0.0;
    var rand = java.Random.init(self.base.rand.nextLong());
    if (length <= 0) {
        const max_length = self.base.range *% 16 -% 16;
        length = max_length -% rand.nextIntBound(java.int.idiv(max_length, 4));
    }

    var is_main_tunnel = false;
    if (start == -1) {
        start = java.int.idiv(length, 2);
        is_main_tunnel = true;
    }

    const branch_point = rand.nextIntBound(java.int.idiv(length, 2)) +% java.int.idiv(length, 4);

    const is_steep = rand.nextIntBound(6) == 0;
    while (start < length) : (start +%= 1) {
        const radius: f64 = @as(f64, 1.5) + @as(f64, MathHelper.sin(@as(f32, @floatFromInt(start)) * @as(f32, std.math.pi) / @as(f32, @floatFromInt(length))) * width * @as(f32, 1.0));
        const height: f64 = radius * width_scale;
        const cos_pitch = MathHelper.cos(pitch);
        const sin_pitch = MathHelper.sin(pitch);
        x += @as(f64, MathHelper.cos(angle) * cos_pitch);
        y += @as(f64, sin_pitch);
        z += @as(f64, MathHelper.sin(angle) * cos_pitch);
        if (is_steep) {
            pitch *= 0.92;
        } else {
            pitch *= 0.7;
        }

        pitch += pitch_drift * @as(f32, 0.1);
        angle += angle_drift * @as(f32, 0.1);
        pitch_drift *= 0.9;
        angle_drift *= @as(f32, 12.0) / @as(f32, 16.0);
        pitch_drift += (rand.nextFloat() - rand.nextFloat()) * rand.nextFloat() * @as(f32, 2.0);
        angle_drift += (rand.nextFloat() - rand.nextFloat()) * rand.nextFloat() * @as(f32, 4.0);
        if (!is_main_tunnel and start == branch_point and width > 1.0) {
            self.carveTunnel(chunk_x, chunk_z, blocks, x, y, z, rand.nextFloat() * @as(f32, 0.5) + @as(f32, 0.5), angle - @as(f32, std.math.pi) * @as(f32, 0.5), pitch / @as(f32, 3.0), start, length, 1.0);
            self.carveTunnel(chunk_x, chunk_z, blocks, x, y, z, rand.nextFloat() * @as(f32, 0.5) + @as(f32, 0.5), angle + @as(f32, std.math.pi) * @as(f32, 0.5), pitch / @as(f32, 3.0), start, length, 1.0);
            return;
        }

        if (is_main_tunnel or rand.nextIntBound(4) != 0) {
            const from_center_x = x - center_x;
            const from_center_z = z - center_z;
            const remaining: f64 = @floatFromInt(length -% start);
            const reach: f64 = width + @as(f32, 2.0) + @as(f32, 16.0);
            if (from_center_x * from_center_x + from_center_z * from_center_z - remaining * remaining > reach * reach) {
                return;
            }

            if (!(x < center_x - 16.0 - radius * 2.0) and !(z < center_z - 16.0 - radius * 2.0) and !(x > center_x + 16.0 + radius * 2.0) and !(z > center_z + 16.0 + radius * 2.0)) {
                var x0 = MathHelper.floorDouble(x - radius) -% chunk_x *% 16 -% 1;
                var x1 = MathHelper.floorDouble(x + radius) -% chunk_x *% 16 +% 1;
                var y0 = MathHelper.floorDouble(y - height) -% 1;
                var y1 = MathHelper.floorDouble(y + height) +% 1;
                var z0 = MathHelper.floorDouble(z - radius) -% chunk_z *% 16 -% 1;
                var z1 = MathHelper.floorDouble(z + radius) -% chunk_z *% 16 +% 1;
                if (x0 < 0) {
                    x0 = 0;
                }

                if (x1 > 16) {
                    x1 = 16;
                }

                if (y0 < 1) {
                    y0 = 1;
                }

                if (y1 > 120) {
                    y1 = 120;
                }

                if (z0 < 0) {
                    z0 = 0;
                }

                if (z1 > 16) {
                    z1 = 16;
                }

                var found_lava = false;

                var bx = x0;
                while (!found_lava and bx < x1) : (bx += 1) {
                    var bz = z0;
                    while (!found_lava and bz < z1) : (bz += 1) {
                        var by = y1 +% 1;
                        while (!found_lava and by >= y0 -% 1) : (by -%= 1) {
                            const index = (bx *% 16 +% bz) *% 128 +% by;
                            if (by >= 0 and by < 128) {
                                if (blocks[@intCast(index)] == Blocks.id.lavaMoving or blocks[@intCast(index)] == Blocks.id.lavaStill) {
                                    found_lava = true;
                                }

                                if (by != y0 -% 1 and bx != x0 and bx != x1 -% 1 and bz != z0 and bz != z1 -% 1) {
                                    by = y0;
                                }
                            }
                        }
                    }
                }

                if (!found_lava) {
                    bx = x0;
                    while (bx < x1) : (bx += 1) {
                        const norm_x = (@as(f64, @floatFromInt(bx +% chunk_x *% 16)) + 0.5 - x) / radius;

                        var bz = z0;
                        while (bz < z1) : (bz += 1) {
                            const norm_z = (@as(f64, @floatFromInt(bz +% chunk_z *% 16)) + 0.5 - z) / radius;
                            var index = (bx *% 16 +% bz) *% 128 +% y1;

                            var by = y1 -% 1;
                            while (by >= y0) : (by -%= 1) {
                                const norm_y = (@as(f64, @floatFromInt(by)) + 0.5 - y) / height;
                                if (norm_y > -0.7 and norm_x * norm_x + norm_y * norm_y + norm_z * norm_z < 1.0) {
                                    const block_id = blocks[@intCast(index)];
                                    if (block_id == Blocks.id.netherrack or block_id == Blocks.id.dirt or block_id == Blocks.id.grass) {
                                        blocks[@intCast(index)] = 0;
                                    }
                                }

                                index -%= 1;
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

/// java: MapGenCavesHell.func_868_a(LWorld;IIII[B)V
pub fn recursiveGenerate(self: *MapGenCavesHell, _: *World, x: i32, z: i32, chunk_x: i32, chunk_z: i32, blocks: []i8) void {
    var count = self.base.rand.nextIntBound(self.base.rand.nextIntBound(self.base.rand.nextIntBound(10) +% 1) +% 1);
    if (self.base.rand.nextIntBound(5) != 0) {
        count = 0;
    }

    var i: i32 = 0;
    while (i < count) : (i += 1) {
        const start_x: f64 = @floatFromInt(x *% 16 +% self.base.rand.nextIntBound(16));
        const start_y: f64 = @floatFromInt(self.base.rand.nextIntBound(128));
        const start_z: f64 = @floatFromInt(z *% 16 +% self.base.rand.nextIntBound(16));
        var tunnels: i32 = 1;
        if (self.base.rand.nextIntBound(4) == 0) {
            self.carveRoom(chunk_x, chunk_z, blocks, start_x, start_y, start_z);
            tunnels +%= self.base.rand.nextIntBound(4);
        }

        var j: i32 = 0;
        while (j < tunnels) : (j += 1) {
            const angle = self.base.rand.nextFloat() * @as(f32, std.math.pi) * @as(f32, 2.0);
            const pitch = (self.base.rand.nextFloat() - @as(f32, 0.5)) * @as(f32, 2.0) / @as(f32, 8.0);
            const width = self.base.rand.nextFloat() * @as(f32, 2.0) + self.base.rand.nextFloat();
            self.carveTunnel(chunk_x, chunk_z, blocks, start_x, start_y, start_z, width * @as(f32, 2.0), angle, pitch, 0, 0, 0.5);
        }
    }
}
