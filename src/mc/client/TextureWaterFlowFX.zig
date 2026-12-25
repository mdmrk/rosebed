const std = @import("std");

const java = @import("java");

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const TextureFX = @import("TextureFX.zig");

const int = java.int;

const TextureWaterFlowFX = @This();

pub const Base = TextureFX;

base: TextureFX,
field_1138_g: [256]f32 = @splat(0),
field_1137_h: [256]f32 = @splat(0),
field_1136_i: [256]f32 = @splat(0),
field_1135_j: [256]f32 = @splat(0),
field_1134_k: i32 = 0,

/// java: TextureWaterFlowFX.<init>()V
pub fn init() TextureWaterFlowFX {
    var base: TextureFX = .init(Block.blocksList[Blocks.id.waterMoving].?.block_index_in_texture +% 1);
    base.kind = .TextureWaterFlowFX;
    base.tile_size = 2;
    return .{ .base = base };
}

/// java: TextureWaterFlowFX.onTick()V
pub fn onTick(self: *TextureWaterFlowFX) void {
    self.field_1134_k +%= 1;

    var var1: i32 = 0;
    while (var1 < 16) : (var1 += 1) {
        var var2: i32 = 0;
        while (var2 < 16) : (var2 += 1) {
            var var3: f32 = 0.0;

            var var4 = var2 - 2;
            while (var4 <= var2) : (var4 += 1) {
                const var5 = var1 & 15;
                const var6 = var4 & 15;
                var3 += self.field_1138_g[at(var5, var6)];
            }

            self.field_1137_h[at(var1, var2)] = var3 / 3.2 + self.field_1136_i[at(var1, var2)] * 0.8;
        }
    }

    var1 = 0;
    while (var1 < 16) : (var1 += 1) {
        var var2: i32 = 0;
        while (var2 < 16) : (var2 += 1) {
            const n = at(var1, var2);
            self.field_1136_i[n] += self.field_1135_j[n] * 0.05;
            if (self.field_1136_i[n] < 0.0) {
                self.field_1136_i[n] = 0.0;
            }

            self.field_1135_j[n] -= 0.3;
            if (java.Math.random() < 0.2) {
                self.field_1135_j[n] = 0.5;
            }
        }
    }

    std.mem.swap([256]f32, &self.field_1137_h, &self.field_1138_g);

    var var2: i32 = 0;
    while (var2 < 256) : (var2 += 1) {
        var var3 = self.field_1138_g[@intCast((var2 -% self.field_1134_k *% 16) & 255)];
        if (var3 > 1.0) {
            var3 = 1.0;
        }

        if (var3 < 0.0) {
            var3 = 0.0;
        }

        const var13 = var3 * var3;
        var var5 = int.f2i(32.0 + var13 * 32.0);
        var var6 = int.f2i(50.0 + var13 * 64.0);
        var var7: i32 = 255;
        const var8 = int.f2i(146.0 + var13 * 50.0);
        if (self.base.anaglyph_enabled) {
            var5, var6, var7 = TextureFX.anaglyph(var5, var6, var7);
        }

        self.base.setPixel(var2, var5, var6, var7, var8);
    }
}

fn at(x: i32, y: i32) usize {
    return @intCast(x + y * 16);
}
