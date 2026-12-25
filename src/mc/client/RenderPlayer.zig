const std = @import("std");

const java = @import("java");

const int = java.int;
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const EntityPlayerSP = @import("../entity/EntityPlayerSP.zig");
const Item = @import("../item/Item.zig");
const ItemArmor = @import("../item/ItemArmor.zig");
const ItemStack = @import("../item/ItemStack.zig");
const Items = @import("../item/Items.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Minecraft = @import("Minecraft.zig");
const ModelBase = @import("ModelBase.zig");
const ModelBiped = @import("ModelBiped.zig");
const Render = @import("Render.zig");
const RenderBlocks = @import("RenderBlocks.zig");
const RenderLiving = @import("RenderLiving.zig");
const Tessellator = @import("Tessellator.zig");

const GL11 = Render.GL11;

const RenderPlayer = @This();
const pi_f: f32 = @floatCast(std.math.pi);

pub const Base = RenderLiving;

base: RenderLiving,
model_biped_main: *ModelBiped,
model_armor_chestplate: *ModelBiped,
model_armor: *ModelBiped,

/// java: RenderPlayer.<clinit>()V
const armorFilenamePrefix = [_][]const u8{ "cloth", "chain", "iron", "diamond", "gold" };

fn biped(gpa: std.mem.Allocator, expand: f32) *ModelBiped {
    const model = gpa.create(ModelBiped) catch @panic("OOM");
    model.* = .initExpanded(gpa, expand);
    return model;
}

/// java: RenderPlayer.<init>()V
pub fn init(gpa: std.mem.Allocator) RenderPlayer {
    const main = biped(gpa, 0.0);
    var self: RenderPlayer = .{
        .base = .init(oop.cast(ModelBase, main), 0.5),
        .model_biped_main = main,
        .model_armor_chestplate = biped(gpa, 1.0),
        .model_armor = biped(gpa, 0.5),
    };
    self.base.base.kind = .render_player;
    return self;
}

/// java: RenderPlayer.setArmorModel(LEntityPlayer;IF)Z
pub fn setArmorModel(self: *RenderPlayer, var1: *EntityPlayer, var2: i32, _: f32) bool {
    if (var1.inventory.armorItemInSlot(3 - var2)) |var4| {
        const var5 = var4.getItem();
        if (oop.instanceOf(ItemArmor, var5)) {
            const var6 = oop.cast(ItemArmor, var5);
            var buf: [32]u8 = undefined;
            const layer: i32 = if (var2 == 2) 2 else 1;
            self.base.base.loadTexture(std.fmt.bufPrint(&buf, "/armor/{s}_{d}.png", .{ armorFilenamePrefix[@intCast(var6.render_index)], layer }) catch unreachable);
            const var7 = if (var2 == 2) self.model_armor else self.model_armor_chestplate;
            var7.biped_head.show_model = var2 == 0;
            var7.biped_headwear.show_model = var2 == 0;
            var7.biped_body.show_model = var2 == 1 or var2 == 2;
            var7.biped_right_arm.show_model = var2 == 1;
            var7.biped_left_arm.show_model = var2 == 1;
            var7.biped_right_leg.show_model = var2 == 2 or var2 == 3;
            var7.biped_left_leg.show_model = var2 == 2 or var2 == 3;
            self.base.setRenderPassModel(oop.cast(ModelBase, var7));
            return true;
        }
    }

    return false;
}

/// java: RenderPlayer.renderPlayer(LEntityPlayer;DDDFF)V
pub fn renderPlayer(self: *RenderPlayer, var1: *EntityPlayer, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    const entity = oop.cast(Entity, var1);
    const var10 = var1.inventory.getCurrentItem();
    self.model_biped_main.field_1278_i = var10 != null;
    self.model_armor.field_1278_i = var10 != null;
    self.model_armor_chestplate.field_1278_i = var10 != null;
    const sneaking = oop.virtual(Entity, "isSneaking", entity, .{});
    self.model_biped_main.is_sneak = sneaking;
    self.model_armor.is_sneak = sneaking;
    self.model_armor_chestplate.is_sneak = sneaking;
    var var11: f64 = var4 - @as(f64, entity.y_offset);
    if (oop.virtual(Entity, "isSneaking", entity, .{}) and !oop.instanceOf(EntityPlayerSP, entity)) {
        var11 -= 0.125;
    }

    self.base.doRenderLiving(oop.cast(EntityLiving, var1), var2, var11, var6, var8, var9);
    self.model_biped_main.is_sneak = false;
    self.model_armor.is_sneak = false;
    self.model_armor_chestplate.is_sneak = false;
    self.model_biped_main.field_1278_i = false;
    self.model_armor.field_1278_i = false;
    self.model_armor_chestplate.field_1278_i = false;
}

/// java: RenderPlayer.renderName(LEntityPlayer;DDD)V
pub fn renderName(self: *RenderPlayer, var1: *EntityPlayer, var2: f64, var4: f64, var6: f64) void {
    const manager = self.base.base.render_manager;
    const living = oop.cast(EntityLiving, var1);
    const entity = &living.base;
    if (Minecraft.isGuiEnabled() and living != manager.living_player) {
        const var8: f32 = 1.6;
        const var9: f32 = @as(f32, @floatCast(@as(f64, 1.0) / 60.0)) * var8;
        const var10 = entity.getDistanceToEntity(&manager.living_player.?.base);
        const var11: f32 = if (oop.virtual(Entity, "isSneaking", entity, .{})) 32.0 else 64.0;
        if (var10 < var11) {
            const var12 = var1.username;
            if (!oop.virtual(Entity, "isSneaking", entity, .{})) {
                if (oop.virtual(EntityLiving, "isPlayerSleeping", living, .{})) {
                    self.base.renderLivingLabel(living, var12, var2, var4 - 1.5, var6, 64);
                } else {
                    self.base.renderLivingLabel(living, var12, var2, var4, var6, 64);
                }
            } else {
                const var13 = self.base.base.getFontRendererFromRenderManager().?;
                GL11.glPushMatrix();
                GL11.glTranslatef(@as(f32, @floatCast(var2)) + 0.0, @as(f32, @floatCast(var4)) + 2.3, @floatCast(var6));
                GL11.glNormal3f(0.0, 1.0, 0.0);
                GL11.glRotatef(-manager.player_view_y, 0.0, 1.0, 0.0);
                GL11.glRotatef(manager.player_view_x, 1.0, 0.0, 0.0);
                GL11.glScalef(-var9, -var9, var9);
                GL11.glDisable(GL11.GL_LIGHTING);
                GL11.glTranslatef(0.0, 0.25 / var9, 0.0);
                GL11.glDepthMask(false);
                GL11.glEnable(GL11.GL_BLEND);
                GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
                const var14 = &Tessellator.instance;
                GL11.glDisable(GL11.GL_TEXTURE_2D);
                var14.startDrawingQuads();
                const var15 = int.idiv(var13.getStringWidth(var12), 2);
                var14.setColorRGBA_F(0.0, 0.0, 0.0, 0.25);
                var14.addVertex(@floatFromInt(-%var15 -% 1), -1.0, 0.0);
                var14.addVertex(@floatFromInt(-%var15 -% 1), 8.0, 0.0);
                var14.addVertex(@floatFromInt(var15 +% 1), 8.0, 0.0);
                var14.addVertex(@floatFromInt(var15 +% 1), -1.0, 0.0);
                var14.draw();
                GL11.glEnable(GL11.GL_TEXTURE_2D);
                GL11.glDepthMask(true);
                var13.drawString(var12, int.idiv(-%var13.getStringWidth(var12), 2), 0, 553648127);
                GL11.glEnable(GL11.GL_LIGHTING);
                GL11.glDisable(GL11.GL_BLEND);
                GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
                GL11.glPopMatrix();
            }
        }
    }
}

/// java: RenderPlayer.renderSpecials(LEntityPlayer;F)V
pub fn renderSpecials(self: *RenderPlayer, var1: *EntityPlayer, var2: f32) void {
    const living = oop.cast(EntityLiving, var1);
    const entity = &living.base;
    const manager = self.base.base.render_manager;
    if (var1.inventory.armorItemInSlot(3)) |var3| {
        if (var3.getItem().shifted_index < 256) {
            GL11.glPushMatrix();
            self.model_biped_main.biped_head.postRender(1.0 / 16.0);
            if (RenderBlocks.renderItemIn3d(oop.virtual(Block, "getRenderType", Block.blocksList[@intCast(var3.item_id)].?, .{}))) {
                const var4: f32 = 10.0 / 16.0;
                GL11.glTranslatef(0.0, -0.25, 0.0);
                GL11.glRotatef(180.0, 0.0, 1.0, 0.0);
                GL11.glScalef(var4, -var4, var4);
            }

            manager.item_renderer.?.renderItem(living, var3);
            GL11.glPopMatrix();
        }
    }

    if (std.mem.eql(u8, var1.username, "deadmau5") and self.base.base.loadDownloadableImageTexture(entity.skin_url orelse "", null)) {
        var var19: i32 = 0;
        while (var19 < 2) : (var19 += 1) {
            const var5 = entity.prev_rotation_yaw + (entity.rotation_yaw - entity.prev_rotation_yaw) * var2 - (living.prev_render_yaw_offset + (living.render_yaw_offset - living.prev_render_yaw_offset) * var2);
            const var6 = entity.prev_rotation_pitch + (entity.rotation_pitch - entity.prev_rotation_pitch) * var2;
            GL11.glPushMatrix();
            GL11.glRotatef(var5, 0.0, 1.0, 0.0);
            GL11.glRotatef(var6, 1.0, 0.0, 0.0);
            GL11.glTranslatef(@as(f32, 6.0 / 16.0) * @as(f32, @floatFromInt(var19 * 2 - 1)), 0.0, 0.0);
            GL11.glTranslatef(0.0, -@as(f32, 6.0 / 16.0), 0.0);
            GL11.glRotatef(-var6, 1.0, 0.0, 0.0);
            GL11.glRotatef(-var5, 0.0, 1.0, 0.0);
            const var7: f32 = 4.0 / 3.0;
            GL11.glScalef(var7, var7, var7);
            self.model_biped_main.renderEars(1.0 / 16.0);
            GL11.glPopMatrix();
        }
    }

    if (self.base.base.loadDownloadableImageTexture(var1.player_cloak_url orelse "", null)) {
        GL11.glPushMatrix();
        GL11.glTranslatef(0.0, 0.0, 2.0 / 16.0);
        const t: f64 = var2;
        const var20 = var1.field_20066_r + (var1.field_20063_u - var1.field_20066_r) * t - (entity.prev_pos_x + (entity.pos_x - entity.prev_pos_x) * t);
        const var22 = var1.field_20065_s + (var1.field_20062_v - var1.field_20065_s) * t - (entity.prev_pos_y + (entity.pos_y - entity.prev_pos_y) * t);
        const var8 = var1.field_20064_t + (var1.field_20061_w - var1.field_20064_t) * t - (entity.prev_pos_z + (entity.pos_z - entity.prev_pos_z) * t);
        const var10 = living.prev_render_yaw_offset + (living.render_yaw_offset - living.prev_render_yaw_offset) * var2;
        const var11: f64 = MathHelper.sin(var10 * pi_f / 180.0);
        const var13: f64 = -MathHelper.cos(var10 * pi_f / 180.0);
        var var15: f32 = @as(f32, @floatCast(var22)) * 10.0;
        if (var15 < -6.0) {
            var15 = -6.0;
        }

        if (var15 > 32.0) {
            var15 = 32.0;
        }

        var var16: f32 = @as(f32, @floatCast(var20 * var11 + var8 * var13)) * 100.0;
        const var17: f32 = @as(f32, @floatCast(var20 * var13 - var8 * var11)) * 100.0;
        if (var16 < 0.0) {
            var16 = 0.0;
        }

        const var18 = var1.field_775_e + (var1.field_774_f - var1.field_775_e) * var2;
        var15 += MathHelper.sin((entity.prev_distance_walked_modified + (entity.distance_walked_modified - entity.prev_distance_walked_modified) * var2) * 6.0) * 32.0 * var18;
        if (oop.virtual(Entity, "isSneaking", entity, .{})) {
            var15 += 25.0;
        }

        GL11.glRotatef(6.0 + var16 / 2.0 + var15, 1.0, 0.0, 0.0);
        GL11.glRotatef(var17 / 2.0, 0.0, 0.0, 1.0);
        GL11.glRotatef(-var17 / 2.0, 0.0, 1.0, 0.0);
        GL11.glRotatef(180.0, 0.0, 1.0, 0.0);
        self.model_biped_main.renderCloak(1.0 / 16.0);
        GL11.glPopMatrix();
    }

    if (var1.inventory.getCurrentItem()) |current| {
        var var21 = current;
        GL11.glPushMatrix();
        self.model_biped_main.biped_right_arm.postRender(1.0 / 16.0);
        GL11.glTranslatef(-@as(f32, 1.0 / 16.0), 7.0 / 16.0, 1.0 / 16.0);
        var stick: ItemStack = undefined;
        if (var1.fish_entity != null) {
            stick = .initItem(Item.itemsList[@intCast(Items.id.stick)].?);
            var21 = &stick;
        }

        var var5: f32 = undefined;
        if (var21.item_id < 256 and RenderBlocks.renderItemIn3d(oop.virtual(Block, "getRenderType", Block.blocksList[@intCast(var21.item_id)].?, .{}))) {
            var5 = 0.5;
            GL11.glTranslatef(0.0, 3.0 / 16.0, -@as(f32, 5.0 / 16.0));
            var5 *= 12.0 / 16.0;
            GL11.glRotatef(20.0, 1.0, 0.0, 0.0);
            GL11.glRotatef(45.0, 0.0, 1.0, 0.0);
            GL11.glScalef(var5, -var5, var5);
        } else if (oop.virtual(Item, "isFull3D", Item.itemsList[@intCast(var21.item_id)].?, .{})) {
            var5 = 10.0 / 16.0;
            if (oop.virtual(Item, "shouldRotateAroundWhenRendering", Item.itemsList[@intCast(var21.item_id)].?, .{})) {
                GL11.glRotatef(180.0, 0.0, 0.0, 1.0);
                GL11.glTranslatef(0.0, -@as(f32, 2.0 / 16.0), 0.0);
            }

            GL11.glTranslatef(0.0, 3.0 / 16.0, 0.0);
            GL11.glScalef(var5, -var5, var5);
            GL11.glRotatef(-100.0, 1.0, 0.0, 0.0);
            GL11.glRotatef(45.0, 0.0, 1.0, 0.0);
        } else {
            var5 = 6.0 / 16.0;
            GL11.glTranslatef(0.25, 3.0 / 16.0, -@as(f32, 3.0 / 16.0));
            GL11.glScalef(var5, var5, var5);
            GL11.glRotatef(60.0, 0.0, 0.0, 1.0);
            GL11.glRotatef(-90.0, 1.0, 0.0, 0.0);
            GL11.glRotatef(20.0, 0.0, 0.0, 1.0);
        }

        manager.item_renderer.?.renderItem(living, var21);
        GL11.glPopMatrix();
    }
}

/// java: RenderPlayer.func_186_b(LEntityPlayer;F)V
pub fn func_186_b(_: *RenderPlayer, _: *EntityPlayer, _: f32) void {
    const var3: f32 = 15.0 / 16.0;
    GL11.glScalef(var3, var3, var3);
}

/// java: RenderPlayer.drawFirstPersonHand()V
pub fn drawFirstPersonHand(self: *RenderPlayer) void {
    const hand = self.model_biped_main;
    hand.base.on_ground = 0.0;
    oop.virtual(ModelBase, "setRotationAngles", oop.cast(ModelBase, hand), .{ 0.0, 0.0, 0.0, 0.0, 0.0, 1.0 / 16.0 });
    hand.biped_right_arm.render(1.0 / 16.0);
}

/// java: RenderPlayer.func_22016_b(LEntityPlayer;DDD)V
pub fn func_22016_b(self: *RenderPlayer, var1: *EntityPlayer, var2: f64, var4: f64, var6: f64) void {
    const living = oop.cast(EntityLiving, var1);
    if (oop.virtual(Entity, "isEntityAlive", &living.base, .{}) and oop.virtual(EntityLiving, "isPlayerSleeping", living, .{})) {
        self.base.func_22012_b(living, var2 + @as(f64, var1.field_22063_x), var4 + @as(f64, var1.field_22062_y), var6 + @as(f64, var1.field_22061_z));
    } else {
        self.base.func_22012_b(living, var2, var4, var6);
    }
}

/// java: RenderPlayer.func_22017_a(LEntityPlayer;FFF)V
pub fn func_22017_a(self: *RenderPlayer, var1: *EntityPlayer, var2: f32, var3: f32, var4: f32) void {
    const living = oop.cast(EntityLiving, var1);
    if (oop.virtual(Entity, "isEntityAlive", &living.base, .{}) and oop.virtual(EntityLiving, "isPlayerSleeping", living, .{})) {
        GL11.glRotatef(var1.getBedOrientationInDegrees(), 0.0, 1.0, 0.0);
        GL11.glRotatef(oop.virtual(RenderLiving, "getDeathMaxRotation", &self.base, .{living}), 0.0, 0.0, 1.0);
        GL11.glRotatef(270.0, 0.0, 1.0, 0.0);
    } else {
        self.base.rotateCorpse(living, var2, var3, var4);
    }
}

/// java: RenderPlayer.passSpecialRender(LEntityLiving;DDD)V
pub fn passSpecialRender(self: *RenderPlayer, var1: *EntityLiving, var2: f64, var4: f64, var6: f64) void {
    self.renderName(oop.cast(EntityPlayer, var1), var2, var4, var6);
}

/// java: RenderPlayer.preRenderCallback(LEntityLiving;F)V
pub fn preRenderCallback(self: *RenderPlayer, var1: *EntityLiving, var2: f32) void {
    self.func_186_b(oop.cast(EntityPlayer, var1), var2);
}

/// java: RenderPlayer.shouldRenderPass(LEntityLiving;IF)Z
pub fn shouldRenderPass(self: *RenderPlayer, var1: *EntityLiving, var2: i32, var3: f32) bool {
    return self.setArmorModel(oop.cast(EntityPlayer, var1), var2, var3);
}

/// java: RenderPlayer.renderEquippedItems(LEntityLiving;F)V
pub fn renderEquippedItems(self: *RenderPlayer, var1: *EntityLiving, var2: f32) void {
    self.renderSpecials(oop.cast(EntityPlayer, var1), var2);
}

/// java: RenderPlayer.rotateCorpse(LEntityLiving;FFF)V
pub fn rotateCorpse(self: *RenderPlayer, var1: *EntityLiving, var2: f32, var3: f32, var4: f32) void {
    self.func_22017_a(oop.cast(EntityPlayer, var1), var2, var3, var4);
}

/// java: RenderPlayer.func_22012_b(LEntityLiving;DDD)V
pub fn func_22012_b(self: *RenderPlayer, var1: *EntityLiving, var2: f64, var4: f64, var6: f64) void {
    self.func_22016_b(oop.cast(EntityPlayer, var1), var2, var4, var6);
}

/// java: RenderPlayer.doRenderLiving(LEntityLiving;DDDFF)V
pub fn doRenderLiving(self: *RenderPlayer, var1: *EntityLiving, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.renderPlayer(oop.cast(EntityPlayer, var1), var2, var4, var6, var8, var9);
}

/// java: RenderPlayer.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderPlayer, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.renderPlayer(oop.cast(EntityPlayer, var1), var2, var4, var6, var8, var9);
}
