const std = @import("std");

const java = @import("java");

const int = java.int;
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Minecraft = @import("Minecraft.zig");
const ModelBase = @import("ModelBase.zig");
const Render = @import("Render.zig");
const Tessellator = @import("Tessellator.zig");

const GL11 = Render.GL11;

const RenderLiving = @This();

pub const Base = Render;

// Lets a test stand in for a subclass's overrides.
pub const Hooks = struct {
    shouldRenderPass: *const fn (*RenderLiving, *EntityLiving, i32, f32) bool,
    getColorMultiplier: *const fn (*RenderLiving, *EntityLiving, f32, f32) i32,
};

base: Render,
main_model: *ModelBase,
render_pass_model: ?*ModelBase = null,
hooks: ?*const Hooks = null,

/// java: RenderLiving.<init>(LModelBase;F)V
pub fn init(var1: *ModelBase, var2: f32) RenderLiving {
    var self: RenderLiving = .{ .base = .init(), .main_model = var1 };
    self.base.kind = .render_living;
    self.base.shadow_size = var2;
    return self;
}

/// java: RenderLiving.setRenderPassModel(LModelBase;)V
pub fn setRenderPassModel(self: *RenderLiving, var1: ?*ModelBase) void {
    self.render_pass_model = var1;
}

/// java: RenderLiving.doRenderLiving(LEntityLiving;DDDFF)V
pub fn doRenderLiving(self: *RenderLiving, var1: *EntityLiving, var2: f64, var4: f64, var6: f64, _: f32, var9: f32) void {
    GL11.glPushMatrix();
    GL11.glDisable(GL11.GL_CULL_FACE);
    self.main_model.on_ground = oop.virtual(RenderLiving, "func_167_c", self, .{ var1, var9 });
    if (self.render_pass_model) |m| {
        m.on_ground = self.main_model.on_ground;
    }

    self.main_model.is_riding = oop.virtual(Entity, "isRiding", &var1.base, .{});
    if (self.render_pass_model) |m| {
        m.is_riding = self.main_model.is_riding;
    }

    // Java prints and drops any exception thrown from here to the glDisable below; nothing
    // here can throw one.
    const var10: f32 = var1.prev_render_yaw_offset + (var1.render_yaw_offset - var1.prev_render_yaw_offset) * var9;
    const var11: f32 = var1.base.prev_rotation_yaw + (var1.base.rotation_yaw - var1.base.prev_rotation_yaw) * var9;
    const var12: f32 = var1.base.prev_rotation_pitch + (var1.base.rotation_pitch - var1.base.prev_rotation_pitch) * var9;
    oop.virtual(RenderLiving, "func_22012_b", self, .{ var1, var2, var4, var6 });
    const var13 = oop.virtual(RenderLiving, "func_170_d", self, .{ var1, var9 });
    oop.virtual(RenderLiving, "rotateCorpse", self, .{ var1, var13, var10, var9 });
    const var14: f32 = 1.0 / 16.0;
    GL11.glEnable(GL11.GL_RESCALE_NORMAL);
    GL11.glScalef(-1.0, -1.0, 1.0);
    oop.virtual(RenderLiving, "preRenderCallback", self, .{ var1, var9 });
    GL11.glTranslatef(0.0, @as(f32, -24.0) * var14 - 0.0078125, 0.0);
    var var15: f32 = var1.field_705_q + (var1.field_704_r - var1.field_705_q) * var9;
    const var16: f32 = var1.field_703_s - var1.field_704_r * (1.0 - var9);
    if (var15 > 1.0) {
        var15 = 1.0;
    }

    // A null url finds no downloaded image, as the empty one does.
    _ = self.base.loadDownloadableImageTexture(var1.base.skin_url orelse "", oop.virtual(Entity, "getEntityTexture", &var1.base, .{}));
    GL11.glEnable(GL11.GL_ALPHA_TEST);
    oop.virtual(ModelBase, "setLivingAnimations", self.main_model, .{ var1, var16, var15, var9 });
    renderModel(self.main_model, var16, var15, var13, var11 - var10, var12, var14);

    var var17: i32 = 0;
    while (var17 < 4) : (var17 += 1) {
        if (oop.virtual(RenderLiving, "shouldRenderPass", self, .{ var1, var17, var9 })) {
            renderModel(self.render_pass_model.?, var16, var15, var13, var11 - var10, var12, var14);
            GL11.glDisable(GL11.GL_BLEND);
            GL11.glEnable(GL11.GL_ALPHA_TEST);
        }
    }

    oop.virtual(RenderLiving, "renderEquippedItems", self, .{ var1, var9 });
    const var25 = oop.virtual(Entity, "getEntityBrightness", &var1.base, .{var9});
    const var18 = oop.virtual(RenderLiving, "getColorMultiplier", self, .{ var1, var25, var9 });
    if ((int.ishr(var18, 24) & 255) > 0 or var1.hurt_time > 0 or var1.death_time > 0) {
        GL11.glDisable(GL11.GL_TEXTURE_2D);
        GL11.glDisable(GL11.GL_ALPHA_TEST);
        GL11.glEnable(GL11.GL_BLEND);
        GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
        GL11.glDepthFunc(GL11.GL_EQUAL);
        if (var1.hurt_time > 0 or var1.death_time > 0) {
            GL11.glColor4f(var25, 0.0, 0.0, 0.4);
            renderModel(self.main_model, var16, var15, var13, var11 - var10, var12, var14);

            var var19: i32 = 0;
            while (var19 < 4) : (var19 += 1) {
                if (oop.virtual(RenderLiving, "func_27005_b", self, .{ var1, var19, var9 })) {
                    GL11.glColor4f(var25, 0.0, 0.0, 0.4);
                    renderModel(self.render_pass_model.?, var16, var15, var13, var11 - var10, var12, var14);
                }
            }
        }

        if ((int.ishr(var18, 24) & 255) > 0) {
            const var26 = @as(f32, @floatFromInt(int.ishr(var18, 16) & 255)) / 255.0;
            const var20 = @as(f32, @floatFromInt(int.ishr(var18, 8) & 255)) / 255.0;
            const var21 = @as(f32, @floatFromInt(var18 & 255)) / 255.0;
            const var22 = @as(f32, @floatFromInt(int.ishr(var18, 24) & 255)) / 255.0;
            GL11.glColor4f(var26, var20, var21, var22);
            renderModel(self.main_model, var16, var15, var13, var11 - var10, var12, var14);

            var var23: i32 = 0;
            while (var23 < 4) : (var23 += 1) {
                if (oop.virtual(RenderLiving, "func_27005_b", self, .{ var1, var23, var9 })) {
                    GL11.glColor4f(var26, var20, var21, var22);
                    renderModel(self.render_pass_model.?, var16, var15, var13, var11 - var10, var12, var14);
                }
            }
        }

        GL11.glDepthFunc(GL11.GL_LEQUAL);
        GL11.glDisable(GL11.GL_BLEND);
        GL11.glEnable(GL11.GL_ALPHA_TEST);
        GL11.glEnable(GL11.GL_TEXTURE_2D);
    }

    GL11.glDisable(GL11.GL_RESCALE_NORMAL);
    GL11.glEnable(GL11.GL_CULL_FACE);
    GL11.glPopMatrix();
    oop.virtual(RenderLiving, "passSpecialRender", self, .{ var1, var2, var4, var6 });
}

fn renderModel(model: *ModelBase, a: f32, b: f32, c: f32, e: f32, g: f32, h: f32) void {
    oop.virtual(ModelBase, "render", model, .{ a, b, c, e, g, h });
}

/// java: RenderLiving.func_22012_b(LEntityLiving;DDD)V
pub fn func_22012_b(_: *RenderLiving, _: *EntityLiving, var2: f64, var4: f64, var6: f64) void {
    GL11.glTranslatef(@floatCast(var2), @floatCast(var4), @floatCast(var6));
}

/// java: RenderLiving.rotateCorpse(LEntityLiving;FFF)V
pub fn rotateCorpse(self: *RenderLiving, var1: *EntityLiving, _: f32, var3: f32, var4: f32) void {
    GL11.glRotatef(180.0 - var3, 0.0, 1.0, 0.0);
    if (var1.death_time > 0) {
        var var5: f32 = (@as(f32, @floatFromInt(var1.death_time)) + var4 - 1.0) / 20.0 * 1.6;
        var5 = MathHelper.sqrtFloat(var5);
        if (var5 > 1.0) {
            var5 = 1.0;
        }

        GL11.glRotatef(var5 * oop.virtual(RenderLiving, "getDeathMaxRotation", self, .{var1}), 0.0, 0.0, 1.0);
    }
}

/// java: RenderLiving.func_167_c(LEntityLiving;F)F
pub fn func_167_c(_: *RenderLiving, var1: *EntityLiving, var2: f32) f32 {
    return oop.virtual(EntityLiving, "getSwingProgress", var1, .{var2});
}

/// java: RenderLiving.func_170_d(LEntityLiving;F)F
pub fn func_170_d(_: *RenderLiving, var1: *EntityLiving, var2: f32) f32 {
    return @as(f32, @floatFromInt(var1.base.ticks_existed)) + var2;
}

/// java: RenderLiving.renderEquippedItems(LEntityLiving;F)V
pub fn renderEquippedItems(_: *RenderLiving, _: *EntityLiving, _: f32) void {}

/// java: RenderLiving.func_27005_b(LEntityLiving;IF)Z
pub fn func_27005_b(self: *RenderLiving, var1: *EntityLiving, var2: i32, var3: f32) bool {
    return oop.virtual(RenderLiving, "shouldRenderPass", self, .{ var1, var2, var3 });
}

/// java: RenderLiving.shouldRenderPass(LEntityLiving;IF)Z
pub fn shouldRenderPass(self: *RenderLiving, var1: *EntityLiving, var2: i32, var3: f32) bool {
    if (self.hooks) |h| return h.shouldRenderPass(self, var1, var2, var3);
    return false;
}

/// java: RenderLiving.getDeathMaxRotation(LEntityLiving;)F
pub fn getDeathMaxRotation(_: *RenderLiving, _: *EntityLiving) f32 {
    return 90.0;
}

/// java: RenderLiving.getColorMultiplier(LEntityLiving;FF)I
pub fn getColorMultiplier(self: *RenderLiving, var1: *EntityLiving, var2: f32, var3: f32) i32 {
    if (self.hooks) |h| return h.getColorMultiplier(self, var1, var2, var3);
    return 0;
}

/// java: RenderLiving.preRenderCallback(LEntityLiving;F)V
pub fn preRenderCallback(_: *RenderLiving, _: *EntityLiving, _: f32) void {}

/// java: RenderLiving.passSpecialRender(LEntityLiving;DDD)V
pub fn passSpecialRender(self: *RenderLiving, var1: *EntityLiving, var2: f64, var4: f64, var6: f64) void {
    if (Minecraft.isDebugInfoEnabled()) {
        var buf: [12]u8 = undefined;
        const id = std.fmt.bufPrint(&buf, "{d}", .{var1.base.entity_id}) catch unreachable;
        self.renderLivingLabel(var1, id, var2, var4, var6, 64);
    }
}

/// java: RenderLiving.renderLivingLabel(LEntityLiving;Ljava/lang/String;DDDI)V
pub fn renderLivingLabel(self: *RenderLiving, var1: *EntityLiving, var2: []const u8, var3: f64, var5: f64, var7: f64, var9: i32) void {
    const manager = self.base.render_manager;
    const var10 = var1.base.getDistanceToEntity(&manager.living_player.?.base);
    if (!(var10 > @as(f32, @floatFromInt(var9)))) {
        const var11 = self.base.getFontRendererFromRenderManager().?;
        const var12: f32 = 1.6;
        const var13: f32 = @as(f32, @floatCast(@as(f64, 1.0) / 60.0)) * var12;
        GL11.glPushMatrix();
        GL11.glTranslatef(@as(f32, @floatCast(var3)) + 0.0, @as(f32, @floatCast(var5)) + 2.3, @floatCast(var7));
        GL11.glNormal3f(0.0, 1.0, 0.0);
        GL11.glRotatef(-manager.player_view_y, 0.0, 1.0, 0.0);
        GL11.glRotatef(manager.player_view_x, 1.0, 0.0, 0.0);
        GL11.glScalef(-var13, -var13, var13);
        GL11.glDisable(GL11.GL_LIGHTING);
        GL11.glDepthMask(false);
        GL11.glDisable(GL11.GL_DEPTH_TEST);
        GL11.glEnable(GL11.GL_BLEND);
        GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
        const var14 = &Tessellator.instance;
        var var15: i32 = 0;
        if (std.mem.eql(u8, var2, "deadmau5")) {
            var15 = -10;
        }

        GL11.glDisable(GL11.GL_TEXTURE_2D);
        var14.startDrawingQuads();
        const var16 = int.idiv(var11.getStringWidth(var2), 2);
        var14.setColorRGBA_F(0.0, 0.0, 0.0, 0.25);
        var14.addVertex(@floatFromInt(-%var16 -% 1), @floatFromInt(-1 +% var15), 0.0);
        var14.addVertex(@floatFromInt(-%var16 -% 1), @floatFromInt(8 +% var15), 0.0);
        var14.addVertex(@floatFromInt(var16 +% 1), @floatFromInt(8 +% var15), 0.0);
        var14.addVertex(@floatFromInt(var16 +% 1), @floatFromInt(-1 +% var15), 0.0);
        var14.draw();
        GL11.glEnable(GL11.GL_TEXTURE_2D);
        var11.drawString(var2, int.idiv(-%var11.getStringWidth(var2), 2), var15, 553648127);
        GL11.glEnable(GL11.GL_DEPTH_TEST);
        GL11.glDepthMask(true);
        var11.drawString(var2, int.idiv(-%var11.getStringWidth(var2), 2), var15, -1);
        GL11.glEnable(GL11.GL_LIGHTING);
        GL11.glDisable(GL11.GL_BLEND);
        GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
        GL11.glPopMatrix();
    }
}

/// java: RenderLiving.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderLiving, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    oop.virtual(RenderLiving, "doRenderLiving", self, .{ oop.cast(EntityLiving, var1), var2, var4, var6, var8, var9 });
}
