const std = @import("std");

const assets = @import("assets");
const java = @import("java");

const StringTranslate = @import("../misc/StringTranslate.zig");
const MathHelper = @import("../util/MathHelper.zig");
const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;
const oop = java.oop;

const GuiMainMenu = @This();

pub const Base = GuiScreen;

// TODO(port: GL11)
const GL11 = struct {
    const GL_TEXTURE_2D: i32 = 3553;

    fn glBindTexture(_: i32, _: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {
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
    fn glScalef(_: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
};

// TODO(port: Tessellator)
const Tessellator = struct {
    fn setColorOpaque_I(_: i32) void {
        @panic("TODO(port: Tessellator)");
    }
};

// Null until the class is first used.
pub var rand: ?java.Random = null;

base: GuiScreen,
update_counter: f32 = 0.0,
splash_text: []const u8 = "missingno",
multiplayer_button: *GuiButton = undefined,
buttons: [5]GuiButton = undefined,

/// java: GuiMainMenu.<clinit>()V
fn clinit() void {
    if (rand == null) rand = .initUnseeded();
}

/// java: GuiMainMenu.<init>()V
pub fn init() GuiMainMenu {
    clinit();
    var base: GuiScreen = .init();
    base.base.kind = .main_menu;
    var self: GuiMainMenu = .{ .base = base };

    var count: i32 = 0;
    var lines = std.mem.tokenizeAny(u8, assets.title.splashes_txt.bytes, "\r\n");
    while (lines.next()) |line| {
        if (trim(line).len > 0) count += 1;
    }
    // Java swallows the exception nextInt throws for an empty file.
    if (count > 0) {
        var chosen = rand.?.nextIntBound(count);
        lines.reset();
        while (lines.next()) |line| {
            const var3 = trim(line);
            if (var3.len == 0) continue;
            if (chosen == 0) {
                self.splash_text = var3;
                break;
            }
            chosen -= 1;
        }
    }
    return self;
}

pub fn deinit(self: *GuiMainMenu, gpa: std.mem.Allocator) void {
    self.base.deinit(gpa);
}

// String.trim: everything up to and including the space.
fn trim(text: []const u8) []const u8 {
    var start: usize = 0;
    var end = text.len;
    while (start < end and text[start] <= ' ') start += 1;
    while (start < end and text[end - 1] <= ' ') end -= 1;
    return text[start..end];
}

/// java: GuiMainMenu.updateScreen()V
pub fn updateScreen(self: *GuiMainMenu) anyerror!void {
    self.update_counter += 1.0;
}

/// java: GuiMainMenu.keyTyped(CI)V
pub fn keyTyped(_: *GuiMainMenu, _: u16, _: i32) anyerror!void {}

// The dates initGui greets; month and day are those of Calendar, the month counted from 1.
pub fn dateSplash(month: i32, day: i32) ?[]const u8 {
    if (month == 11 and day == 9) return "Happy birthday, ez!";
    if (month == 6 and day == 1) return "Happy birthday, Notch!";
    if (month == 12 and day == 24) return "Merry X-mas!";
    if (month == 1 and day == 1) return "Happy new year!";
    return null;
}

fn add(self: *GuiMainMenu, slot: usize, button: GuiButton) !void {
    self.buttons[slot] = button;
    try self.base.control_list.append(self.base.mc.gpa, &self.buttons[slot]);
}

/// java: GuiMainMenu.initGui()V
pub fn initGui(self: *GuiMainMenu) anyerror!void {
    const mc = self.base.mc;
    const now = std.Io.Clock.now(.real, mc.io).nanoseconds;
    const seconds = @divFloor(now, std.time.ns_per_s) + Minecraft.utc_offset_seconds;
    const epoch: std.time.epoch.EpochSeconds = .{ .secs = @intCast(seconds) };
    const month_day = epoch.getEpochDay().calculateYearDay().calculateMonthDay();
    if (dateSplash(month_day.month.numeric(), @as(i32, month_day.day_index) + 1)) |text| {
        self.splash_text = text;
    }

    const var2 = StringTranslate.getInstance();
    const var4 = int.idiv(self.base.height, 4) +% 48;
    const center = int.idiv(self.base.width, 2);
    try self.add(0, .init(1, center -% 100, var4, var2.translateKey("menu.singleplayer")));
    try self.add(1, .init(2, center -% 100, var4 +% 24, var2.translateKey("menu.multiplayer")));
    self.multiplayer_button = &self.buttons[1];
    try self.add(2, .init(3, center -% 100, var4 +% 48, var2.translateKey("menu.mods")));
    if (mc.hide_quit_button) {
        try self.add(3, .init(0, center -% 100, var4 +% 72, var2.translateKey("menu.options")));
    } else {
        try self.add(3, .initSized(0, center -% 100, var4 +% 72 +% 12, 98, 20, var2.translateKey("menu.options")));
        try self.add(4, .initSized(4, center +% 2, var4 +% 72 +% 12, 98, 20, var2.translateKey("menu.quit")));
    }

    if (mc.session == null) {
        self.multiplayer_button.enabled = false;
    }
}

/// java: GuiMainMenu.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiMainMenu, button: *GuiButton) anyerror!void {
    const mc = self.base.mc;
    if (button.id == 0) {
        try mc.displayGuiScreen(mc.newOptions(&self.base));
    }

    if (button.id == 1) {
        // TODO(port: client-9) GuiSelectWorld(this)
        try mc.displayGuiScreen(mc.newScreen(.select_world));
    }

    if (button.id == 2) {
        try mc.displayGuiScreen(mc.newMultiplayer(&self.base));
    }

    if (button.id == 3) {
        try mc.displayGuiScreen(mc.newTexturePacks(&self.base));
    }

    if (button.id == 4) {
        mc.shutdown();
    }
}

/// java: GuiMainMenu.drawScreen(IIF)V
pub fn drawScreen(self: *GuiMainMenu, var1: i32, var2: i32, var3: f32) anyerror!void {
    const mc = self.base.mc;
    const gui = &self.base.base;
    self.base.drawDefaultBackground();
    const var5: i32 = 274;
    const var6 = int.idiv(self.base.width, 2) -% int.idiv(var5, 2);
    const var7: i32 = 30;
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, mc.render_engine.getTexture("/title/mclogo.png"));
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    gui.drawTexturedModalRect(var6 +% 0, var7 +% 0, 0, 0, 155, 44);
    gui.drawTexturedModalRect(var6 +% 155, var7 +% 0, 0, 45, 155, 44);
    Tessellator.setColorOpaque_I(16777215);
    GL11.glPushMatrix();
    GL11.glTranslatef(@floatFromInt(int.idiv(self.base.width, 2) +% 90), 70.0, 0.0);
    GL11.glRotatef(-20.0, 0.0, 0.0, 1.0);
    const millis: i64 = @intCast(@divFloor(std.Io.Clock.now(.real, mc.io).nanoseconds, std.time.ns_per_ms));
    var var8: f32 = 1.8 - MathHelper.abs(MathHelper.sin(@as(f32, @floatFromInt(int.lrem(millis, 1000))) / 1000.0 * @as(f32, std.math.pi) * 2.0) * 0.1);
    var8 = var8 * 100.0 / @as(f32, @floatFromInt(self.base.font_renderer.getStringWidth(self.splash_text) +% 32));
    GL11.glScalef(var8, var8, var8);
    gui.drawCenteredString(self.base.font_renderer, self.splash_text, 0, -8, 16776960);
    GL11.glPopMatrix();
    gui.drawString(self.base.font_renderer, "Minecraft Beta 1.7.3", 2, 2, 5263440);
    const var9 = "Copyright Mojang AB. Do not distribute.";
    gui.drawString(self.base.font_renderer, var9, self.base.width -% self.base.font_renderer.getStringWidth(var9) -% 2, self.base.height -% 10, 16777215);
    try oop.super(GuiMainMenu, "drawScreen", self, .{ var1, var2, var3 });
}
