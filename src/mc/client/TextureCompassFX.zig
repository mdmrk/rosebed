const std = @import("std");

const java = @import("java");

const Entity = @import("../entity/Entity.zig");
const Item = @import("../item/Item.zig");
const Items = @import("../item/Items.zig");
const Minecraft = @import("Minecraft.zig");
const TextureFX = @import("TextureFX.zig");
const TexturePackBase = @import("TexturePackBase.zig");

const int = java.int;

const TextureCompassFX = @This();

pub const Base = TextureFX;

base: TextureFX,
mc: *Minecraft,
compass_icon_image_data: [256]i32 = @splat(0),
field_4229_i: f64 = 0,
field_4228_j: f64 = 0,

/// java: TextureCompassFX.<init>(LMinecraft;)V
pub fn init(gpa: std.mem.Allocator, mc: *Minecraft) std.mem.Allocator.Error!TextureCompassFX {
    const icon = if (Item.itemsList[Items.id.compass]) |item| item.getIconFromDamage(0) else 3 * 16 + 6;
    var base: TextureFX = .init(icon);
    base.kind = .TextureCompassFX;
    var self: TextureCompassFX = .{ .base = base, .mc = mc };
    self.base.tile_image = 1;

    const var3 = int.irem(self.base.icon_index, 16) *% 16;
    const var4 = int.idiv(self.base.icon_index, 16) *% 16;
    readIcon(gpa, "/gui/items.png", var3, var4, &self.compass_icon_image_data) catch |err| switch (err) {
        error.IOException => std.log.warn("{s}", .{@errorName(err)}),
        error.OutOfMemory => return error.OutOfMemory,
    };
    return self;
}

// `ImageIO.read(Minecraft.class.getResource(path)).getRGB(x, y, 16, 16, out, 0, 16)`: the jar
// itself, never the texture pack.
pub fn readIcon(gpa: std.mem.Allocator, path: []const u8, x: i32, y: i32, out: *[256]i32) error{ IOException, OutOfMemory }!void {
    const image = java.ImageIO.read(gpa, TexturePackBase.resource(path).?) catch |err| return switch (err) {
        error.OutOfMemory => error.OutOfMemory,
        else => error.IOException,
    };
    defer image.deinit(gpa);
    for (0..16) |row| {
        const start: usize = @intCast((y + @as(i32, @intCast(row))) * image.width + x);
        @memcpy(out[row * 16 ..][0..16], image.rgb[start..][0..16]);
    }
}

/// java: TextureCompassFX.onTick()V
pub fn onTick(self: *TextureCompassFX) void {
    for (0..256) |var1| {
        const pixel = self.compass_icon_image_data[var1];
        const var2 = (pixel >> 24) & 255;
        var var3 = (pixel >> 16) & 255;
        var var4 = (pixel >> 8) & 255;
        var var5 = pixel & 255;
        if (self.base.anaglyph_enabled) {
            var3, var4, var5 = TextureFX.anaglyph(var3, var4, var5);
        }

        self.base.setPixel(@intCast(var1), var3, var4, var5, var2);
    }

    var var20: f64 = 0.0;
    if (self.mc.the_world != null and self.mc.the_player != null) {
        const world = self.mc.the_world.?;
        const player = java.oop.cast(Entity, self.mc.the_player.?);
        const var21 = world.getSpawnPoint();
        const var23 = @as(f64, @floatFromInt(var21.x)) - player.pos_x;
        const var25 = @as(f64, @floatFromInt(var21.z)) - player.pos_z;
        var20 = @as(f64, player.rotation_yaw - 90.0) * std.math.pi / 180.0 - java.Math.atan2(var25, var23);
        if (world.worldProvider().is_nether) {
            var20 = java.Math.random() * @as(f64, @as(f32, std.math.pi)) * 2.0;
        }
    }

    var var22 = var20 - self.field_4229_i;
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

    self.field_4228_j += var22 * 0.1;
    self.field_4228_j *= 0.8;
    self.field_4229_i += self.field_4228_j;
    const var24 = java.Math.sin(self.field_4229_i);
    const var26 = java.Math.cos(self.field_4229_i);

    var var9: i32 = -4;
    while (var9 <= 4) : (var9 += 1) {
        const n: f64 = @floatFromInt(var9);
        const var10 = int.d2i(8.5 + var26 * n * 0.3);
        const var11 = int.d2i(7.5 - var24 * n * 0.3 * 0.5);
        const var12 = var11 *% 16 +% var10;
        var var13: i32 = 100;
        var var14: i32 = 100;
        var var15: i32 = 100;
        const var16: i32 = 255;
        if (self.base.anaglyph_enabled) {
            var13, var14, var15 = TextureFX.anaglyph(var13, var14, var15);
        }

        self.base.setPixel(var12, var13, var14, var15, var16);
    }

    var9 = -8;
    while (var9 <= 16) : (var9 += 1) {
        const n: f64 = @floatFromInt(var9);
        const var10 = int.d2i(8.5 + var24 * n * 0.3);
        const var11 = int.d2i(7.5 + var26 * n * 0.3 * 0.5);
        const var12 = var11 *% 16 +% var10;
        var var13: i32 = if (var9 >= 0) 255 else 100;
        var var14: i32 = if (var9 >= 0) 20 else 100;
        var var15: i32 = if (var9 >= 0) 20 else 100;
        const var16: i32 = 255;
        if (self.base.anaglyph_enabled) {
            var13, var14, var15 = TextureFX.anaglyph(var13, var14, var15);
        }

        self.base.setPixel(var12, var13, var14, var15, var16);
    }
}
