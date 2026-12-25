const std = @import("std");

const java = @import("java");

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const MathHelper = @import("../util/MathHelper.zig");
const TextureFX = @import("TextureFX.zig");

const int = java.int;
const pi: f32 = std.math.pi;

const TexturePortalFX = @This();

pub const Base = TextureFX;

base: TextureFX,
portal_tick_counter: i32 = 0,
portal_texture_data: [32][1024]u8 = @splat(@splat(0)),

/// java: TexturePortalFX.<init>()V
pub fn init() TexturePortalFX {
    var base: TextureFX = .init(Block.blocksList[Blocks.id.portal].?.block_index_in_texture);
    base.kind = .TexturePortalFX;
    var self: TexturePortalFX = .{ .base = base };
    var var1: java.Random = .init(100);

    for (0..32) |var2| {
        for (0..16) |var3| {
            for (0..16) |var4| {
                var var5: f32 = 0.0;

                var var6: i32 = 0;
                while (var6 < 2) : (var6 += 1) {
                    const var7: f32 = @floatFromInt(var6 * 8);
                    const var8: f32 = @floatFromInt(var6 * 8);
                    var var9 = (@as(f32, @floatFromInt(var3)) - var7) / 16.0 * 2.0;
                    var var10 = (@as(f32, @floatFromInt(var4)) - var8) / 16.0 * 2.0;
                    if (var9 < -1.0) {
                        var9 += 2.0;
                    }

                    if (var9 >= 1.0) {
                        var9 -= 2.0;
                    }

                    if (var10 < -1.0) {
                        var10 += 2.0;
                    }

                    if (var10 >= 1.0) {
                        var10 -= 2.0;
                    }

                    const var11 = var9 * var9 + var10 * var10;
                    var var12 = @as(f32, @floatCast(java.Math.atan2(var10, var9))) + (@as(f32, @floatFromInt(var2)) / 32.0 * pi * 2.0 - var11 * 10.0 + @as(f32, @floatFromInt(var6 * 2))) * @as(f32, @floatFromInt(var6 * 2 - 1));
                    var12 = (MathHelper.sin(var12) + 1.0) / 2.0;
                    var12 /= var11 + 1.0;
                    var5 += var12 * 0.5;
                }

                var5 += var1.nextFloat() * 0.1;
                const blue = int.f2i(var5 * 100.0 + 155.0);
                const var13 = int.f2i(var5 * var5 * 200.0 + 55.0);
                const var14 = int.f2i(var5 * var5 * var5 * var5 * 255.0);
                const var15 = int.f2i(var5 * 100.0 + 155.0);
                const var16 = var4 * 16 + var3;
                for (self.portal_texture_data[var2][var16 * 4 ..][0..4], [4]i32{ var13, var14, blue, var15 }) |*byte, value| byte.* = @bitCast(int.i2b(value));
            }
        }
    }

    return self;
}

/// java: TexturePortalFX.onTick()V
pub fn onTick(self: *TexturePortalFX) void {
    self.portal_tick_counter +%= 1;
    const var1 = &self.portal_texture_data[@intCast(self.portal_tick_counter & 31)];

    var var2: usize = 0;
    while (var2 < 256) : (var2 += 1) {
        var var3: i32 = var1[var2 * 4 + 0];
        var var4: i32 = var1[var2 * 4 + 1];
        var var5: i32 = var1[var2 * 4 + 2];
        const var6: i32 = var1[var2 * 4 + 3];
        if (self.base.anaglyph_enabled) {
            var3, var4, var5 = TextureFX.anaglyph(var3, var4, var5);
        }

        self.base.setPixel(@intCast(var2), var3, var4, var5, var6);
    }
}
