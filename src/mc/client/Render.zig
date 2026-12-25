const std = @import("std");

const java = @import("java");

const int = java.int;
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Entity = @import("../entity/Entity.zig");
const World = @import("../world/World.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const MathHelper = @import("../util/MathHelper.zig");
const FontRenderer = @import("FontRenderer.zig");
const RenderBlocks = @import("RenderBlocks.zig");
const Tessellator = @import("Tessellator.zig");

const Render = @This();

pub const Kind = enum {
    plain,
    render_arrow,
    render_boat,
    render_entity,
    render_falling_sand,
    render_fireball,
    render_fish,
    render_item,
    render_lightning_bolt,
    render_living,
    render_minecart,
    render_painting,
    render_snowball,
    render_tnt_primed,
    render_biped,
    render_chicken,
    render_cow,
    render_creeper,
    render_ghast,
    render_giant_zombie,
    render_pig,
    render_player,
    render_sheep,
    render_slime,
    render_spider,
    render_squid,
    render_wolf,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => Render,
            .render_arrow => @import("RenderArrow.zig"),
            .render_boat => @import("RenderBoat.zig"),
            .render_entity => @import("RenderEntity.zig"),
            .render_falling_sand => @import("RenderFallingSand.zig"),
            .render_fireball => @import("RenderFireball.zig"),
            .render_fish => @import("RenderFish.zig"),
            .render_item => @import("RenderItem.zig"),
            .render_lightning_bolt => @import("RenderLightningBolt.zig"),
            .render_living => @import("RenderLiving.zig"),
            .render_minecart => @import("RenderMinecart.zig"),
            .render_painting => @import("RenderPainting.zig"),
            .render_snowball => @import("RenderSnowball.zig"),
            .render_tnt_primed => @import("RenderTNTPrimed.zig"),
            .render_biped => @import("RenderBiped.zig"),
            .render_chicken => @import("RenderChicken.zig"),
            .render_cow => @import("RenderCow.zig"),
            .render_creeper => @import("RenderCreeper.zig"),
            .render_ghast => @import("RenderGhast.zig"),
            .render_giant_zombie => @import("RenderGiantZombie.zig"),
            .render_pig => @import("RenderPig.zig"),
            .render_player => @import("RenderPlayer.zig"),
            .render_sheep => @import("RenderSheep.zig"),
            .render_slime => @import("RenderSlime.zig"),
            .render_spider => @import("RenderSpider.zig"),
            .render_squid => @import("RenderSquid.zig"),
            .render_wolf => @import("RenderWolf.zig"),
        };
    }
};

const gl11 = @import("GL11.zig");

pub const GL11 = struct {
    pub const GL_SRC_ALPHA: i32 = 770;
    pub const GL_NORMALIZE: i32 = 2977;
    pub const GL_MODELVIEW: i32 = 5888;
    pub const GL_TEXTURE: i32 = 5890;
    pub const GL_ONE_MINUS_SRC_ALPHA: i32 = 771;
    pub const GL_LIGHTING: i32 = 2896;
    pub const GL_BLEND: i32 = 3042;
    pub const GL_TEXTURE_2D: i32 = 3553;
    pub const GL_ONE: i32 = 1;
    pub const GL_DST_ALPHA: i32 = 772;
    pub const GL_CULL_FACE: i32 = 2884;
    pub const GL_DEPTH_TEST: i32 = 2929;
    pub const GL_ALPHA_TEST: i32 = 3008;
    pub const GL_FLAT: i32 = 7424;
    pub const GL_SMOOTH: i32 = 7425;
    pub const GL_EQUAL: i32 = 514;
    pub const GL_LEQUAL: i32 = 515;
    // GL12
    pub const GL_RESCALE_NORMAL: i32 = 32826;

    pub const Call = union(enum) {
        enable: i32,
        disable: i32,
        push_matrix,
        pop_matrix,
        translatef: [3]f32,
        scalef: [3]f32,
        rotatef: [4]f32,
        color3f: [3]f32,
        color4f: [4]f32,
        blend_func: [2]i32,
        depth_mask: bool,
        depth_func: i32,
        normal3f: [3]f32,
        shade_model: i32,
        matrix_mode: i32,
        load_identity,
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

    pub fn glEnable(cap: i32) void {
        emit(.{ .enable = cap });
    }
    pub fn glDisable(cap: i32) void {
        emit(.{ .disable = cap });
    }
    pub fn glPushMatrix() void {
        emit(.push_matrix);
    }
    pub fn glPopMatrix() void {
        emit(.pop_matrix);
    }
    pub fn glTranslatef(x: f32, y: f32, z: f32) void {
        emit(.{ .translatef = .{ x, y, z } });
    }
    pub fn glScalef(x: f32, y: f32, z: f32) void {
        emit(.{ .scalef = .{ x, y, z } });
    }
    pub fn glRotatef(angle: f32, x: f32, y: f32, z: f32) void {
        emit(.{ .rotatef = .{ angle, x, y, z } });
    }
    pub fn glColor3f(r: f32, g: f32, b: f32) void {
        emit(.{ .color3f = .{ r, g, b } });
    }
    pub fn glColor4f(r: f32, g: f32, b: f32, a: f32) void {
        emit(.{ .color4f = .{ r, g, b, a } });
    }
    pub fn glBlendFunc(src: i32, dst: i32) void {
        emit(.{ .blend_func = .{ src, dst } });
    }
    pub fn glNormal3f(x: f32, y: f32, z: f32) void {
        emit(.{ .normal3f = .{ x, y, z } });
    }
    pub fn glDepthMask(flag: bool) void {
        emit(.{ .depth_mask = flag });
    }
    pub fn glShadeModel(mode: i32) void {
        emit(.{ .shade_model = mode });
    }
    pub fn glMatrixMode(mode: i32) void {
        emit(.{ .matrix_mode = mode });
    }
    pub fn glLoadIdentity() void {
        emit(.load_identity);
    }
    pub fn glDepthFunc(func: i32) void {
        emit(.{ .depth_func = func });
    }
};

pub const RenderManager = @import("RenderManager.zig");

kind: Kind = .plain,
render_manager: *RenderManager = undefined,
// Java also has a private `modelBase = new ModelBiped()` that nothing reads.
render_blocks: RenderBlocks,
shadow_size: f32 = 0.0,
field_194_c: f32 = 1.0,

/// java: Render.<init>()V
pub fn init() Render {
    return .{ .render_blocks = RenderBlocks.initEmpty() };
}

/// java: Render.doRender(LEntity;DDDFF)V
pub fn doRender(_: *Render, _: *Entity, _: f64, _: f64, _: f64, _: f32, _: f32) void {
    unreachable;
}

/// java: Render.loadTexture(Ljava/lang/String;)V
pub fn loadTexture(self: *Render, var1: []const u8) void {
    const var2 = self.render_manager.render_engine;
    var2.bindTexture(var2.getTexture(var1));
}

/// java: Render.loadDownloadableImageTexture(Ljava/lang/String;Ljava/lang/String;)Z
pub fn loadDownloadableImageTexture(self: *Render, var1: []const u8, var2: ?[]const u8) bool {
    const var3 = self.render_manager.render_engine;
    const var4 = var3.getTextureForDownloadableImage(var1, var2);
    if (var4 >= 0) {
        var3.bindTexture(var4);
        return true;
    } else {
        return false;
    }
}

/// java: Render.renderEntityOnFire(LEntity;DDDF)V
fn renderEntityOnFire(self: *Render, var1: *Entity, var2: f64, var4: f64, var6: f64, _: f32) void {
    GL11.glDisable(GL11.GL_LIGHTING);
    const var9 = Block.blocksList[51].?.block_index_in_texture;
    const var10 = int.ishl(var9 & 15, 4);
    const var11 = var9 & 240;
    var var12: f32 = @as(f32, @floatFromInt(var10)) / 256.0;
    var var13: f32 = (@as(f32, @floatFromInt(var10)) + 15.99) / 256.0;
    var var14: f32 = @as(f32, @floatFromInt(var11)) / 256.0;
    var var15: f32 = (@as(f32, @floatFromInt(var11)) + 15.99) / 256.0;
    GL11.glPushMatrix();
    GL11.glTranslatef(@floatCast(var2), @floatCast(var4), @floatCast(var6));
    const var16: f32 = var1.width * 1.4;
    GL11.glScalef(var16, var16, var16);
    self.loadTexture("/terrain.png");
    const var17 = &Tessellator.instance;
    var var18: f32 = 0.5;
    const var19: f32 = 0.0;
    var var20: f32 = var1.height / var16;
    var var21: f32 = @floatCast(var1.pos_y - var1.bounding_box.min_y);
    GL11.glRotatef(-self.render_manager.player_view_y, 0.0, 1.0, 0.0);
    GL11.glTranslatef(0.0, 0.0, @as(f32, -0.3) + @as(f32, @floatFromInt(int.f2i(var20))) * 0.02);
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    var var22: f32 = 0.0;
    var var23: i32 = 0;
    var17.startDrawingQuads();

    while (var20 > 0.0) {
        if (int.irem(var23, 2) == 0) {
            var12 = @as(f32, @floatFromInt(var10)) / 256.0;
            var13 = (@as(f32, @floatFromInt(var10)) + 15.99) / 256.0;
            var14 = @as(f32, @floatFromInt(var11)) / 256.0;
            var15 = (@as(f32, @floatFromInt(var11)) + 15.99) / 256.0;
        } else {
            var12 = @as(f32, @floatFromInt(var10)) / 256.0;
            var13 = (@as(f32, @floatFromInt(var10)) + 15.99) / 256.0;
            var14 = @as(f32, @floatFromInt(var11 +% 16)) / 256.0;
            var15 = (@as(f32, @floatFromInt(var11 +% 16)) + 15.99) / 256.0;
        }

        if (int.irem(int.idiv(var23, 2), 2) == 0) {
            const var24 = var13;
            var13 = var12;
            var12 = var24;
        }

        var17.addVertexWithUV(var18 - var19, @as(f32, 0.0) - var21, var22, var13, var15);
        var17.addVertexWithUV(-var18 - var19, @as(f32, 0.0) - var21, var22, var12, var15);
        var17.addVertexWithUV(-var18 - var19, @as(f32, 1.4) - var21, var22, var12, var14);
        var17.addVertexWithUV(var18 - var19, @as(f32, 1.4) - var21, var22, var13, var14);
        var20 -= 0.45;
        var21 -= 0.45;
        var18 *= 0.9;
        var22 += 0.03;
        var23 +%= 1;
    }

    var17.draw();
    GL11.glPopMatrix();
    GL11.glEnable(GL11.GL_LIGHTING);
}

/// java: Render.renderShadow(LEntity;DDDFF)V
fn renderShadow(self: *Render, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    GL11.glEnable(GL11.GL_BLEND);
    GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
    const var10 = self.render_manager.render_engine;
    var10.bindTexture(var10.getTexture("%clamp%/misc/shadow.png"));
    const var11 = self.getWorldFromRenderManager().?;
    GL11.glDepthMask(false);
    const var12 = self.shadow_size;
    const var13 = var1.last_tick_pos_x + (var1.pos_x - var1.last_tick_pos_x) * @as(f64, var9);
    const var15 = var1.last_tick_pos_y + (var1.pos_y - var1.last_tick_pos_y) * @as(f64, var9) + @as(f64, oop.virtual(Entity, "getShadowSize", var1, .{}));
    const var17 = var1.last_tick_pos_z + (var1.pos_z - var1.last_tick_pos_z) * @as(f64, var9);
    const var19 = MathHelper.floorDouble(var13 - @as(f64, var12));
    const var20 = MathHelper.floorDouble(var13 + @as(f64, var12));
    const var21 = MathHelper.floorDouble(var15 - @as(f64, var12));
    const var22 = MathHelper.floorDouble(var15);
    const var23 = MathHelper.floorDouble(var17 - @as(f64, var12));
    const var24 = MathHelper.floorDouble(var17 + @as(f64, var12));
    const var25 = var2 - var13;
    const var27 = var4 - var15;
    const var29 = var6 - var17;
    const var31 = &Tessellator.instance;
    var31.startDrawingQuads();

    var var32 = var19;
    while (var32 <= var20) : (var32 +%= 1) {
        var var33 = var21;
        while (var33 <= var22) : (var33 +%= 1) {
            var var34 = var23;
            while (var34 <= var24) : (var34 +%= 1) {
                const var35 = var11.getBlockId(var32, var33 -% 1, var34);
                if (var35 > 0 and var11.getBlockLightValue(var32, var33, var34) > 3) {
                    self.renderShadowOnBlock(Block.blocksList[@intCast(var35)].?, var2, var4 + @as(f64, oop.virtual(Entity, "getShadowSize", var1, .{})), var6, var32, var33, var34, var8, var12, var25, var27 + @as(f64, oop.virtual(Entity, "getShadowSize", var1, .{})), var29);
                }
            }
        }
    }

    var31.draw();
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    GL11.glDisable(GL11.GL_BLEND);
    GL11.glDepthMask(true);
}

/// java: Render.getWorldFromRenderManager()LWorld;
fn getWorldFromRenderManager(self: *const Render) ?*World {
    return self.render_manager.world_obj;
}

/// java: Render.renderShadowOnBlock(LBlock;DDDIIIFFDDD)V
fn renderShadowOnBlock(self: *Render, var1: *Block, var2: f64, var4: f64, var6: f64, var8: i32, var9: i32, var10: i32, var11: f32, var12: f32, var13: f64, var15: f64, var17: f64) void {
    const var19 = &Tessellator.instance;
    if (oop.virtual(Block, "renderAsNormalBlock", var1, .{})) {
        var var20 = (@as(f64, var11) - (var4 - (@as(f64, @floatFromInt(var9)) + var15)) / 2.0) * 0.5 * @as(f64, self.getWorldFromRenderManager().?.getLightBrightness(var8, var9, var10));
        if (!(var20 < 0.0)) {
            if (var20 > 1.0) {
                var20 = 1.0;
            }

            var19.setColorRGBA_F(1.0, 1.0, 1.0, @floatCast(var20));
            const var22 = @as(f64, @floatFromInt(var8)) + var1.min_x + var13;
            const var24 = @as(f64, @floatFromInt(var8)) + var1.max_x + var13;
            const var26 = @as(f64, @floatFromInt(var9)) + var1.min_y + var15 + 1.0 / 64.0;
            const var28 = @as(f64, @floatFromInt(var10)) + var1.min_z + var17;
            const var30 = @as(f64, @floatFromInt(var10)) + var1.max_z + var17;
            const var32: f32 = @floatCast((var2 - var22) / 2.0 / @as(f64, var12) + 0.5);
            const var33: f32 = @floatCast((var2 - var24) / 2.0 / @as(f64, var12) + 0.5);
            const var34: f32 = @floatCast((var6 - var28) / 2.0 / @as(f64, var12) + 0.5);
            const var35: f32 = @floatCast((var6 - var30) / 2.0 / @as(f64, var12) + 0.5);
            var19.addVertexWithUV(var22, var26, var28, var32, var34);
            var19.addVertexWithUV(var22, var26, var30, var32, var35);
            var19.addVertexWithUV(var24, var26, var30, var33, var35);
            var19.addVertexWithUV(var24, var26, var28, var33, var34);
        }
    }
}

/// java: Render.renderOffsetAABB(LAxisAlignedBB;DDD)V
pub fn renderOffsetAABB(var0: *const AxisAlignedBB, var1: f64, var3: f64, var5: f64) void {
    GL11.glDisable(GL11.GL_TEXTURE_2D);
    const var7 = &Tessellator.instance;
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    var7.startDrawingQuads();
    var7.setTranslationD(var1, var3, var5);
    var7.setNormal(0.0, 0.0, -1.0);
    var7.addVertex(var0.min_x, var0.max_y, var0.min_z);
    var7.addVertex(var0.max_x, var0.max_y, var0.min_z);
    var7.addVertex(var0.max_x, var0.min_y, var0.min_z);
    var7.addVertex(var0.min_x, var0.min_y, var0.min_z);
    var7.setNormal(0.0, 0.0, 1.0);
    var7.addVertex(var0.min_x, var0.min_y, var0.max_z);
    var7.addVertex(var0.max_x, var0.min_y, var0.max_z);
    var7.addVertex(var0.max_x, var0.max_y, var0.max_z);
    var7.addVertex(var0.min_x, var0.max_y, var0.max_z);
    var7.setNormal(0.0, -1.0, 0.0);
    var7.addVertex(var0.min_x, var0.min_y, var0.min_z);
    var7.addVertex(var0.max_x, var0.min_y, var0.min_z);
    var7.addVertex(var0.max_x, var0.min_y, var0.max_z);
    var7.addVertex(var0.min_x, var0.min_y, var0.max_z);
    var7.setNormal(0.0, 1.0, 0.0);
    var7.addVertex(var0.min_x, var0.max_y, var0.max_z);
    var7.addVertex(var0.max_x, var0.max_y, var0.max_z);
    var7.addVertex(var0.max_x, var0.max_y, var0.min_z);
    var7.addVertex(var0.min_x, var0.max_y, var0.min_z);
    var7.setNormal(-1.0, 0.0, 0.0);
    var7.addVertex(var0.min_x, var0.min_y, var0.max_z);
    var7.addVertex(var0.min_x, var0.max_y, var0.max_z);
    var7.addVertex(var0.min_x, var0.max_y, var0.min_z);
    var7.addVertex(var0.min_x, var0.min_y, var0.min_z);
    var7.setNormal(1.0, 0.0, 0.0);
    var7.addVertex(var0.max_x, var0.min_y, var0.min_z);
    var7.addVertex(var0.max_x, var0.max_y, var0.min_z);
    var7.addVertex(var0.max_x, var0.max_y, var0.max_z);
    var7.addVertex(var0.max_x, var0.min_y, var0.max_z);
    var7.setTranslationD(0.0, 0.0, 0.0);
    var7.draw();
    GL11.glEnable(GL11.GL_TEXTURE_2D);
}

/// java: Render.renderAABB(LAxisAlignedBB;)V
pub fn renderAABB(var0: *const AxisAlignedBB) void {
    const var1 = &Tessellator.instance;
    var1.startDrawingQuads();
    var1.addVertex(var0.min_x, var0.max_y, var0.min_z);
    var1.addVertex(var0.max_x, var0.max_y, var0.min_z);
    var1.addVertex(var0.max_x, var0.min_y, var0.min_z);
    var1.addVertex(var0.min_x, var0.min_y, var0.min_z);
    var1.addVertex(var0.min_x, var0.min_y, var0.max_z);
    var1.addVertex(var0.max_x, var0.min_y, var0.max_z);
    var1.addVertex(var0.max_x, var0.max_y, var0.max_z);
    var1.addVertex(var0.min_x, var0.max_y, var0.max_z);
    var1.addVertex(var0.min_x, var0.min_y, var0.min_z);
    var1.addVertex(var0.max_x, var0.min_y, var0.min_z);
    var1.addVertex(var0.max_x, var0.min_y, var0.max_z);
    var1.addVertex(var0.min_x, var0.min_y, var0.max_z);
    var1.addVertex(var0.min_x, var0.max_y, var0.max_z);
    var1.addVertex(var0.max_x, var0.max_y, var0.max_z);
    var1.addVertex(var0.max_x, var0.max_y, var0.min_z);
    var1.addVertex(var0.min_x, var0.max_y, var0.min_z);
    var1.addVertex(var0.min_x, var0.min_y, var0.max_z);
    var1.addVertex(var0.min_x, var0.max_y, var0.max_z);
    var1.addVertex(var0.min_x, var0.max_y, var0.min_z);
    var1.addVertex(var0.min_x, var0.min_y, var0.min_z);
    var1.addVertex(var0.max_x, var0.min_y, var0.min_z);
    var1.addVertex(var0.max_x, var0.max_y, var0.min_z);
    var1.addVertex(var0.max_x, var0.max_y, var0.max_z);
    var1.addVertex(var0.max_x, var0.min_y, var0.max_z);
    var1.draw();
}

/// java: Render.setRenderManager(LRenderManager;)V
pub fn setRenderManager(self: *Render, var1: *RenderManager) void {
    self.render_manager = var1;
}

/// java: Render.doRenderShadowAndFire(LEntity;DDDFF)V
pub fn doRenderShadowAndFire(self: *Render, var1: *Entity, var2: f64, var4: f64, var6: f64, _: f32, var9: f32) void {
    if (self.render_manager.options.fancy_graphics and self.shadow_size > 0.0) {
        const var10 = self.render_manager.func_851_a(var1.pos_x, var1.pos_y, var1.pos_z);
        const var12: f32 = @floatCast((1.0 - var10 / 256.0) * @as(f64, self.field_194_c));
        if (var12 > 0.0) {
            self.renderShadow(var1, var2, var4, var6, var12, var9);
        }
    }

    if (var1.isBurning()) {
        self.renderEntityOnFire(var1, var2, var4, var6, var9);
    }
}

/// java: Render.getFontRendererFromRenderManager()LFontRenderer;
pub fn getFontRendererFromRenderManager(self: *const Render) ?*FontRenderer {
    return self.render_manager.getFontRenderer();
}
