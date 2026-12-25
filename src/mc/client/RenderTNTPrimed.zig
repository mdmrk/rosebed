const java = @import("java");

const int = java.int;
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Entity = @import("../entity/Entity.zig");
const EntityTNTPrimed = @import("../entity/EntityTNTPrimed.zig");
const Render = @import("Render.zig");
const RenderBlocks = @import("RenderBlocks.zig");

const GL11 = Render.GL11;

const RenderTNTPrimed = @This();

pub const Base = Render;

base: Render,
block_renderer: RenderBlocks,

/// java: RenderTNTPrimed.<init>()V
pub fn init() RenderTNTPrimed {
    var self: RenderTNTPrimed = .{ .base = .init(), .block_renderer = .initEmpty() };
    self.base.kind = .render_tnt_primed;
    self.base.shadow_size = 0.5;
    return self;
}

/// java: RenderTNTPrimed.func_153_a(LEntityTNTPrimed;DDDFF)V
pub fn func_153_a(self: *RenderTNTPrimed, var1: *EntityTNTPrimed, var2: f64, var4: f64, var6: f64, _: f32, var9: f32) void {
    GL11.glPushMatrix();
    GL11.glTranslatef(@floatCast(var2), @floatCast(var4), @floatCast(var6));
    const fuse: f32 = @floatFromInt(var1.fuse);
    if (fuse - var9 + 1.0 < 10.0) {
        var var10: f32 = 1.0 - (fuse - var9 + 1.0) / 10.0;
        if (var10 < 0.0) {
            var10 = 0.0;
        }

        if (var10 > 1.0) {
            var10 = 1.0;
        }

        var10 *= var10;
        var10 *= var10;
        const var11: f32 = 1.0 + var10 * 0.3;
        GL11.glScalef(var11, var11, var11);
    }

    const var10: f32 = (1.0 - (fuse - var9 + 1.0) / 100.0) * 0.8;
    self.base.loadTexture("/terrain.png");
    self.block_renderer.renderBlockOnInventory(Block.blocksList[Blocks.id.tnt].?, 0, oop.virtual(Entity, "getEntityBrightness", &var1.base, .{var9}));
    if (int.irem(int.idiv(var1.fuse, 5), 2) == 0) {
        GL11.glDisable(GL11.GL_TEXTURE_2D);
        GL11.glDisable(GL11.GL_LIGHTING);
        GL11.glEnable(GL11.GL_BLEND);
        GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_DST_ALPHA);
        GL11.glColor4f(1.0, 1.0, 1.0, var10);
        self.block_renderer.renderBlockOnInventory(Block.blocksList[Blocks.id.tnt].?, 0, 1.0);
        GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
        GL11.glDisable(GL11.GL_BLEND);
        GL11.glEnable(GL11.GL_LIGHTING);
        GL11.glEnable(GL11.GL_TEXTURE_2D);
    }

    GL11.glPopMatrix();
}

/// java: RenderTNTPrimed.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderTNTPrimed, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.func_153_a(oop.cast(EntityTNTPrimed, var1), var2, var4, var6, var8, var9);
}
