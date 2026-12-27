const int = @import("java").int;

const MapColor = @import("../block/MapColor.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const MapData = @import("../mapdata/MapData.zig");
const FontRenderer = @import("FontRenderer.zig");
const GameSettings = @import("GameSettings.zig");
const RenderEngine = @import("Minecraft.zig").RenderEngine;
const Tessellator = @import("Tessellator.zig");

const MapItemRenderer = @This();

const gl11 = @import("GL11.zig");

pub const GL11 = struct {
    pub const GL_BLEND: i32 = 3042;
    pub const GL_TEXTURE_2D: i32 = 3553;
    pub const GL_ALPHA_TEST: i32 = 3008;

    pub const Call = union(enum) {
        enable: i32,
        disable: i32,
        push_matrix,
        pop_matrix,
        translatef: [3]f32,
        rotatef: [4]f32,
        scalef: [3]f32,
        bind_texture: struct { target: i32, texture: i32 },
    };

    // Receives the calls in place of the GL context.
    pub var sink: ?*const fn (Call) void = null;

    fn emit(call: Call) void {
        const f = sink orelse {
            _ = gl11.dispatch(call);
            return;
        };
        f(call);
    }

    fn glEnable(cap: i32) void {
        emit(.{ .enable = cap });
    }
    fn glDisable(cap: i32) void {
        emit(.{ .disable = cap });
    }
    fn glPushMatrix() void {
        emit(.push_matrix);
    }
    fn glPopMatrix() void {
        emit(.pop_matrix);
    }
    fn glTranslatef(x: f32, y: f32, z: f32) void {
        emit(.{ .translatef = .{ x, y, z } });
    }
    fn glRotatef(angle: f32, x: f32, y: f32, z: f32) void {
        emit(.{ .rotatef = .{ angle, x, y, z } });
    }
    fn glScalef(x: f32, y: f32, z: f32) void {
        emit(.{ .scalef = .{ x, y, z } });
    }
    fn glBindTexture(target: i32, texture: i32) void {
        emit(.{ .bind_texture = .{ .target = target, .texture = texture } });
    }
};

field_28159_a: [16384]i32,
field_28158_b: i32,
field_28161_c: *const GameSettings,
field_28160_d: *FontRenderer,

/// java: MapItemRenderer.<init>(LFontRenderer;LGameSettings;LRenderEngine;)V
pub fn init(font: *FontRenderer, settings: *const GameSettings, engine: *RenderEngine) MapItemRenderer {
    // new BufferedImage(128, 128, 2), which the engine only reads and copies
    var blank: [128 * 128]i32 = @splat(0);
    return .{
        .field_28161_c = settings,
        .field_28160_d = font,
        .field_28158_b = engine.allocateAndSetupTexture(.{ .width = 128, .height = 128, .rgb = &blank }) catch @panic("OOM"),
        .field_28159_a = @splat(0),
    };
}

/// java: MapItemRenderer.func_28157_a(LEntityPlayer;LRenderEngine;LMapData;)V
pub fn func_28157_a(self: *MapItemRenderer, _: ?*EntityPlayer, var2: *RenderEngine, var3: *const MapData) void {
    for (0..16384) |index| {
        const var4: i32 = @intCast(index);
        const var5: i32 = var3.colors[index];
        if (int.idiv(var5, 4) == 0) {
            self.field_28159_a[index] = int.ishl(((var4 + int.idiv(var4, 128)) & 1) * 8 + 16, 24);
        } else {
            const var6 = MapColor.mapColorArray[@intCast(int.idiv(var5, 4))].?.color_value;
            const var7 = var5 & 3;
            var var8: i32 = 220;
            if (var7 == 2) {
                var8 = 255;
            }

            if (var7 == 0) {
                var8 = 180;
            }

            var var9 = int.idiv(((var6 >> 16) & 255) *% var8, 255);
            var var10 = int.idiv(((var6 >> 8) & 255) *% var8, 255);
            var var11 = int.idiv((var6 & 255) *% var8, 255);
            if (self.field_28161_c.anaglyph) {
                const var12 = int.idiv(var9 *% 30 +% var10 *% 59 +% var11 *% 11, 100);
                const var13 = int.idiv(var9 *% 30 +% var10 *% 70, 100);
                const var14 = int.idiv(var9 *% 30 +% var11 *% 70, 100);
                var9 = var12;
                var10 = var13;
                var11 = var14;
            }

            self.field_28159_a[index] = -16777216 | int.ishl(var9, 16) | int.ishl(var10, 8) | var11;
        }
    }

    var2.func_28150_a(&self.field_28159_a, 128, 128, self.field_28158_b);
    const var15: i32 = 0;
    const var16: i32 = 0;
    const var17 = &Tessellator.instance;
    const var18: f32 = 0.0;
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, self.field_28158_b);
    GL11.glEnable(GL11.GL_BLEND);
    GL11.glDisable(GL11.GL_ALPHA_TEST);
    var17.startDrawingQuads();
    const left = @as(f32, @floatFromInt(var15 + 0)) + var18;
    const right = @as(f32, @floatFromInt(var15 + 128)) - var18;
    const bottom = @as(f32, @floatFromInt(var16 + 128)) - var18;
    const top = @as(f32, @floatFromInt(var16 + 0)) + var18;
    const depth: f32 = -0.01;
    var17.addVertexWithUV(left, bottom, depth, 0.0, 1.0);
    var17.addVertexWithUV(right, bottom, depth, 1.0, 1.0);
    var17.addVertexWithUV(right, top, depth, 1.0, 0.0);
    var17.addVertexWithUV(left, top, depth, 0.0, 0.0);
    var17.draw();
    GL11.glEnable(GL11.GL_ALPHA_TEST);
    GL11.glDisable(GL11.GL_BLEND);
    var2.bindTexture(var2.getTexture("/misc/mapicons.png"));

    for (var3.coords.items) |var20| {
        GL11.glPushMatrix();
        GL11.glTranslatef(
            @as(f32, @floatFromInt(var15)) + @as(f32, @floatFromInt(var20.field_28216_b)) / 2.0 + 64.0,
            @as(f32, @floatFromInt(var16)) + @as(f32, @floatFromInt(var20.field_28220_c)) / 2.0 + 64.0,
            -0.02,
        );
        GL11.glRotatef(@as(f32, @floatFromInt(@as(i32, var20.field_28219_d) * 360)) / 16.0, 0.0, 0.0, 1.0);
        GL11.glScalef(4.0, 4.0, 3.0);
        GL11.glTranslatef(-(@as(f32, 2.0) / 16.0), @as(f32, 2.0) / 16.0, 0.0);
        const icon: i32 = var20.field_28217_a;
        const var21 = @as(f32, @floatFromInt(int.irem(icon, 4) + 0)) / 4.0;
        const var22 = @as(f32, @floatFromInt(int.idiv(icon, 4) + 0)) / 4.0;
        const var23 = @as(f32, @floatFromInt(int.irem(icon, 4) + 1)) / 4.0;
        const var24 = @as(f32, @floatFromInt(int.idiv(icon, 4) + 1)) / 4.0;
        var17.startDrawingQuads();
        var17.addVertexWithUV(-1.0, 1.0, 0.0, var21, var22);
        var17.addVertexWithUV(1.0, 1.0, 0.0, var23, var22);
        var17.addVertexWithUV(1.0, -1.0, 0.0, var23, var24);
        var17.addVertexWithUV(-1.0, -1.0, 0.0, var21, var24);
        var17.draw();
        GL11.glPopMatrix();
    }

    GL11.glPushMatrix();
    GL11.glTranslatef(0.0, 0.0, -0.04);
    GL11.glScalef(1.0, 1.0, 1.0);
    self.field_28160_d.drawString(var3.base.name, var15, var16, -16777216);
    GL11.glPopMatrix();
}
