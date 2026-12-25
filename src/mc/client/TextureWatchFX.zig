const std = @import("std");

const java = @import("java");

const Item = @import("../item/Item.zig");
const Items = @import("../item/Items.zig");
const Minecraft = @import("Minecraft.zig");
const TextureCompassFX = @import("TextureCompassFX.zig");
const TextureFX = @import("TextureFX.zig");

const int = java.int;

const TextureWatchFX = @This();

pub const Base = TextureFX;

base: TextureFX,
mc: *Minecraft,
watch_icon_image_data: [256]i32 = @splat(0),
dial_image_data: [256]i32 = @splat(0),
field_4222_j: f64 = 0,
field_4221_k: f64 = 0,

/// java: TextureWatchFX.<init>(LMinecraft;)V
pub fn init(gpa: std.mem.Allocator, mc: *Minecraft) std.mem.Allocator.Error!TextureWatchFX {
    // TODO(port: Item) Item.<clinit> makes the clock with setIconCoord(6, 4)
    const icon = if (Item.itemsList[Items.id.pocketSundial]) |item| item.getIconFromDamage(0) else 4 * 16 + 6;
    var base: TextureFX = .init(icon);
    base.kind = .TextureWatchFX;
    var self: TextureWatchFX = .{ .base = base, .mc = mc };
    self.base.tile_image = 1;

    self.load(gpa) catch |err| switch (err) {
        error.IOException => std.log.warn("{s}", .{@errorName(err)}),
        error.OutOfMemory => return error.OutOfMemory,
    };
    return self;
}

// The body of the constructor's `try`.
fn load(self: *TextureWatchFX, gpa: std.mem.Allocator) error{ IOException, OutOfMemory }!void {
    const var3 = int.irem(self.base.icon_index, 16) *% 16;
    const var4 = int.idiv(self.base.icon_index, 16) *% 16;
    try TextureCompassFX.readIcon(gpa, "/gui/items.png", var3, var4, &self.watch_icon_image_data);
    try TextureCompassFX.readIcon(gpa, "/misc/dial.png", 0, 0, &self.dial_image_data);
}

/// java: TextureWatchFX.onTick()V
pub fn onTick(self: *TextureWatchFX) void {
    var var1: f64 = 0.0;
    if (self.mc.the_world != null and self.mc.the_player != null) {
        const world = self.mc.the_world.?;
        const var3 = world.getCelestialAngle(1.0);
        var1 = -var3 * @as(f32, std.math.pi) * 2.0;
        if (world.worldProvider().is_nether) {
            var1 = java.Math.random() * @as(f64, @as(f32, std.math.pi)) * 2.0;
        }
    }

    var var22 = var1 - self.field_4222_j;
    while (var22 < -std.math.pi) : (var22 += std.math.pi * 2.0) {}

    while (var22 >= std.math.pi) {
        var22 -= std.math.pi * 2.0;
    }

    if (var22 < -1.0) {
        var22 = -1.0;
    }

    if (var22 > 1.0) {
        var22 = 1.0;
    }

    self.field_4221_k += var22 * 0.1;
    self.field_4221_k *= 0.8;
    self.field_4222_j += self.field_4221_k;
    const var5 = java.Math.sin(self.field_4222_j);
    const var7 = java.Math.cos(self.field_4222_j);

    var var9: i32 = 0;
    while (var9 < 256) : (var9 += 1) {
        const pixel = self.watch_icon_image_data[@intCast(var9)];
        var var10 = (pixel >> 24) & 255;
        var var11 = (pixel >> 16) & 255;
        var var12 = (pixel >> 8) & 255;
        var var13 = pixel & 255;
        if (var11 == var13 and var12 == 0 and var13 > 0) {
            const var14 = -(@as(f64, @floatFromInt(int.irem(var9, 16))) / 15.0 - 0.5);
            const var16 = @as(f64, @floatFromInt(int.idiv(var9, 16))) / 15.0 - 0.5;
            const var18 = var11;
            const var19 = int.d2i((var14 * var7 + var16 * var5 + 0.5) * 16.0);
            const var20 = int.d2i((var16 * var7 - var14 * var5 + 0.5) * 16.0);
            const var21 = (var19 & 15) + (var20 & 15) * 16;
            const dial = self.dial_image_data[@intCast(var21)];
            var10 = (dial >> 24) & 255;
            var11 = int.idiv(((dial >> 16) & 255) *% var11, 255);
            var12 = int.idiv(((dial >> 8) & 255) *% var18, 255);
            var13 = int.idiv((dial & 255) *% var18, 255);
        }

        if (self.base.anaglyph_enabled) {
            var11, var12, var13 = TextureFX.anaglyph(var11, var12, var13);
        }

        self.base.setPixel(var9, var11, var12, var13, var10);
    }
}
