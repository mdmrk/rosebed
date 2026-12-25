const std = @import("std");

const java = @import("java");

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const ItemStack = @import("../item/ItemStack.zig");
const StatCollector = @import("../misc/StatCollector.zig");
const Achievement = @import("../stats/Achievement.zig");
const AchievementList = @import("../stats/AchievementList.zig");
const StatFileWriter = @import("../stats/StatFileWriter.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Gui = @import("Gui.zig");
const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");
const GuiSmallButton = @import("GuiSmallButton.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;
const oop = java.oop;

const GuiAchievements = @This();

pub const Base = GuiScreen;

// TODO(port: GL11)
const GL11 = struct {
    const GL_LEQUAL: i32 = 515;
    const GL_GEQUAL: i32 = 518;
    const GL_CULL_FACE: i32 = 2884;
    const GL_LIGHTING: i32 = 2896;
    const GL_COLOR_MATERIAL: i32 = 2903;
    const GL_DEPTH_TEST: i32 = 2929;
    const GL_BLEND: i32 = 3042;
    const GL_TEXTURE_2D: i32 = 3553;
    const GL_RESCALE_NORMAL: i32 = 32826;

    fn glEnable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glDisable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glDepthFunc(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glPushMatrix() void {
        @panic("TODO(port: GL11)");
    }
    fn glPopMatrix() void {
        @panic("TODO(port: GL11)");
    }
    fn glTranslatef(_: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
    fn glRotatef(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
    fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {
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
    field_27004_a: bool = true,

    fn renderItemIntoGUI(_: *RenderItem, _: *Gui.FontRenderer, _: *Minecraft.RenderEngine, _: *ItemStack, _: i32, _: i32) void {
        @panic("TODO(port: render-items)");
    }
};

pub var field_27126_s: i32 = 0;
pub var field_27125_t: i32 = 0;
pub var field_27124_u: i32 = 0;
pub var field_27123_v: i32 = 0;

base: GuiScreen,
field_27121_a: i32 = 256,
field_27119_i: i32 = 202,
field_27118_j: i32 = 0,
field_27117_l: i32 = 0,
field_27116_m: f64 = 0,
field_27115_n: f64 = 0,
field_27114_o: f64 = 0,
field_27113_p: f64 = 0,
field_27112_q: f64 = 0,
field_27111_r: f64 = 0,
field_27122_w: i32 = 0,
field_27120_x: *StatFileWriter,
done_button: GuiSmallButton = undefined,

// Run by every init: the achievement bounds it reads never change.
/// java: GuiAchievements.<clinit>()V
fn clinit() void {
    AchievementList.func_27374_a();
    field_27126_s = AchievementList.minDisplayColumn *% 24 -% 112;
    field_27125_t = AchievementList.minDisplayRow *% 24 -% 112;
    field_27124_u = AchievementList.maxDisplayColumn *% 24 -% 77;
    field_27123_v = AchievementList.maxDisplayRow *% 24 -% 77;
}

/// java: GuiAchievements.<init>(LStatFileWriter;)V
pub fn init(writer: *StatFileWriter) GuiAchievements {
    clinit();
    var base: GuiScreen = .init();
    base.base.kind = .achievements;
    var self: GuiAchievements = .{ .base = base, .field_27120_x = writer };
    const var2: i32 = 141;
    const var3: i32 = 141;
    const open = AchievementList.openInventory.?;
    const x: f64 = @floatFromInt(open.display_column *% 24 -% int.idiv(var2, 2) -% 12);
    self.field_27112_q = x;
    self.field_27114_o = x;
    self.field_27116_m = x;
    const y: f64 = @floatFromInt(open.display_row *% 24 -% int.idiv(var3, 2));
    self.field_27111_r = y;
    self.field_27113_p = y;
    self.field_27115_n = y;
    return self;
}

pub fn deinit(self: *GuiAchievements, gpa: std.mem.Allocator) void {
    self.base.deinit(gpa);
}

/// java: GuiAchievements.initGui()V
pub fn initGui(self: *GuiAchievements) anyerror!void {
    self.base.control_list.clearRetainingCapacity();
    self.done_button = .initSized(1, int.idiv(self.base.width, 2) +% 24, int.idiv(self.base.height, 2) +% 74, 80, 20, StatCollector.translateToLocal("gui.done"));
    try self.base.control_list.append(self.base.mc.gpa, &self.done_button.base);
}

/// java: GuiAchievements.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiAchievements, button: *GuiButton) anyerror!void {
    if (button.id == 1) {
        try self.base.mc.displayGuiScreen(null);
        try self.base.mc.setIngameFocus();
    }

    try oop.super(GuiAchievements, "actionPerformed", self, .{button});
}

/// java: GuiAchievements.keyTyped(CI)V
pub fn keyTyped(self: *GuiAchievements, character: u16, key: i32) anyerror!void {
    if (key == self.base.mc.game_settings.key_bind_inventory.key_code) {
        try self.base.mc.displayGuiScreen(null);
        try self.base.mc.setIngameFocus();
    } else {
        try oop.super(GuiAchievements, "keyTyped", self, .{ character, key });
    }
}

// The dragging that opens drawScreen, apart from the drawing so that it can be tested.
pub fn dragMap(self: *GuiAchievements, var1: i32, var2: i32) void {
    if (Minecraft.lwjgl.isButtonDown(0)) {
        const var4 = int.idiv(self.base.width -% self.field_27121_a, 2);
        const var5 = int.idiv(self.base.height -% self.field_27119_i, 2);
        const var6 = var4 +% 8;
        const var7 = var5 +% 17;
        if ((self.field_27122_w == 0 or self.field_27122_w == 1) and var1 >= var6 and var1 < var6 +% 224 and var2 >= var7 and var2 < var7 +% 155) {
            if (self.field_27122_w == 0) {
                self.field_27122_w = 1;
            } else {
                self.field_27114_o -= @as(f64, @floatFromInt(var1 -% self.field_27118_j));
                self.field_27113_p -= @as(f64, @floatFromInt(var2 -% self.field_27117_l));
                self.field_27116_m = self.field_27114_o;
                self.field_27112_q = self.field_27114_o;
                self.field_27115_n = self.field_27113_p;
                self.field_27111_r = self.field_27113_p;
            }

            self.field_27118_j = var1;
            self.field_27117_l = var2;
        }

        if (self.field_27112_q < @as(f64, @floatFromInt(field_27126_s))) {
            self.field_27112_q = @floatFromInt(field_27126_s);
        }

        if (self.field_27111_r < @as(f64, @floatFromInt(field_27125_t))) {
            self.field_27111_r = @floatFromInt(field_27125_t);
        }

        if (self.field_27112_q >= @as(f64, @floatFromInt(field_27124_u))) {
            self.field_27112_q = @floatFromInt(field_27124_u -% 1);
        }

        if (self.field_27111_r >= @as(f64, @floatFromInt(field_27123_v))) {
            self.field_27111_r = @floatFromInt(field_27123_v -% 1);
        }
    } else {
        self.field_27122_w = 0;
    }
}

/// java: GuiAchievements.drawScreen(IIF)V
pub fn drawScreen(self: *GuiAchievements, var1: i32, var2: i32, var3: f32) anyerror!void {
    self.dragMap(var1, var2);

    self.base.drawDefaultBackground();
    try self.func_27109_b(var1, var2, var3);
    GL11.glDisable(GL11.GL_LIGHTING);
    GL11.glDisable(GL11.GL_DEPTH_TEST);
    self.func_27110_k();
    GL11.glEnable(GL11.GL_LIGHTING);
    GL11.glEnable(GL11.GL_DEPTH_TEST);
}

/// java: GuiAchievements.updateScreen()V
pub fn updateScreen(self: *GuiAchievements) anyerror!void {
    self.field_27116_m = self.field_27114_o;
    self.field_27115_n = self.field_27113_p;
    const var1 = self.field_27112_q - self.field_27114_o;
    const var3 = self.field_27111_r - self.field_27113_p;
    if (var1 * var1 + var3 * var3 < 4.0) {
        self.field_27114_o += var1;
        self.field_27113_p += var3;
    } else {
        self.field_27114_o += var1 * 0.85;
        self.field_27113_p += var3 * 0.85;
    }
}

/// java: GuiAchievements.func_27110_k()V
pub fn func_27110_k(self: *GuiAchievements) void {
    const var1 = int.idiv(self.base.width -% self.field_27121_a, 2);
    const var2 = int.idiv(self.base.height -% self.field_27119_i, 2);
    self.base.font_renderer.drawString("Achievements", var1 +% 15, var2 +% 5, 4210752);
}

fn blockTexture(id: i32) i32 {
    return Block.blocksList[@intCast(id)].?.block_index_in_texture;
}

fn currentTimeMillis(self: *const GuiAchievements) i64 {
    return @intCast(@divFloor(std.Io.Clock.now(.real, self.base.mc.io).nanoseconds, std.time.ns_per_ms));
}

fn pulse(self: *const GuiAchievements) f64 {
    return java.Math.sin(@as(f64, @floatFromInt(int.lrem(self.currentTimeMillis(), 600))) / 600.0 * std.math.pi * 2.0);
}

/// java: GuiAchievements.func_27109_b(IIF)V
pub fn func_27109_b(self: *GuiAchievements, var1: i32, var2: i32, var3: f32) anyerror!void {
    var var4 = MathHelper.floorDouble(self.field_27116_m + (self.field_27114_o - self.field_27116_m) * @as(f64, var3));
    var var5 = MathHelper.floorDouble(self.field_27115_n + (self.field_27113_p - self.field_27115_n) * @as(f64, var3));
    if (var4 < field_27126_s) {
        var4 = field_27126_s;
    }

    if (var5 < field_27125_t) {
        var5 = field_27125_t;
    }

    if (var4 >= field_27124_u) {
        var4 = field_27124_u -% 1;
    }

    if (var5 >= field_27123_v) {
        var5 = field_27123_v -% 1;
    }

    const mc = self.base.mc;
    const gui = &self.base.base;
    const var6 = mc.render_engine.getTexture("/terrain.png");
    const var7 = mc.render_engine.getTexture("/achievement/bg.png");
    const var8 = int.idiv(self.base.width -% self.field_27121_a, 2);
    const var9 = int.idiv(self.base.height -% self.field_27119_i, 2);
    const var10 = var8 +% 16;
    const var11 = var9 +% 17;
    gui.z_level = 0.0;
    GL11.glDepthFunc(GL11.GL_GEQUAL);
    GL11.glPushMatrix();
    GL11.glTranslatef(0.0, 0.0, -200.0);
    GL11.glEnable(GL11.GL_TEXTURE_2D);
    GL11.glDisable(GL11.GL_LIGHTING);
    GL11.glEnable(GL11.GL_RESCALE_NORMAL);
    GL11.glEnable(GL11.GL_COLOR_MATERIAL);
    mc.render_engine.bindTexture(var6);
    const var12 = int.ishr(var4 +% 288, 4);
    const var13 = int.ishr(var5 +% 288, 4);
    const var14 = int.irem(var4 +% 288, 16);
    const var15 = int.irem(var5 +% 288, 16);
    var var21: java.Random = .initUnseeded();

    var var22: i32 = 0;
    while (var22 *% 16 -% var15 < 155) : (var22 +%= 1) {
        const var23: f32 = @as(f32, 0.6) - @as(f32, @floatFromInt(var13 +% var22)) / 25.0 * 0.3;
        GL11.glColor4f(var23, var23, var23, 1.0);

        var var24: i32 = 0;
        while (var24 *% 16 -% var14 < 224) : (var24 +%= 1) {
            var21.setSeed(1234 +% var12 +% var24);
            _ = var21.nextInt();
            const var25 = var21.nextIntBound(1 +% var13 +% var22) +% int.idiv(var13 +% var22, 2);
            var var26 = blockTexture(Blocks.id.sand);
            if (var25 <= 37 and var13 +% var22 != 35) {
                if (var25 == 22) {
                    if (var21.nextIntBound(2) == 0) {
                        var26 = blockTexture(Blocks.id.oreDiamond);
                    } else {
                        var26 = blockTexture(Blocks.id.oreRedstone);
                    }
                } else if (var25 == 10) {
                    var26 = blockTexture(Blocks.id.oreIron);
                } else if (var25 == 8) {
                    var26 = blockTexture(Blocks.id.oreCoal);
                } else if (var25 > 4) {
                    var26 = blockTexture(Blocks.id.stone);
                } else if (var25 > 0) {
                    var26 = blockTexture(Blocks.id.dirt);
                }
            } else {
                var26 = blockTexture(Blocks.id.bedrock);
            }

            gui.drawTexturedModalRect(var10 +% var24 *% 16 -% var14, var11 +% var22 *% 16 -% var15, int.ishl(int.irem(var26, 16), 4), int.ishl(int.ishr(var26, 4), 4), 16, 16);
        }
    }

    GL11.glEnable(GL11.GL_DEPTH_TEST);
    GL11.glDepthFunc(GL11.GL_LEQUAL);
    GL11.glDisable(GL11.GL_TEXTURE_2D);

    var i: usize = 0;
    while (i < AchievementList.achievementList.items.len) : (i += 1) {
        const var28 = AchievementList.achievementList.items[i];
        if (var28.parent_achievement) |parent| {
            const x0 = var28.display_column *% 24 -% var4 +% 11 +% var10;
            const y0 = var28.display_row *% 24 -% var5 +% 11 +% var11;
            const x1 = parent.display_column *% 24 -% var4 +% 11 +% var10;
            const y1 = parent.display_row *% 24 -% var5 +% 11 +% var11;
            const var19 = self.field_27120_x.hasAchievementUnlocked(var28);
            const var20 = self.field_27120_x.func_27181_b(var28);
            const var38: i32 = if (self.pulse() > 0.6) 255 else 130;
            var color: i32 = undefined;
            if (var19) {
                color = -9408400;
            } else if (var20) {
                color = 0xff00 +% int.ishl(var38, 24);
            } else {
                color = -16777216;
            }

            gui.func_27100_a(x0, x1, y0, color);
            gui.func_27099_b(x1, y0, y1, color);
        }
    }

    var var27: ?*Achievement = null;
    var var29: RenderItem = .{};
    GL11.glPushMatrix();
    GL11.glRotatef(180.0, 1.0, 0.0, 0.0);
    RenderHelper.enableStandardItemLighting();
    GL11.glPopMatrix();
    GL11.glDisable(GL11.GL_LIGHTING);
    GL11.glEnable(GL11.GL_RESCALE_NORMAL);
    GL11.glEnable(GL11.GL_COLOR_MATERIAL);

    i = 0;
    while (i < AchievementList.achievementList.items.len) : (i += 1) {
        const var30 = AchievementList.achievementList.items[i];
        const var16 = var30.display_column *% 24 -% var4;
        const var17 = var30.display_row *% 24 -% var5;
        if (var16 >= -24 and var17 >= -24 and var16 <= 224 and var17 <= 155) {
            if (self.field_27120_x.hasAchievementUnlocked(var30)) {
                const var35: f32 = 1.0;
                GL11.glColor4f(var35, var35, var35, 1.0);
            } else if (self.field_27120_x.func_27181_b(var30)) {
                const var35: f32 = if (self.pulse() < 0.6) 0.6 else 0.8;
                GL11.glColor4f(var35, var35, var35, 1.0);
            } else {
                const var35: f32 = 0.3;
                GL11.glColor4f(var35, var35, var35, 1.0);
            }

            mc.render_engine.bindTexture(var7);
            const x = var10 +% var16;
            const y = var11 +% var17;
            if (var30.getSpecial()) {
                gui.drawTexturedModalRect(x -% 2, y -% 2, 26, 202, 26, 26);
            } else {
                gui.drawTexturedModalRect(x -% 2, y -% 2, 0, 202, 26, 26);
            }

            if (!self.field_27120_x.func_27181_b(var30)) {
                const var36: f32 = 0.1;
                GL11.glColor4f(var36, var36, var36, 1.0);
                var29.field_27004_a = false;
            }

            GL11.glEnable(GL11.GL_LIGHTING);
            GL11.glEnable(GL11.GL_CULL_FACE);
            var29.renderItemIntoGUI(&mc.font_renderer, &mc.render_engine, &var30.the_item_stack, x +% 3, y +% 3);
            GL11.glDisable(GL11.GL_LIGHTING);
            if (!self.field_27120_x.func_27181_b(var30)) {
                var29.field_27004_a = true;
            }

            GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
            if (var1 >= var10 and var2 >= var11 and var1 < var10 +% 224 and var2 < var11 +% 155 and var1 >= x and var1 <= x +% 22 and var2 >= y and var2 <= y +% 22) {
                var27 = var30;
            }
        }
    }

    GL11.glDisable(GL11.GL_DEPTH_TEST);
    GL11.glEnable(GL11.GL_BLEND);
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    mc.render_engine.bindTexture(var7);
    gui.drawTexturedModalRect(var8, var9, 0, 0, self.field_27121_a, self.field_27119_i);
    GL11.glPopMatrix();
    gui.z_level = 0.0;
    GL11.glDepthFunc(GL11.GL_LEQUAL);
    GL11.glDisable(GL11.GL_DEPTH_TEST);
    GL11.glEnable(GL11.GL_TEXTURE_2D);
    try oop.super(GuiAchievements, "drawScreen", self, .{ var1, var2, var3 });
    if (var27) |achievement| {
        const font = self.base.font_renderer;
        const var31 = achievement.base.stat_name;
        const var32 = try achievement.getDescription(mc.gpa);
        defer mc.gpa.free(var32);
        const x = var1 +% 12;
        const y = var2 -% 4;
        if (self.field_27120_x.func_27181_b(achievement)) {
            const width = java.Math.max(font.getStringWidth(var31), 120);
            var height = font.func_27277_a(var32, width);
            if (self.field_27120_x.hasAchievementUnlocked(achievement)) {
                height +%= 12;
            }

            gui.drawGradientRect(x -% 3, y -% 3, x +% width +% 3, y +% height +% 3 +% 12, -1073741824, -1073741824);
            font.func_27278_a(var32, x, y +% 12, width, -6250336);
            if (self.field_27120_x.hasAchievementUnlocked(achievement)) {
                font.drawStringWithShadow(StatCollector.translateToLocal("achievement.taken"), x, y +% height +% 4, -7302913);
            }
        } else {
            const width = java.Math.max(font.getStringWidth(var31), 120);
            const var39 = try StatCollector.translateToLocalFormatted(mc.gpa, "achievement.requires", &.{.{ .string = achievement.parent_achievement.?.base.stat_name }});
            defer mc.gpa.free(var39);
            const height = font.func_27277_a(var39, width);
            gui.drawGradientRect(x -% 3, y -% 3, x +% width +% 3, y +% height +% 12 +% 3, -1073741824, -1073741824);
            font.func_27278_a(var39, x, y +% 12, width, -9416624);
        }

        const color: i32 = if (self.field_27120_x.func_27181_b(achievement))
            (if (achievement.getSpecial()) -128 else -1)
        else
            (if (achievement.getSpecial()) -8355776 else -8355712);
        font.drawStringWithShadow(var31, x, y, color);
    }

    GL11.glEnable(GL11.GL_DEPTH_TEST);
    GL11.glEnable(GL11.GL_LIGHTING);
    RenderHelper.disableStandardItemLighting();
}

/// java: GuiAchievements.doesGuiPauseGame()Z
pub fn doesGuiPauseGame(_: *GuiAchievements) bool {
    return true;
}
