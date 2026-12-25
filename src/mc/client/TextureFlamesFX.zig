const std = @import("std");

const java = @import("java");

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const TextureFX = @import("TextureFX.zig");

const int = java.int;

const TextureFlamesFX = @This();

pub const Base = TextureFX;

base: TextureFX,
field_1133_g: [320]f32 = @splat(0),
field_1132_h: [320]f32 = @splat(0),

/// java: TextureFlamesFX.<init>(I)V
pub fn init(var1: i32) TextureFlamesFX {
    var base: TextureFX = .init(Block.blocksList[Blocks.id.fire].?.block_index_in_texture +% var1 *% 16);
    base.kind = .TextureFlamesFX;
    return .{ .base = base };
}

/// java: TextureFlamesFX.onTick()V
pub fn onTick(self: *TextureFlamesFX) void {
    var var1: i32 = 0;
    while (var1 < 16) : (var1 += 1) {
        var var2: i32 = 0;
        while (var2 < 20) : (var2 += 1) {
            var var3: i32 = 18;
            var var4 = self.field_1133_g[at(var1, int.irem(var2 + 1, 20))] * @as(f32, @floatFromInt(var3));

            var var5 = var1 - 1;
            while (var5 <= var1 + 1) : (var5 += 1) {
                var var6 = var2;
                while (var6 <= var2 + 1) : (var6 += 1) {
                    if (var5 >= 0 and var6 >= 0 and var5 < 16 and var6 < 20) {
                        var4 += self.field_1133_g[at(var5, var6)];
                    }

                    var3 += 1;
                }
            }

            self.field_1132_h[at(var1, var2)] = var4 / (@as(f32, @floatFromInt(var3)) * 1.06);
            if (var2 >= 19) {
                const a = java.Math.random();
                const b = java.Math.random();
                const c = java.Math.random();
                const d = java.Math.random();
                self.field_1132_h[at(var1, var2)] = @floatCast(a * b * c * 4.0 + d * @as(f64, @as(f32, 0.1)) + @as(f64, @as(f32, 0.2)));
            }
        }
    }

    std.mem.swap([320]f32, &self.field_1132_h, &self.field_1133_g);

    var var2: i32 = 0;
    while (var2 < 256) : (var2 += 1) {
        var var13 = self.field_1133_g[@intCast(var2)] * 1.8;
        if (var13 > 1.0) {
            var13 = 1.0;
        }

        if (var13 < 0.0) {
            var13 = 0.0;
        }

        var var5 = int.f2i(var13 * 155.0 + 100.0);
        var var6 = int.f2i(var13 * var13 * 255.0);
        var var7 = int.f2i(var13 * var13 * var13 * var13 * var13 * var13 * var13 * var13 * var13 * var13 * 255.0);
        var var8: i32 = 255;
        if (var13 < 0.5) {
            var8 = 0;
        }

        if (self.base.anaglyph_enabled) {
            var5, var6, var7 = TextureFX.anaglyph(var5, var6, var7);
        }

        self.base.setPixel(var2, var5, var6, var7, var8);
    }
}

fn at(x: i32, y: i32) usize {
    return @intCast(x + y * 16);
}
