const java = @import("java");

const int = java.int;
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityPainting = @import("../entity/EntityPainting.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Render = @import("Render.zig");
const Tessellator = @import("Tessellator.zig");

const GL11 = Render.GL11;

const RenderPainting = @This();

pub const Base = Render;

base: Render,
rand: java.Random,

/// java: RenderPainting.<init>()V
pub fn init() RenderPainting {
    var self: RenderPainting = .{ .base = .init(), .rand = .initUnseeded() };
    self.base.kind = .render_painting;
    return self;
}

/// java: RenderPainting.func_158_a(LEntityPainting;DDDFF)V
pub fn func_158_a(self: *RenderPainting, var1: *EntityPainting, var2: f64, var4: f64, var6: f64, var8: f32, _: f32) void {
    self.rand.setSeed(187);
    GL11.glPushMatrix();
    GL11.glTranslatef(@floatCast(var2), @floatCast(var4), @floatCast(var6));
    GL11.glRotatef(var8, 0.0, 1.0, 0.0);
    GL11.glEnable(GL11.GL_RESCALE_NORMAL);
    self.base.loadTexture("/art/kz.png");
    const var10 = var1.art.?.fields();
    const var11: f32 = 1.0 / 16.0;
    GL11.glScalef(var11, var11, var11);
    self.func_159_a(var1, var10.size_x, var10.size_y, var10.offset_x, var10.offset_y);
    GL11.glDisable(GL11.GL_RESCALE_NORMAL);
    GL11.glPopMatrix();
}

fn float(v: i32) f32 {
    return @floatFromInt(v);
}

/// java: RenderPainting.func_159_a(LEntityPainting;IIII)V
fn func_159_a(self: *RenderPainting, var1: *EntityPainting, var2: i32, var3: i32, var4: i32, var5: i32) void {
    const var6: f32 = float(-%var2) / 2.0;
    const var7: f32 = float(-%var3) / 2.0;
    const var8: f32 = -0.5;
    const var9: f32 = 0.5;

    var var10: i32 = 0;
    while (var10 < int.idiv(var2, 16)) : (var10 += 1) {
        var var11: i32 = 0;
        while (var11 < int.idiv(var3, 16)) : (var11 += 1) {
            const var12: f32 = var6 + float((var10 +% 1) *% 16);
            const var13: f32 = var6 + float(var10 *% 16);
            const var14: f32 = var7 + float((var11 +% 1) *% 16);
            const var15: f32 = var7 + float(var11 *% 16);
            self.func_160_a(var1, (var12 + var13) / 2.0, (var14 + var15) / 2.0);
            const var16: f32 = float(var4 +% var2 -% var10 *% 16) / 256.0;
            const var17: f32 = float(var4 +% var2 -% (var10 +% 1) *% 16) / 256.0;
            const var18: f32 = float(var5 +% var3 -% var11 *% 16) / 256.0;
            const var19: f32 = float(var5 +% var3 -% (var11 +% 1) *% 16) / 256.0;
            const var20: f32 = 12.0 / 16.0;
            const var21: f32 = 13.0 / 16.0;
            const var22: f32 = 0.0;
            const var23: f32 = 1.0 / 16.0;
            const var24: f32 = 12.0 / 16.0;
            const var25: f32 = 13.0 / 16.0;
            const var26: f32 = 0.001953125;
            const var27: f32 = 0.001953125;
            const var28: f32 = 385.0 / 512.0;
            const var29: f32 = 385.0 / 512.0;
            const var30: f32 = 0.0;
            const var31: f32 = 1.0 / 16.0;
            const var32 = &Tessellator.instance;
            var32.startDrawingQuads();
            var32.setNormal(0.0, 0.0, -1.0);
            var32.addVertexWithUV(var12, var15, var8, var17, var18);
            var32.addVertexWithUV(var13, var15, var8, var16, var18);
            var32.addVertexWithUV(var13, var14, var8, var16, var19);
            var32.addVertexWithUV(var12, var14, var8, var17, var19);
            var32.setNormal(0.0, 0.0, 1.0);
            var32.addVertexWithUV(var12, var14, var9, var20, var22);
            var32.addVertexWithUV(var13, var14, var9, var21, var22);
            var32.addVertexWithUV(var13, var15, var9, var21, var23);
            var32.addVertexWithUV(var12, var15, var9, var20, var23);
            var32.setNormal(0.0, -1.0, 0.0);
            var32.addVertexWithUV(var12, var14, var8, var24, var26);
            var32.addVertexWithUV(var13, var14, var8, var25, var26);
            var32.addVertexWithUV(var13, var14, var9, var25, var27);
            var32.addVertexWithUV(var12, var14, var9, var24, var27);
            var32.setNormal(0.0, 1.0, 0.0);
            var32.addVertexWithUV(var12, var15, var9, var24, var26);
            var32.addVertexWithUV(var13, var15, var9, var25, var26);
            var32.addVertexWithUV(var13, var15, var8, var25, var27);
            var32.addVertexWithUV(var12, var15, var8, var24, var27);
            var32.setNormal(-1.0, 0.0, 0.0);
            var32.addVertexWithUV(var12, var14, var9, var29, var30);
            var32.addVertexWithUV(var12, var15, var9, var29, var31);
            var32.addVertexWithUV(var12, var15, var8, var28, var31);
            var32.addVertexWithUV(var12, var14, var8, var28, var30);
            var32.setNormal(1.0, 0.0, 0.0);
            var32.addVertexWithUV(var13, var14, var8, var29, var30);
            var32.addVertexWithUV(var13, var15, var8, var29, var31);
            var32.addVertexWithUV(var13, var15, var9, var28, var31);
            var32.addVertexWithUV(var13, var14, var9, var28, var30);
            var32.draw();
        }
    }
}

/// java: RenderPainting.func_160_a(LEntityPainting;FF)V
fn func_160_a(self: *RenderPainting, var1: *EntityPainting, var2: f32, var3: f32) void {
    const e = &var1.base;
    var var4 = MathHelper.floorDouble(e.pos_x);
    const var5 = MathHelper.floorDouble(e.pos_y + @as(f64, var3 / 16.0));
    var var6 = MathHelper.floorDouble(e.pos_z);
    if (var1.direction == 0) {
        var4 = MathHelper.floorDouble(e.pos_x + @as(f64, var2 / 16.0));
    }

    if (var1.direction == 1) {
        var6 = MathHelper.floorDouble(e.pos_z - @as(f64, var2 / 16.0));
    }

    if (var1.direction == 2) {
        var4 = MathHelper.floorDouble(e.pos_x - @as(f64, var2 / 16.0));
    }

    if (var1.direction == 3) {
        var6 = MathHelper.floorDouble(e.pos_z + @as(f64, var2 / 16.0));
    }

    const var7 = self.base.render_manager.world_obj.?.getLightBrightness(var4, var5, var6);
    GL11.glColor3f(var7, var7, var7);
}

/// java: RenderPainting.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderPainting, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.func_158_a(oop.cast(EntityPainting, var1), var2, var4, var6, var8, var9);
}
