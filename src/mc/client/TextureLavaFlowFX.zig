const std = @import("std");

const java = @import("java");

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const MathHelper = @import("../util/MathHelper.zig");
const TextureFX = @import("TextureFX.zig");

const int = java.int;

const TextureLavaFlowFX = @This();

pub const Base = TextureFX;

base: TextureFX,
field_1143_g: [256]f32 = @splat(0),
field_1142_h: [256]f32 = @splat(0),
field_1141_i: [256]f32 = @splat(0),
field_1140_j: [256]f32 = @splat(0),
field_1139_k: i32 = 0,

/// java: TextureLavaFlowFX.<init>()V
pub fn init() TextureLavaFlowFX {
    var base: TextureFX = .init(Block.blocksList[Blocks.id.lavaMoving].?.block_index_in_texture +% 1);
    base.kind = .TextureLavaFlowFX;
    base.tile_size = 2;
    return .{ .base = base };
}

/// java: TextureLavaFlowFX.onTick()V
pub fn onTick(self: *TextureLavaFlowFX) void {
    self.field_1139_k +%= 1;

    var var1: i32 = 0;
    while (var1 < 16) : (var1 += 1) {
        var var2: i32 = 0;
        while (var2 < 16) : (var2 += 1) {
            var var3: f32 = 0.0;
            const var4 = int.f2i(MathHelper.sin(@as(f32, @floatFromInt(var2)) * @as(f32, std.math.pi) * 2.0 / 16.0) * 1.2);
            const var5 = int.f2i(MathHelper.sin(@as(f32, @floatFromInt(var1)) * @as(f32, std.math.pi) * 2.0 / 16.0) * 1.2);

            var var6 = var1 - 1;
            while (var6 <= var1 + 1) : (var6 += 1) {
                var var7 = var2 - 1;
                while (var7 <= var2 + 1) : (var7 += 1) {
                    const var8 = (var6 +% var4) & 15;
                    const var9 = (var7 +% var5) & 15;
                    var3 += self.field_1143_g[at(var8, var9)];
                }
            }

            const n = at(var1, var2);
            self.field_1142_h[n] = var3 / 10.0 + (self.field_1141_i[at(var1 & 15, var2 & 15)] + self.field_1141_i[at((var1 + 1) & 15, var2 & 15)] + self.field_1141_i[at((var1 + 1) & 15, (var2 + 1) & 15)] + self.field_1141_i[at(var1 & 15, (var2 + 1) & 15)]) / 4.0 * 0.8;
            self.field_1141_i[n] += self.field_1140_j[n] * 0.01;
            if (self.field_1141_i[n] < 0.0) {
                self.field_1141_i[n] = 0.0;
            }

            self.field_1140_j[n] -= 0.06;
            if (java.Math.random() < 0.005) {
                self.field_1140_j[n] = 1.5;
            }
        }
    }

    std.mem.swap([256]f32, &self.field_1142_h, &self.field_1143_g);

    var var2: i32 = 0;
    while (var2 < 256) : (var2 += 1) {
        var var3 = self.field_1143_g[@intCast((var2 -% int.idiv(self.field_1139_k, 3) *% 16) & 255)] * 2.0;
        if (var3 > 1.0) {
            var3 = 1.0;
        }

        if (var3 < 0.0) {
            var3 = 0.0;
        }

        var var5 = int.f2i(var3 * 100.0 + 155.0);
        var var6 = int.f2i(var3 * var3 * 255.0);
        var var7 = int.f2i(var3 * var3 * var3 * var3 * 128.0);
        if (self.base.anaglyph_enabled) {
            var5, var6, var7 = TextureFX.anaglyph(var5, var6, var7);
        }

        self.base.setPixel(var2, var5, var6, var7, -1);
    }
}

fn at(x: i32, y: i32) usize {
    return @intCast(x + y * 16);
}
