const std = @import("std");

const java = @import("java");

const int = java.int;
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Item = @import("../item/Item.zig");
const ItemMap = @import("../item/ItemMap.zig");
const ItemStack = @import("../item/ItemStack.zig");
const Items = @import("../item/Items.zig");
const MapData = @import("../mapdata/MapData.zig");
const MathHelper = @import("../util/MathHelper.zig");
const MapItemRenderer = @import("MapItemRenderer.zig");
const Minecraft = @import("Minecraft.zig");
const RenderBlocks = @import("RenderBlocks.zig");
const RenderHelper = @import("RenderHelper.zig");
const RenderManager = @import("RenderManager.zig");
const RenderPlayer = @import("RenderPlayer.zig");
const Tessellator = @import("Tessellator.zig");

const ItemRenderer = @This();

const pi_f: f32 = @floatCast(std.math.pi);

const gl11 = @import("GL11.zig");

pub const GL11 = struct {
    pub const GL_ALPHA_TEST: i32 = 3008;
    pub const GL_BLEND: i32 = 3042;
    pub const GL_TEXTURE_2D: i32 = 3553;
    pub const GL_SRC_ALPHA: i32 = 770;
    pub const GL_ONE_MINUS_SRC_ALPHA: i32 = 771;
    // GL12
    pub const GL_RESCALE_NORMAL: i32 = 32826;

    pub const GlCall = union(enum) {
        enable: i32,
        disable: i32,
        push_matrix,
        pop_matrix,
        translatef: [3]f32,
        rotatef: [4]f32,
        scalef: [3]f32,
        bind_texture: [2]i32,
        blend_func: [2]i32,
        normal3f: [3]f32,
        color4f: [4]f32,
    };

    // Receives the calls in place of the GL context.
    pub var sink: ?*const fn (GlCall) void = null;

    fn emit(call: GlCall) void {
        const f = GL11.sink orelse {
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
        emit(.{ .bind_texture = .{ target, texture } });
    }
    fn glBlendFunc(src: i32, dst: i32) void {
        emit(.{ .blend_func = .{ src, dst } });
    }
    fn glNormal3f(x: f32, y: f32, z: f32) void {
        emit(.{ .normal3f = .{ x, y, z } });
    }
    fn glColor4f(r: f32, g: f32, b: f32, a: f32) void {
        emit(.{ .color4f = .{ r, g, b, a } });
    }
};

// Lets the EntityRenderer test record the calls instead of drawing.
pub const Call = union(enum) {
    update_equipped_item,
    render_item_in_first_person: f32,
    render_overlays: f32,
};
pub var sink: ?*const fn (Call) void = null;

// Lets a test stand in for RenderPlayer.drawFirstPersonHand.
pub var draw_first_person_hand: ?*const fn (*EntityPlayer) void = null;
// Lets the renderer tests record renderItem instead of drawing.
pub var render_item_hook: ?*const fn (*EntityLiving, *ItemStack) void = null;
// Replaces MapItemRenderer.func_28157_a, whose output its own fixture covers.
pub var draw_map_hook: ?*const fn (*const MapData) void = null;

mc: *Minecraft = undefined,
item_to_render: ?*ItemStack = null,
equipped_progress: f32 = 0.0,
prev_equipped_progress: f32 = 0.0,
render_blocks_instance: RenderBlocks = RenderBlocks.initEmpty(),
map_item_renderer: MapItemRenderer = undefined, // java: field_28131_f
field_20099_f: i32 = -1,

/// java: ItemRenderer.<init>(LMinecraft;)V
pub fn init(mc: *Minecraft) ItemRenderer {
    return .{
        .mc = mc,
        .map_item_renderer = .init(&mc.font_renderer, mc.game_settings, &mc.render_engine),
    };
}

fn bindNamed(self: *ItemRenderer, name: []const u8) void {
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, self.mc.render_engine.getTexture(name));
}

fn bindSkin(self: *ItemRenderer) void {
    const entity = oop.cast(Entity, self.mc.the_player.?);
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, self.mc.render_engine.getTextureForDownloadableImage(entity.skin_url orelse "", oop.virtual(Entity, "getEntityTexture", entity, .{})));
}

fn drawFirstPersonHand(self: *ItemRenderer) void {
    const player = self.mc.the_player.?;
    if (draw_first_person_hand) |draw| return draw(player);
    const render = RenderManager.instance.getEntityRenderObject(oop.cast(Entity, player)).?;
    oop.cast(RenderPlayer, render).drawFirstPersonHand();
}

fn brightness(living: *EntityLiving, partial: f32) f32 {
    return oop.virtual(Entity, "getEntityBrightness", oop.cast(Entity, living), .{partial});
}

/// java: ItemRenderer.renderItem(LEntityLiving;LItemStack;)V
pub fn renderItem(self: *ItemRenderer, var1: *EntityLiving, var2: *ItemStack) void {
    if (render_item_hook) |f| return f(var1, var2);
    GL11.glPushMatrix();
    if (var2.item_id < 256 and RenderBlocks.renderItemIn3d(oop.virtual(Block, "getRenderType", Block.blocksList[@intCast(var2.item_id)].?, .{}))) {
        self.bindNamed("/terrain.png");
        const block = Block.blocksList[@intCast(var2.item_id)].?;
        const damage = var2.getItemDamage();
        self.render_blocks_instance.renderBlockOnInventory(block, damage, brightness(var1, 1.0));
    } else {
        if (var2.item_id < 256) {
            self.bindNamed("/terrain.png");
        } else {
            self.bindNamed("/gui/items.png");
        }

        const var3 = &Tessellator.instance;
        const var4: i32 = oop.virtual(EntityLiving, "getItemIcon", var1, .{var2});
        const column: i32 = int.irem(var4, 16) *% 16;
        const row: i32 = int.idiv(var4, 16) *% 16;
        const var5 = (@as(f32, @floatFromInt(column)) + 0.0) / 256.0;
        const var6 = (@as(f32, @floatFromInt(column)) + 15.99) / 256.0;
        const var7 = (@as(f32, @floatFromInt(row)) + 0.0) / 256.0;
        const var8 = (@as(f32, @floatFromInt(row)) + 15.99) / 256.0;
        const var9: f32 = 1.0;
        const var10: f32 = 0.0;
        const var11: f32 = 0.3;
        GL11.glEnable(GL11.GL_RESCALE_NORMAL);
        GL11.glTranslatef(-var10, -var11, 0.0);
        const var12: f32 = 1.5;
        GL11.glScalef(var12, var12, var12);
        GL11.glRotatef(50.0, 0.0, 1.0, 0.0);
        GL11.glRotatef(335.0, 0.0, 0.0, 1.0);
        GL11.glTranslatef(-@as(f32, 15.0 / 16.0), -@as(f32, 1.0 / 16.0), 0.0);
        const var13: f32 = 1.0 / 16.0;
        const back: f64 = @as(f32, 0.0) - var13;
        var3.startDrawingQuads();
        var3.setNormal(0.0, 0.0, 1.0);
        var3.addVertexWithUV(0.0, 0.0, 0.0, var6, var8);
        var3.addVertexWithUV(var9, 0.0, 0.0, var5, var8);
        var3.addVertexWithUV(var9, 1.0, 0.0, var5, var7);
        var3.addVertexWithUV(0.0, 1.0, 0.0, var6, var7);
        var3.draw();
        var3.startDrawingQuads();
        var3.setNormal(0.0, 0.0, -1.0);
        var3.addVertexWithUV(0.0, 1.0, back, var6, var7);
        var3.addVertexWithUV(var9, 1.0, back, var5, var7);
        var3.addVertexWithUV(var9, 0.0, back, var5, var8);
        var3.addVertexWithUV(0.0, 0.0, back, var6, var8);
        var3.draw();
        var3.startDrawingQuads();
        var3.setNormal(-1.0, 0.0, 0.0);

        for (0..16) |i| {
            const var15 = @as(f32, @floatFromInt(i)) / 16.0;
            const var16 = var6 + (var5 - var6) * var15 - 0.001953125;
            const var17 = var9 * var15;
            var3.addVertexWithUV(var17, 0.0, back, var16, var8);
            var3.addVertexWithUV(var17, 0.0, 0.0, var16, var8);
            var3.addVertexWithUV(var17, 1.0, 0.0, var16, var7);
            var3.addVertexWithUV(var17, 1.0, back, var16, var7);
        }

        var3.draw();
        var3.startDrawingQuads();
        var3.setNormal(1.0, 0.0, 0.0);

        for (0..16) |i| {
            const var15 = @as(f32, @floatFromInt(i)) / 16.0;
            const var16 = var6 + (var5 - var6) * var15 - 0.001953125;
            const var17 = var9 * var15 + 1.0 / 16.0;
            var3.addVertexWithUV(var17, 1.0, back, var16, var7);
            var3.addVertexWithUV(var17, 1.0, 0.0, var16, var7);
            var3.addVertexWithUV(var17, 0.0, 0.0, var16, var8);
            var3.addVertexWithUV(var17, 0.0, back, var16, var8);
        }

        var3.draw();
        var3.startDrawingQuads();
        var3.setNormal(0.0, 1.0, 0.0);

        for (0..16) |i| {
            const var15 = @as(f32, @floatFromInt(i)) / 16.0;
            const var16 = var8 + (var7 - var8) * var15 - 0.001953125;
            const var17 = var9 * var15 + 1.0 / 16.0;
            var3.addVertexWithUV(0.0, var17, 0.0, var6, var16);
            var3.addVertexWithUV(var9, var17, 0.0, var5, var16);
            var3.addVertexWithUV(var9, var17, back, var5, var16);
            var3.addVertexWithUV(0.0, var17, back, var6, var16);
        }

        var3.draw();
        var3.startDrawingQuads();
        var3.setNormal(0.0, -1.0, 0.0);

        for (0..16) |i| {
            const var15 = @as(f32, @floatFromInt(i)) / 16.0;
            const var16 = var8 + (var7 - var8) * var15 - 0.001953125;
            const var17 = var9 * var15;
            var3.addVertexWithUV(var9, var17, 0.0, var5, var16);
            var3.addVertexWithUV(0.0, var17, 0.0, var6, var16);
            var3.addVertexWithUV(0.0, var17, back, var6, var16);
            var3.addVertexWithUV(var9, var17, back, var5, var16);
        }

        var3.draw();
        GL11.glDisable(GL11.GL_RESCALE_NORMAL);
    }

    GL11.glPopMatrix();
}

/// java: ItemRenderer.renderItemInFirstPerson(F)V
pub fn renderItemInFirstPerson(self: *ItemRenderer, var1: f32) void {
    if (sink) |f| return f(.{ .render_item_in_first_person = var1 });
    const var2 = self.prev_equipped_progress + (self.equipped_progress - self.prev_equipped_progress) * var1;
    const var3 = self.mc.the_player.?;
    const living = oop.cast(EntityLiving, var3);
    const entity = oop.cast(Entity, var3);
    const var4 = entity.prev_rotation_pitch + (entity.rotation_pitch - entity.prev_rotation_pitch) * var1;
    GL11.glPushMatrix();
    GL11.glRotatef(var4, 1.0, 0.0, 0.0);
    GL11.glRotatef(entity.prev_rotation_yaw + (entity.rotation_yaw - entity.prev_rotation_yaw) * var1, 0.0, 1.0, 0.0);
    RenderHelper.enableStandardItemLighting();
    GL11.glPopMatrix();
    const var5 = self.item_to_render;
    const var6 = self.mc.the_world.?.getLightBrightness(MathHelper.floorDouble(entity.pos_x), MathHelper.floorDouble(entity.pos_y), MathHelper.floorDouble(entity.pos_z));
    if (var5) |stack| {
        const var7: i32 = oop.virtual(Item, "getColorFromDamage", Item.itemsList[@intCast(stack.item_id)].?, .{stack.getItemDamage()});
        const red = @as(f32, @floatFromInt((var7 >> 16) & 255)) / 255.0;
        const green = @as(f32, @floatFromInt((var7 >> 8) & 255)) / 255.0;
        const blue = @as(f32, @floatFromInt(var7 & 255)) / 255.0;
        GL11.glColor4f(var6 * red, var6 * green, var6 * blue, 1.0);
    } else {
        GL11.glColor4f(var6, var6, var6, 1.0);
    }

    if (var5 != null and var5.?.item_id == Items.id.mapItem) {
        GL11.glPushMatrix();
        const var14: f32 = 0.8;
        var var8 = living.getSwingProgress(var1);
        var var9 = MathHelper.sin(var8 * pi_f);
        var var10 = MathHelper.sin(MathHelper.sqrtFloat(var8) * pi_f);
        GL11.glTranslatef(-var10 * 0.4, MathHelper.sin(MathHelper.sqrtFloat(var8) * pi_f * 2.0) * 0.2, -var9 * 0.2);
        var8 = 1.0 - var4 / 45.0 + 0.1;
        if (var8 < 0.0) {
            var8 = 0.0;
        }

        if (var8 > 1.0) {
            var8 = 1.0;
        }

        var8 = -MathHelper.cos(var8 * pi_f) * 0.5 + 0.5;
        GL11.glTranslatef(0.0, 0.0 * var14 - (1.0 - var2) * 1.2 - var8 * 0.5 + 0.04, -0.9 * var14);
        GL11.glRotatef(90.0, 0.0, 1.0, 0.0);
        GL11.glRotatef(var8 * -85.0, 0.0, 0.0, 1.0);
        GL11.glEnable(GL11.GL_RESCALE_NORMAL);
        self.bindSkin();

        var var17: i32 = 0;
        while (var17 < 2) : (var17 += 1) {
            const var21 = var17 * 2 - 1;
            GL11.glPushMatrix();
            GL11.glTranslatef(-@as(f32, 0.0), -0.6, 1.1 * @as(f32, @floatFromInt(var21)));
            GL11.glRotatef(@floatFromInt(-45 * var21), 1.0, 0.0, 0.0);
            GL11.glRotatef(-90.0, 0.0, 0.0, 1.0);
            GL11.glRotatef(59.0, 0.0, 0.0, 1.0);
            GL11.glRotatef(@floatFromInt(-65 * var21), 0.0, 1.0, 0.0);
            const var13: f32 = 1.0;
            GL11.glScalef(var13, var13, var13);
            self.drawFirstPersonHand();
            GL11.glPopMatrix();
        }

        var9 = living.getSwingProgress(var1);
        var10 = MathHelper.sin(var9 * var9 * pi_f);
        const var18 = MathHelper.sin(MathHelper.sqrtFloat(var9) * pi_f);
        GL11.glRotatef(-var10 * 20.0, 0.0, 1.0, 0.0);
        GL11.glRotatef(-var18 * 20.0, 0.0, 0.0, 1.0);
        GL11.glRotatef(-var18 * 80.0, 1.0, 0.0, 0.0);
        var9 = 0.38;
        GL11.glScalef(var9, var9, var9);
        GL11.glRotatef(90.0, 0.0, 1.0, 0.0);
        GL11.glRotatef(180.0, 0.0, 0.0, 1.0);
        GL11.glTranslatef(-1.0, -1.0, 0.0);
        var10 = 0.015625;
        GL11.glScalef(var10, var10, var10);
        self.mc.render_engine.bindTexture(self.mc.render_engine.getTexture("/misc/mapbg.png"));
        const var19 = &Tessellator.instance;
        GL11.glNormal3f(0.0, 0.0, -1.0);
        var19.startDrawingQuads();
        const var20: i32 = 7;
        const low: f64 = @floatFromInt(0 - var20);
        const high: f64 = @floatFromInt(128 + var20);
        var19.addVertexWithUV(low, high, 0.0, 0.0, 1.0);
        var19.addVertexWithUV(high, high, 0.0, 1.0, 1.0);
        var19.addVertexWithUV(high, low, 0.0, 1.0, 0.0);
        var19.addVertexWithUV(low, low, 0.0, 0.0, 0.0);
        var19.draw();
        const map = oop.cast(ItemMap, Item.itemsList[@intCast(Items.id.mapItem)].?);
        const var22 = map.func_28012_a(var5.?, self.mc.the_world.?);
        if (draw_map_hook) |f| {
            f(var22);
        } else {
            self.map_item_renderer.func_28157_a(self.mc.the_player, &self.mc.render_engine, var22);
        }
        GL11.glPopMatrix();
    } else if (var5) |stack| {
        GL11.glPushMatrix();
        const var14: f32 = 0.8;
        var var8 = living.getSwingProgress(var1);
        var var9 = MathHelper.sin(var8 * pi_f);
        var var10 = MathHelper.sin(MathHelper.sqrtFloat(var8) * pi_f);
        GL11.glTranslatef(-var10 * 0.4, MathHelper.sin(MathHelper.sqrtFloat(var8) * pi_f * 2.0) * 0.2, -var9 * 0.2);
        GL11.glTranslatef(0.7 * var14, -0.65 * var14 - (1.0 - var2) * 0.6, -0.9 * var14);
        GL11.glRotatef(45.0, 0.0, 1.0, 0.0);
        GL11.glEnable(GL11.GL_RESCALE_NORMAL);
        var8 = living.getSwingProgress(var1);
        var9 = MathHelper.sin(var8 * var8 * pi_f);
        var10 = MathHelper.sin(MathHelper.sqrtFloat(var8) * pi_f);
        GL11.glRotatef(-var9 * 20.0, 0.0, 1.0, 0.0);
        GL11.glRotatef(-var10 * 20.0, 0.0, 0.0, 1.0);
        GL11.glRotatef(-var10 * 80.0, 1.0, 0.0, 0.0);
        var8 = 0.4;
        GL11.glScalef(var8, var8, var8);
        if (oop.virtual(Item, "shouldRotateAroundWhenRendering", stack.getItem(), .{})) {
            GL11.glRotatef(180.0, 0.0, 1.0, 0.0);
        }

        self.renderItem(living, stack);
        GL11.glPopMatrix();
    } else {
        GL11.glPushMatrix();
        const var14: f32 = 0.8;
        var var8 = living.getSwingProgress(var1);
        var var9 = MathHelper.sin(var8 * pi_f);
        var var10 = MathHelper.sin(MathHelper.sqrtFloat(var8) * pi_f);
        GL11.glTranslatef(-var10 * 0.3, MathHelper.sin(MathHelper.sqrtFloat(var8) * pi_f * 2.0) * 0.4, -var9 * 0.4);
        GL11.glTranslatef(0.8 * var14, -@as(f32, 12.0 / 16.0) * var14 - (1.0 - var2) * 0.6, -0.9 * var14);
        GL11.glRotatef(45.0, 0.0, 1.0, 0.0);
        GL11.glEnable(GL11.GL_RESCALE_NORMAL);
        var8 = living.getSwingProgress(var1);
        var9 = MathHelper.sin(var8 * var8 * pi_f);
        var10 = MathHelper.sin(MathHelper.sqrtFloat(var8) * pi_f);
        GL11.glRotatef(var10 * 70.0, 0.0, 1.0, 0.0);
        GL11.glRotatef(-var9 * 20.0, 0.0, 0.0, 1.0);
        self.bindSkin();
        GL11.glTranslatef(-1.0, 3.6, 3.5);
        GL11.glRotatef(120.0, 0.0, 0.0, 1.0);
        GL11.glRotatef(200.0, 1.0, 0.0, 0.0);
        GL11.glRotatef(-135.0, 0.0, 1.0, 0.0);
        GL11.glScalef(1.0, 1.0, 1.0);
        GL11.glTranslatef(5.6, 0.0, 0.0);
        var10 = 1.0;
        GL11.glScalef(var10, var10, var10);
        self.drawFirstPersonHand();
        GL11.glPopMatrix();
    }

    GL11.glDisable(GL11.GL_RESCALE_NORMAL);
    RenderHelper.disableStandardItemLighting();
}

/// java: ItemRenderer.renderOverlays(F)V
pub fn renderOverlays(self: *ItemRenderer, var1: f32) void {
    if (sink) |f| return f(.{ .render_overlays = var1 });
    GL11.glDisable(GL11.GL_ALPHA_TEST);
    const entity = oop.cast(Entity, self.mc.the_player.?);
    if (entity.isBurning()) {
        self.bindNamed("/terrain.png");
        self.renderFireInFirstPerson(var1);
    }

    if (oop.virtual(Entity, "isEntityInsideOpaqueBlock", entity, .{})) {
        const var2 = MathHelper.floorDouble(entity.pos_x);
        const var3 = MathHelper.floorDouble(entity.pos_y);
        const var4 = MathHelper.floorDouble(entity.pos_z);
        self.bindNamed("/terrain.png");
        const world = self.mc.the_world.?;
        var var6 = world.getBlockId(var2, var3, var4);
        if (world.isBlockNormalCube(var2, var3, var4)) {
            self.renderInsideOfBlock(var1, oop.virtual(Block, "getBlockTextureFromSide", Block.blocksList[@intCast(var6)].?, .{2}));
        } else {
            var var7: i32 = 0;
            while (var7 < 8) : (var7 += 1) {
                const var8 = (@as(f32, @floatFromInt(int.irem(var7 >> 0, 2))) - 0.5) * entity.width * 0.9;
                const var9 = (@as(f32, @floatFromInt(int.irem(var7 >> 1, 2))) - 0.5) * entity.height * 0.2;
                const var10 = (@as(f32, @floatFromInt(int.irem(var7 >> 2, 2))) - 0.5) * entity.width * 0.9;
                const var11 = MathHelper.floorFloat(@as(f32, @floatFromInt(var2)) + var8);
                const var12 = MathHelper.floorFloat(@as(f32, @floatFromInt(var3)) + var9);
                const var13 = MathHelper.floorFloat(@as(f32, @floatFromInt(var4)) + var10);
                if (world.isBlockNormalCube(var11, var12, var13)) {
                    var6 = world.getBlockId(var11, var12, var13);
                }
            }
        }

        if (Block.blocksList[@intCast(var6)]) |block| {
            self.renderInsideOfBlock(var1, oop.virtual(Block, "getBlockTextureFromSide", block, .{2}));
        }
    }

    if (oop.virtual(Entity, "isInsideOfMaterial", entity, .{Material.water})) {
        self.bindNamed("/misc/water.png");
        self.renderWarpedTextureOverlay(var1);
    }

    GL11.glEnable(GL11.GL_ALPHA_TEST);
}

/// java: ItemRenderer.renderInsideOfBlock(FI)V
fn renderInsideOfBlock(self: *ItemRenderer, var1: f32, var2: i32) void {
    const var3 = &Tessellator.instance;
    _ = brightness(oop.cast(EntityLiving, self.mc.the_player.?), var1);
    const var4: f32 = 0.1;
    GL11.glColor4f(var4, var4, var4, 0.5);
    GL11.glPushMatrix();
    const var5: f32 = -1.0;
    const var6: f32 = 1.0;
    const var7: f32 = -1.0;
    const var8: f32 = 1.0;
    const var9: f32 = -0.5;
    const var10: f32 = 0.0078125;
    const column: f32 = @floatFromInt(int.irem(var2, 16));
    const row: f32 = @floatFromInt(int.idiv(var2, 16));
    const var11 = column / 256.0 - var10;
    const var12 = (column + 15.99) / 256.0 + var10;
    const var13 = row / 256.0 - var10;
    const var14 = (row + 15.99) / 256.0 + var10;
    var3.startDrawingQuads();
    var3.addVertexWithUV(var5, var7, var9, var12, var14);
    var3.addVertexWithUV(var6, var7, var9, var11, var14);
    var3.addVertexWithUV(var6, var8, var9, var11, var13);
    var3.addVertexWithUV(var5, var8, var9, var12, var13);
    var3.draw();
    GL11.glPopMatrix();
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
}

/// java: ItemRenderer.renderWarpedTextureOverlay(F)V
fn renderWarpedTextureOverlay(self: *ItemRenderer, var1: f32) void {
    const var2 = &Tessellator.instance;
    const player = self.mc.the_player.?;
    const entity = oop.cast(Entity, player);
    const var3 = brightness(oop.cast(EntityLiving, player), var1);
    GL11.glColor4f(var3, var3, var3, 0.5);
    GL11.glEnable(GL11.GL_BLEND);
    GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
    GL11.glPushMatrix();
    const var4: f32 = 4.0;
    const var5: f32 = -1.0;
    const var6: f32 = 1.0;
    const var7: f32 = -1.0;
    const var8: f32 = 1.0;
    const var9: f32 = -0.5;
    const var10 = -entity.rotation_yaw / 64.0;
    const var11 = entity.rotation_pitch / 64.0;
    var2.startDrawingQuads();
    var2.addVertexWithUV(var5, var7, var9, var4 + var10, var4 + var11);
    var2.addVertexWithUV(var6, var7, var9, @as(f32, 0.0) + var10, var4 + var11);
    var2.addVertexWithUV(var6, var8, var9, @as(f32, 0.0) + var10, @as(f32, 0.0) + var11);
    var2.addVertexWithUV(var5, var8, var9, var4 + var10, @as(f32, 0.0) + var11);
    var2.draw();
    GL11.glPopMatrix();
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    GL11.glDisable(GL11.GL_BLEND);
}

/// java: ItemRenderer.renderFireInFirstPerson(F)V
fn renderFireInFirstPerson(_: *ItemRenderer, _: f32) void {
    const var2 = &Tessellator.instance;
    GL11.glColor4f(1.0, 1.0, 1.0, 0.9);
    GL11.glEnable(GL11.GL_BLEND);
    GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
    const var3: f32 = 1.0;

    var var4: i32 = 0;
    while (var4 < 2) : (var4 += 1) {
        GL11.glPushMatrix();
        const var5 = Block.blocksList[Blocks.id.fire].?.block_index_in_texture +% var4 * 16;
        const var6 = int.ishl(var5 & 15, 4);
        const var7 = var5 & 240;
        const var8 = @as(f32, @floatFromInt(var6)) / 256.0;
        const var9 = (@as(f32, @floatFromInt(var6)) + 15.99) / 256.0;
        const var10 = @as(f32, @floatFromInt(var7)) / 256.0;
        const var11 = (@as(f32, @floatFromInt(var7)) + 15.99) / 256.0;
        const var12 = (@as(f32, 0.0) - var3) / 2.0;
        const var13 = var12 + var3;
        const var14 = @as(f32, 0.0) - var3 / 2.0;
        const var15 = var14 + var3;
        const var16: f32 = -0.5;
        GL11.glTranslatef(@as(f32, @floatFromInt(-(var4 * 2 - 1))) * 0.24, -0.3, 0.0);
        GL11.glRotatef(@as(f32, @floatFromInt(var4 * 2 - 1)) * 10.0, 0.0, 1.0, 0.0);
        var2.startDrawingQuads();
        var2.addVertexWithUV(var12, var14, var16, var9, var11);
        var2.addVertexWithUV(var13, var14, var16, var8, var11);
        var2.addVertexWithUV(var13, var15, var16, var8, var10);
        var2.addVertexWithUV(var12, var15, var16, var9, var10);
        var2.draw();
        GL11.glPopMatrix();
    }

    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    GL11.glDisable(GL11.GL_BLEND);
}

/// java: ItemRenderer.updateEquippedItem()V
pub fn updateEquippedItem(self: *ItemRenderer) void {
    if (sink) |f| return f(.update_equipped_item);
    self.prev_equipped_progress = self.equipped_progress;
    const var1 = self.mc.the_player.?;
    const var2 = var1.inventory.getCurrentItem();
    var var4 = self.field_20099_f == var1.inventory.current_item and var2 == self.item_to_render;
    if (self.item_to_render == null and var2 == null) {
        var4 = true;
    }

    if (var2 != null and self.item_to_render != null and var2 != self.item_to_render and var2.?.item_id == self.item_to_render.?.item_id and var2.?.getItemDamage() == self.item_to_render.?.getItemDamage()) {
        self.item_to_render = var2;
        var4 = true;
    }

    const var5: f32 = 0.4;
    const var6: f32 = if (var4) 1.0 else 0.0;
    var var7 = var6 - self.equipped_progress;
    if (var7 < -var5) {
        var7 = -var5;
    }

    if (var7 > var5) {
        var7 = var5;
    }

    self.equipped_progress += var7;
    if (self.equipped_progress < 0.1) {
        self.item_to_render = var2;
        self.field_20099_f = var1.inventory.current_item;
    }
}

/// java: ItemRenderer.func_9449_b()V
pub fn func_9449_b(self: *ItemRenderer) void {
    self.equipped_progress = 0.0;
}

/// java: ItemRenderer.func_9450_c()V
pub fn func_9450_c(self: *ItemRenderer) void {
    self.equipped_progress = 0.0;
}
