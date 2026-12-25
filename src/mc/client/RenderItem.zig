const std = @import("std");

const java = @import("java");

const int = java.int;
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Entity = @import("../entity/Entity.zig");
const EntityItem = @import("../entity/EntityItem.zig");
const Item = @import("../item/Item.zig");
const ItemStack = @import("../item/ItemStack.zig");
const MathHelper = @import("../util/MathHelper.zig");
const FontRenderer = @import("FontRenderer.zig");
const Render = @import("Render.zig");
const RenderBlocks = @import("RenderBlocks.zig");
const RenderEngine = @import("RenderEngine.zig");
const Tessellator = @import("Tessellator.zig");

const GL11 = Render.GL11;

const RenderItem = @This();

pub const Base = Render;

base: Render,
render_blocks: RenderBlocks,
// Reseeded before every use, so the seed of Java's `new Random()` is never seen.
random: java.Random = .init(0),
field_27004_a: bool = true,

/// java: RenderItem.<init>()V
pub fn init() RenderItem {
    var self: RenderItem = .{ .base = .init(), .render_blocks = .initEmpty() };
    self.base.kind = .render_item;
    self.base.shadow_size = 0.15;
    self.base.field_194_c = 12.0 / 16.0;
    return self;
}

/// java: RenderItem.doRenderItem(LEntityItem;DDDFF)V
pub fn doRenderItem(self: *RenderItem, var1: *EntityItem, var2: f64, var4: f64, var6: f64, _: f32, var9: f32) void {
    self.random.setSeed(187);
    const var10 = &var1.item;
    GL11.glPushMatrix();
    const age: f32 = @floatFromInt(var1.age);
    const var11: f32 = MathHelper.sin((age + var9) / 10.0 + var1.field_804_d) * 0.1 + 0.1;
    const var12: f32 = ((age + var9) / 20.0 + var1.field_804_d) * (@as(f32, 180.0) / @as(f32, std.math.pi));
    var var13: i32 = 1;
    if (var1.item.stack_size > 1) {
        var13 = 2;
    }

    if (var1.item.stack_size > 5) {
        var13 = 3;
    }

    if (var1.item.stack_size > 20) {
        var13 = 4;
    }

    GL11.glTranslatef(@floatCast(var2), @as(f32, @floatCast(var4)) + var11, @floatCast(var6));
    GL11.glEnable(GL11.GL_RESCALE_NORMAL);
    if (var10.item_id < 256 and RenderBlocks.renderItemIn3d(oop.virtual(Block, "getRenderType", blockAt(var10.item_id), .{}))) {
        GL11.glRotatef(var12, 0.0, 1.0, 0.0);
        self.base.loadTexture("/terrain.png");
        var var28: f32 = 0.25;
        if (!oop.virtual(Block, "renderAsNormalBlock", blockAt(var10.item_id), .{}) and var10.item_id != Blocks.id.stairSingle and oop.virtual(Block, "getRenderType", blockAt(var10.item_id), .{}) != 16) {
            var28 = 0.5;
        }

        GL11.glScalef(var28, var28, var28);

        var var29: i32 = 0;
        while (var29 < var13) : (var29 += 1) {
            GL11.glPushMatrix();
            if (var29 > 0) {
                const var16 = (self.random.nextFloat() * 2.0 - 1.0) * 0.2 / var28;
                const var17 = (self.random.nextFloat() * 2.0 - 1.0) * 0.2 / var28;
                const var18 = (self.random.nextFloat() * 2.0 - 1.0) * 0.2 / var28;
                GL11.glTranslatef(var16, var17, var18);
            }

            self.render_blocks.renderBlockOnInventory(blockAt(var10.item_id), var10.getItemDamage(), oop.virtual(Entity, "getEntityBrightness", &var1.base, .{var9}));
            GL11.glPopMatrix();
        }
    } else {
        GL11.glScalef(0.5, 0.5, 0.5);
        const var14 = var10.getIconIndex();
        if (var10.item_id < 256) {
            self.base.loadTexture("/terrain.png");
        } else {
            self.base.loadTexture("/gui/items.png");
        }

        const var15 = &Tessellator.instance;
        const var16 = texel(int.irem(var14, 16) *% 16 +% 0);
        const var17 = texel(int.irem(var14, 16) *% 16 +% 16);
        const var18 = texel(int.idiv(var14, 16) *% 16 +% 0);
        const var19 = texel(int.idiv(var14, 16) *% 16 +% 16);
        const var20: f32 = 1.0;
        const var21: f32 = 0.5;
        const var22: f32 = 0.25;
        if (self.field_27004_a) {
            const color = colorFromDamage(var10.item_id, var10.getItemDamage());
            const var24 = channel(color, 16);
            const var25 = channel(color, 8);
            const var26 = channel(color, 0);
            const var27 = oop.virtual(Entity, "getEntityBrightness", &var1.base, .{var9});
            GL11.glColor4f(var24 * var27, var25 * var27, var26 * var27, 1.0);
        }

        var var23: i32 = 0;
        while (var23 < var13) : (var23 += 1) {
            GL11.glPushMatrix();
            if (var23 > 0) {
                const var24 = (self.random.nextFloat() * 2.0 - 1.0) * 0.3;
                const var25 = (self.random.nextFloat() * 2.0 - 1.0) * 0.3;
                const var26 = (self.random.nextFloat() * 2.0 - 1.0) * 0.3;
                GL11.glTranslatef(var24, var25, var26);
            }

            GL11.glRotatef(180.0 - self.base.render_manager.player_view_y, 0.0, 1.0, 0.0);
            var15.startDrawingQuads();
            var15.setNormal(0.0, 1.0, 0.0);
            var15.addVertexWithUV(@as(f32, 0.0) - var21, @as(f32, 0.0) - var22, 0.0, var16, var19);
            var15.addVertexWithUV(var20 - var21, @as(f32, 0.0) - var22, 0.0, var17, var19);
            var15.addVertexWithUV(var20 - var21, @as(f32, 1.0) - var22, 0.0, var17, var18);
            var15.addVertexWithUV(@as(f32, 0.0) - var21, @as(f32, 1.0) - var22, 0.0, var16, var18);
            var15.draw();
            GL11.glPopMatrix();
        }
    }

    GL11.glDisable(GL11.GL_RESCALE_NORMAL);
    GL11.glPopMatrix();
}

/// java: RenderItem.drawItemIntoGui(LFontRenderer;LRenderEngine;IIIII)V
pub fn drawItemIntoGui(self: *RenderItem, _: *FontRenderer, var2: *RenderEngine, var3: i32, var4: i32, var5: i32, var6: i32, var7: i32) void {
    if (var3 < 256 and RenderBlocks.renderItemIn3d(oop.virtual(Block, "getRenderType", blockAt(var3), .{}))) {
        var2.bindTexture(var2.getTexture("/terrain.png"));
        const var14 = blockAt(var3);
        GL11.glPushMatrix();
        GL11.glTranslatef(@floatFromInt(var6 -% 2), @floatFromInt(var7 +% 3), -3.0);
        GL11.glScalef(10.0, 10.0, 10.0);
        GL11.glTranslatef(1.0, 0.5, 1.0);
        GL11.glScalef(1.0, 1.0, -1.0);
        GL11.glRotatef(210.0, 1.0, 0.0, 0.0);
        GL11.glRotatef(45.0, 0.0, 1.0, 0.0);
        const var15 = colorFromDamage(var3, var4);
        const var11 = channel(var15, 16);
        const var12 = channel(var15, 8);
        const var13 = channel(var15, 0);
        if (self.field_27004_a) {
            GL11.glColor4f(var11, var12, var13, 1.0);
        }

        GL11.glRotatef(-90.0, 0.0, 1.0, 0.0);
        self.render_blocks.field_31088_b = self.field_27004_a;
        self.render_blocks.renderBlockOnInventory(var14, var4, 1.0);
        self.render_blocks.field_31088_b = true;
        GL11.glPopMatrix();
    } else if (var5 >= 0) {
        GL11.glDisable(GL11.GL_LIGHTING);
        if (var3 < 256) {
            var2.bindTexture(var2.getTexture("/terrain.png"));
        } else {
            var2.bindTexture(var2.getTexture("/gui/items.png"));
        }

        const var8 = colorFromDamage(var3, var4);
        const var9 = channel(var8, 16);
        const var10 = channel(var8, 8);
        const var11 = channel(var8, 0);
        if (self.field_27004_a) {
            GL11.glColor4f(var9, var10, var11, 1.0);
        }

        self.renderTexturedQuad(var6, var7, int.irem(var5, 16) *% 16, int.idiv(var5, 16) *% 16, 16, 16);
        GL11.glEnable(GL11.GL_LIGHTING);
    }

    GL11.glEnable(GL11.GL_CULL_FACE);
}

/// java: RenderItem.renderItemIntoGUI(LFontRenderer;LRenderEngine;LItemStack;II)V
pub fn renderItemIntoGUI(self: *RenderItem, var1: *FontRenderer, var2: *RenderEngine, stack: ?*ItemStack, var4: i32, var5: i32) void {
    if (stack) |var3| {
        self.drawItemIntoGui(var1, var2, var3.item_id, var3.getItemDamage(), var3.getIconIndex(), var4, var5);
    }
}

/// java: RenderItem.renderItemOverlayIntoGUI(LFontRenderer;LRenderEngine;LItemStack;II)V
pub fn renderItemOverlayIntoGUI(self: *RenderItem, var1: *FontRenderer, _: *RenderEngine, stack: ?*ItemStack, var4: i32, var5: i32) void {
    if (stack) |var3| {
        if (var3.stack_size > 1) {
            var buf: [12]u8 = undefined;
            const var6 = std.fmt.bufPrint(&buf, "{d}", .{var3.stack_size}) catch unreachable;
            GL11.glDisable(GL11.GL_LIGHTING);
            GL11.glDisable(GL11.GL_DEPTH_TEST);
            var1.drawStringWithShadow(var6, var4 +% 19 -% 2 -% var1.getStringWidth(var6), var5 +% 6 +% 3, 16777215);
            GL11.glEnable(GL11.GL_LIGHTING);
            GL11.glEnable(GL11.GL_DEPTH_TEST);
        }

        if (var3.isItemDamaged()) {
            const used: f64 = @floatFromInt(var3.getItemDamageForDisplay());
            const max: f64 = @floatFromInt(var3.getMaxDamage());
            const var11 = int.l2i(java.Math.round(13.0 - used * 13.0 / max));
            const var7 = int.l2i(java.Math.round(255.0 - used * 255.0 / max));
            GL11.glDisable(GL11.GL_LIGHTING);
            GL11.glDisable(GL11.GL_DEPTH_TEST);
            GL11.glDisable(GL11.GL_TEXTURE_2D);
            const var8 = &Tessellator.instance;
            const var9 = int.ishl(255 -% var7, 16) | int.ishl(var7, 8);
            const var10 = int.ishl(int.idiv(255 -% var7, 4), 16) | 16128;
            self.renderQuad(var8, var4 +% 2, var5 +% 13, 13, 2, 0);
            self.renderQuad(var8, var4 +% 2, var5 +% 13, 12, 1, var10);
            self.renderQuad(var8, var4 +% 2, var5 +% 13, var11, 1, var9);
            GL11.glEnable(GL11.GL_TEXTURE_2D);
            GL11.glEnable(GL11.GL_LIGHTING);
            GL11.glEnable(GL11.GL_DEPTH_TEST);
            GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
        }
    }
}

/// java: RenderItem.renderQuad(LTessellator;IIIII)V
fn renderQuad(_: *RenderItem, var1: *Tessellator, var2: i32, var3: i32, var4: i32, var5: i32, var6: i32) void {
    var1.startDrawingQuads();
    var1.setColorOpaque_I(var6);
    var1.addVertex(d(var2 +% 0), d(var3 +% 0), 0.0);
    var1.addVertex(d(var2 +% 0), d(var3 +% var5), 0.0);
    var1.addVertex(d(var2 +% var4), d(var3 +% var5), 0.0);
    var1.addVertex(d(var2 +% var4), d(var3 +% 0), 0.0);
    var1.draw();
}

/// java: RenderItem.renderTexturedQuad(IIIIII)V
pub fn renderTexturedQuad(_: *RenderItem, var1: i32, var2: i32, var3: i32, var4: i32, var5: i32, var6: i32) void {
    const var7: f32 = 0.0;
    const var8: f32 = 0.00390625;
    const var9: f32 = 0.00390625;
    const var10 = &Tessellator.instance;
    var10.startDrawingQuads();
    var10.addVertexWithUV(d(var1 +% 0), d(var2 +% var6), var7, f(var3 +% 0) * var8, f(var4 +% var6) * var9);
    var10.addVertexWithUV(d(var1 +% var5), d(var2 +% var6), var7, f(var3 +% var5) * var8, f(var4 +% var6) * var9);
    var10.addVertexWithUV(d(var1 +% var5), d(var2 +% 0), var7, f(var3 +% var5) * var8, f(var4 +% 0) * var9);
    var10.addVertexWithUV(d(var1 +% 0), d(var2 +% 0), var7, f(var3 +% 0) * var8, f(var4 +% 0) * var9);
    var10.draw();
}

/// java: RenderItem.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderItem, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.doRenderItem(oop.cast(EntityItem, var1), var2, var4, var6, var8, var9);
}

fn blockAt(id: i32) *Block {
    return Block.blocksList[@intCast(id)].?;
}

fn colorFromDamage(id: i32, damage: i32) i32 {
    return oop.virtual(Item, "getColorFromDamage", Item.itemsList[@intCast(id)].?, .{damage});
}

fn channel(color: i32, shift: i32) f32 {
    return f(int.ishr(color, shift) & 255) / 255.0;
}

fn texel(v: i32) f32 {
    return f(v) / 256.0;
}

fn f(v: i32) f32 {
    return @floatFromInt(v);
}

fn d(v: i32) f64 {
    return @floatFromInt(v);
}
