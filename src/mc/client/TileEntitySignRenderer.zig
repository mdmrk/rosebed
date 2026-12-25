const std = @import("std");

const java = @import("java");

const int = java.int;
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const TileEntity = @import("../block/TileEntity.zig");
const TileEntitySign = @import("../block/TileEntitySign.zig");
const Render = @import("Render.zig");
const SignModel = @import("SignModel.zig");
const TileEntitySpecialRenderer = @import("TileEntitySpecialRenderer.zig");

const GL11 = Render.GL11;

const TileEntitySignRenderer = @This();

pub const Base = TileEntitySpecialRenderer;

base: TileEntitySpecialRenderer = .{ .kind = .tile_entity_sign_renderer },
sign_model: SignModel,

/// java: TileEntitySignRenderer.<init>()V
pub fn init(gpa: std.mem.Allocator) TileEntitySignRenderer {
    return .{ .sign_model = .init(gpa) };
}

/// java: TileEntitySignRenderer.renderTileEntitySignAt(LTileEntitySign;DDDF)V
pub fn renderTileEntitySignAt(self: *TileEntitySignRenderer, var1: *TileEntitySign, var2: f64, var4: f64, var6: f64, _: f32) void {
    const var9 = var1.base.getBlockType();
    GL11.glPushMatrix();
    const var10: f32 = 2.0 / 3.0;
    if (var9 == Block.blocksList[@intCast(Blocks.id.signPost)]) {
        GL11.glTranslatef(@as(f32, @floatCast(var2)) + 0.5, @as(f32, @floatCast(var4)) + @as(f32, 12.0 / 16.0) * var10, @as(f32, @floatCast(var6)) + 0.5);
        const var11: f32 = @as(f32, @floatFromInt(var1.base.getBlockMetadata() *% 360)) / 16.0;
        GL11.glRotatef(-var11, 0.0, 1.0, 0.0);
        self.sign_model.sign_stick.show_model = true;
    } else {
        const var16 = var1.base.getBlockMetadata();
        var angle: f32 = 0.0;
        if (var16 == 2) {
            angle = 180.0;
        }

        if (var16 == 4) {
            angle = 90.0;
        }

        if (var16 == 5) {
            angle = -90.0;
        }

        GL11.glTranslatef(@as(f32, @floatCast(var2)) + 0.5, @as(f32, @floatCast(var4)) + @as(f32, 12.0 / 16.0) * var10, @as(f32, @floatCast(var6)) + 0.5);
        GL11.glRotatef(-angle, 0.0, 1.0, 0.0);
        GL11.glTranslatef(0.0, -(5.0 / 16.0), -(7.0 / 16.0));
        self.sign_model.sign_stick.show_model = false;
    }

    self.base.bindTextureByName("/item/sign.png");
    GL11.glPushMatrix();
    GL11.glScalef(var10, -var10, -var10);
    self.sign_model.renderSign();
    GL11.glPopMatrix();
    const var17 = self.base.getFontRenderer().?;
    const var12: f32 = @as(f32, @floatCast(@as(f64, 1.0) / 60.0)) * var10;
    GL11.glTranslatef(0.0, 0.5 * var10, @as(f32, 0.07) * var10);
    GL11.glScalef(var12, -var12, var12);
    GL11.glNormal3f(0.0, 0.0, -1.0 * var12);
    GL11.glDepthMask(false);
    const var13: i32 = 0;
    const lines: i32 = @intCast(var1.sign_text.len);

    var var14: i32 = 0;
    while (var14 < lines) : (var14 += 1) {
        var var15 = var1.sign_text[@intCast(var14)];
        const y = var14 *% 10 -% lines *% 5;
        if (var14 == var1.line_being_edited) {
            var15 = std.fmt.allocPrint(var1.gpa, "> {s} <", .{var15}) catch @panic("OOM");
            var17.drawString(var15, int.idiv(-%var17.getStringWidth(var15), 2), y, var13);
            var1.gpa.free(var15);
        } else {
            var17.drawString(var15, int.idiv(-%var17.getStringWidth(var15), 2), y, var13);
        }
    }

    GL11.glDepthMask(true);
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    GL11.glPopMatrix();
}

/// java: TileEntitySignRenderer.renderTileEntityAt(LTileEntity;DDDF)V
pub fn renderTileEntityAt(self: *TileEntitySignRenderer, var1: *TileEntity, var2: f64, var4: f64, var6: f64, var8: f32) void {
    self.renderTileEntitySignAt(oop.cast(TileEntitySign, var1), var2, var4, var6, var8);
}
