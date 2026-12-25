const std = @import("std");

const java = @import("java");

const ItemStack = @import("../item/ItemStack.zig");
const StatCollector = @import("../misc/StatCollector.zig");
const Achievement = @import("../stats/Achievement.zig");
const Gui = @import("Gui.zig");
const Minecraft = @import("Minecraft.zig");
const ScaledResolution = @import("ScaledResolution.zig");

const int = java.int;

const GuiAchievement = @This();

pub const Base = Gui;

// TODO(port: GL11)
const GL11 = struct {
    const GL_DEPTH_BUFFER_BIT: i32 = 256;
    const GL_LIGHTING: i32 = 2896;
    const GL_COLOR_MATERIAL: i32 = 2903;
    const GL_DEPTH_TEST: i32 = 2929;
    const GL_TEXTURE_2D: i32 = 3553;
    const GL_MODELVIEW: i32 = 5888;
    const GL_PROJECTION: i32 = 5889;
    const GL_RESCALE_NORMAL: i32 = 32826;

    fn glViewport(_: i32, _: i32, _: i32, _: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glMatrixMode(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glLoadIdentity() void {
        @panic("TODO(port: GL11)");
    }
    fn glClear(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glOrtho(_: f64, _: f64, _: f64, _: f64, _: f64, _: f64) void {
        @panic("TODO(port: GL11)");
    }
    fn glTranslatef(_: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
    fn glEnable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glDisable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glDepthMask(_: bool) void {
        @panic("TODO(port: GL11)");
    }
    fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
    fn glBindTexture(_: i32, _: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glPushMatrix() void {
        @panic("TODO(port: GL11)");
    }
    fn glRotatef(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
    fn glPopMatrix() void {
        @panic("TODO(port: GL11)");
    }
};

// TODO(port: render-1)
const RenderHelper = struct {
    fn disableStandardItemLighting() void {
        @panic("TODO(port: render-1)");
    }
    fn enableStandardItemLighting() void {
        @panic("TODO(port: render-1)");
    }
};

// TODO(port: render-items)
const RenderItem = struct {
    fn renderItemIntoGUI(_: *RenderItem, _: *Gui.FontRenderer, _: *Minecraft.RenderEngine, _: *ItemStack, _: i32, _: i32) void {
        @panic("TODO(port: render-items)");
    }
};

base: Gui = .{ .kind = .achievement },
the_game: *Minecraft = undefined,
achievement_window_width: i32 = 0,
achievement_window_height: i32 = 0,
field_25085_d: []const u8 = "",
field_25084_e: []const u8 = "",
// The description, which a formatter builds.
description: ?[]u8 = null,
the_achievement: ?*Achievement = null,
field_25083_f: i64 = 0,
item_render: RenderItem = .{},
field_27103_i: bool = false,

/// java: GuiAchievement.<init>(LMinecraft;)V
pub fn init(mc: *Minecraft) GuiAchievement {
    return .{ .the_game = mc };
}

fn currentTimeMillis(self: *const GuiAchievement) i64 {
    return @intCast(@divFloor(std.Io.Clock.now(.real, self.the_game.io).nanoseconds, std.time.ns_per_ms));
}

/// java: GuiAchievement.queueTakenAchievement(LAchievement;)V
pub fn queueTakenAchievement(self: *GuiAchievement, achievement: *Achievement) void {
    self.field_25085_d = StatCollector.translateToLocal("achievement.get");
    self.field_25084_e = achievement.base.stat_name;
    self.field_25083_f = self.currentTimeMillis();
    self.the_achievement = achievement;
    self.field_27103_i = false;
}

/// java: GuiAchievement.queueAchievementInformation(LAchievement;)V
pub fn queueAchievementInformation(self: *GuiAchievement, achievement: *Achievement) !void {
    const gpa = self.the_game.gpa;
    self.field_25085_d = achievement.base.stat_name;
    const description = try achievement.getDescription(gpa);
    if (self.description) |old| gpa.free(old);
    self.description = description;
    self.field_25084_e = description;
    self.field_25083_f = self.currentTimeMillis() -% 2500;
    self.the_achievement = achievement;
    self.field_27103_i = true;
}

/// java: GuiAchievement.updateAchievementWindowScale()V
fn updateAchievementWindowScale(self: *GuiAchievement) void {
    const game = self.the_game;
    GL11.glViewport(0, 0, game.display_width, game.display_height);
    GL11.glMatrixMode(GL11.GL_PROJECTION);
    GL11.glLoadIdentity();
    GL11.glMatrixMode(GL11.GL_MODELVIEW);
    GL11.glLoadIdentity();
    self.achievement_window_width = game.display_width;
    self.achievement_window_height = game.display_height;
    const res: ScaledResolution = .init(game.game_settings, game.display_width, game.display_height);
    self.achievement_window_width = res.getScaledWidth();
    self.achievement_window_height = res.getScaledHeight();
    GL11.glClear(GL11.GL_DEPTH_BUFFER_BIT);
    GL11.glMatrixMode(GL11.GL_PROJECTION);
    GL11.glLoadIdentity();
    GL11.glOrtho(0.0, @floatFromInt(self.achievement_window_width), @floatFromInt(self.achievement_window_height), 0.0, 1000.0, 3000.0);
    GL11.glMatrixMode(GL11.GL_MODELVIEW);
    GL11.glLoadIdentity();
    GL11.glTranslatef(0.0, 0.0, -2000.0);
}

/// java: GuiAchievement.updateAchievementWindow()V
pub fn updateAchievementWindow(self: *GuiAchievement) void {
    if (Minecraft.has_paid_check_time > 0) {
        GL11.glDisable(GL11.GL_DEPTH_TEST);
        GL11.glDepthMask(false);
        RenderHelper.disableStandardItemLighting();
        self.updateAchievementWindowScale();
        const font = &self.the_game.font_renderer;
        font.drawStringWithShadow("Minecraft Beta 1.7.3   Unlicensed Copy :(", 2, 2, 16777215);
        font.drawStringWithShadow("(Or logged in from another location)", 2, 11, 16777215);
        font.drawStringWithShadow("Purchase at minecraft.net", 2, 20, 16777215);
        GL11.glDepthMask(true);
        GL11.glEnable(GL11.GL_DEPTH_TEST);
    }

    if (self.the_achievement != null and self.field_25083_f != 0) {
        const age = @as(f64, @floatFromInt(self.currentTimeMillis() -% self.field_25083_f)) / 3000.0;
        if (self.field_27103_i or self.field_27103_i or !(age < 0.0) and !(age > 1.0)) {
            self.updateAchievementWindowScale();
            GL11.glDisable(GL11.GL_DEPTH_TEST);
            GL11.glDepthMask(false);
            var slide = age * 2.0;
            if (slide > 1.0) {
                slide = 2.0 - slide;
            }

            slide *= 4.0;
            slide = 1.0 - slide;
            if (slide < 0.0) {
                slide = 0.0;
            }

            slide *= slide;
            slide *= slide;
            const x = self.achievement_window_width -% 160;
            const y = 0 -% int.d2i(slide * 36.0);
            const texture = self.the_game.render_engine.getTexture("/achievement/bg.png");
            GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
            GL11.glEnable(GL11.GL_TEXTURE_2D);
            GL11.glBindTexture(GL11.GL_TEXTURE_2D, texture);
            GL11.glDisable(GL11.GL_LIGHTING);
            self.base.drawTexturedModalRect(x, y, 96, 202, 160, 32);
            const font = &self.the_game.font_renderer;
            if (self.field_27103_i) {
                font.func_27278_a(self.field_25084_e, x +% 30, y +% 7, 120, -1);
            } else {
                font.drawString(self.field_25085_d, x +% 30, y +% 7, -256);
                font.drawString(self.field_25084_e, x +% 30, y +% 18, -1);
            }

            GL11.glPushMatrix();
            GL11.glRotatef(180.0, 1.0, 0.0, 0.0);
            RenderHelper.enableStandardItemLighting();
            GL11.glPopMatrix();
            GL11.glDisable(GL11.GL_LIGHTING);
            GL11.glEnable(GL11.GL_RESCALE_NORMAL);
            GL11.glEnable(GL11.GL_COLOR_MATERIAL);
            GL11.glEnable(GL11.GL_LIGHTING);
            self.item_render.renderItemIntoGUI(font, &self.the_game.render_engine, &self.the_achievement.?.the_item_stack, x +% 8, y +% 8);
            GL11.glDisable(GL11.GL_LIGHTING);
            GL11.glDepthMask(true);
            GL11.glEnable(GL11.GL_DEPTH_TEST);
        } else {
            self.field_25083_f = 0;
        }
    }
}
