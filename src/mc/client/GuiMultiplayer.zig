const std = @import("std");

const java = @import("java");

const StringTranslate = @import("../misc/StringTranslate.zig");
const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");
const GuiTextField = @import("GuiTextField.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;
const oop = java.oop;

const GuiMultiplayer = @This();

pub const Base = GuiScreen;

base: GuiScreen,
parent_screen: *GuiScreen,
field_22111_h: ?GuiTextField = null,
buttons: [2]GuiButton = undefined,
// What GuiConnecting is built with.
connect_host: []u8 = &.{},
connect_port: i32 = 0,

/// java: GuiMultiplayer.<init>(LGuiScreen;)V
pub fn init(parent: *GuiScreen) GuiMultiplayer {
    var base: GuiScreen = .init();
    base.base.kind = .multiplayer;
    return .{ .base = base, .parent_screen = parent };
}

pub fn deinit(self: *GuiMultiplayer, gpa: std.mem.Allocator) void {
    if (self.field_22111_h) |*field| field.deinit();
    gpa.free(self.connect_host);
    self.base.deinit(gpa);
}

/// java: GuiMultiplayer.updateScreen()V
pub fn updateScreen(self: *GuiMultiplayer) anyerror!void {
    self.field_22111_h.?.updateCursorCounter();
}

/// java: GuiMultiplayer.initGui()V
pub fn initGui(self: *GuiMultiplayer) anyerror!void {
    const mc = self.base.mc;
    const gpa = mc.gpa;
    const var1 = StringTranslate.getInstance();
    Minecraft.lwjgl.enableRepeatEvents(true);
    self.base.control_list.clearRetainingCapacity();
    const center = int.idiv(self.base.width, 2);
    const quarter = int.idiv(self.base.height, 4);
    self.buttons[0] = .init(0, center -% 100, quarter +% 96 +% 12, var1.translateKey("multiplayer.connect"));
    try self.base.control_list.append(gpa, &self.buttons[0]);
    self.buttons[1] = .init(1, center -% 100, quarter +% 120 +% 12, var1.translateKey("gui.cancel"));
    try self.base.control_list.append(gpa, &self.buttons[1]);
    const var2 = try std.mem.replaceOwned(u8, gpa, mc.game_settings.last_server, "_", ":");
    defer gpa.free(var2);
    self.base.control_list.items[0].enabled = var2.len > 0;
    if (self.field_22111_h) |*old| old.deinit();
    self.field_22111_h = null;
    self.field_22111_h = try .init(gpa, &self.base, self.base.font_renderer, center -% 100, quarter -% 10 +% 50 +% 18, 200, 20, var2);
    self.field_22111_h.?.is_focused = true;
    self.field_22111_h.?.setMaxStringLength(128);
}

/// java: GuiMultiplayer.onGuiClosed()V
pub fn onGuiClosed(_: *GuiMultiplayer) anyerror!void {
    Minecraft.lwjgl.enableRepeatEvents(false);
}

// String.trim: everything up to and including the space.
fn trim(text: []const u8) []const u8 {
    var start: usize = 0;
    var end = text.len;
    while (start < end and text[start] <= ' ') start += 1;
    while (start < end and text[end - 1] <= ' ') end -= 1;
    return text[start..end];
}

// String.split(":"): trailing empty strings are dropped, unless nothing matched.
fn split(gpa: std.mem.Allocator, text: []const u8) !std.ArrayList([]const u8) {
    var parts: std.ArrayList([]const u8) = .empty;
    errdefer parts.deinit(gpa);
    var it = std.mem.splitScalar(u8, text, ':');
    while (it.next()) |part| try parts.append(gpa, part);
    if (parts.items.len > 1) {
        while (parts.items.len > 0 and parts.items[parts.items.len - 1].len == 0) _ = parts.pop();
    }
    return parts;
}

/// java: GuiMultiplayer.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiMultiplayer, button: *GuiButton) anyerror!void {
    const mc = self.base.mc;
    const gpa = mc.gpa;
    if (button.enabled) {
        if (button.id == 1) {
            try mc.displayGuiScreen(self.parent_screen);
        } else if (button.id == 0) {
            const text = try self.field_22111_h.?.getText(gpa);
            defer gpa.free(text);
            const var2 = trim(text);
            const settings = mc.game_settings;
            {
                const saved = try std.mem.replaceOwned(u8, settings.gpa, var2, ":", "_");
                errdefer settings.gpa.free(saved);
                try settings.loaded_strings.append(settings.gpa, saved);
                settings.last_server = saved;
            }
            settings.saveOptions();
            var parts = try split(gpa, var2);
            defer parts.deinit(gpa);
            var count = parts.items.len;
            var var3: [2][]const u8 = undefined;
            if (count > 0) var3[0] = parts.items[0];
            if (count > 1) var3[1] = parts.items[1];
            if (std.mem.startsWith(u8, var2, "[")) {
                if (std.mem.indexOfScalar(u8, var2, ']')) |var4| {
                    if (var4 > 0) {
                        const var5 = var2[1..var4];
                        var var6 = trim(var2[var4 + 1 ..]);
                        if (std.mem.startsWith(u8, var6, ":") and var6.len > 0) {
                            var6 = var6[1..];
                            var3 = .{ var5, var6 };
                            count = 2;
                        } else {
                            var3[0] = var5;
                            count = 1;
                        }
                    }
                }
            }

            if (count > 2) {
                var3[0] = var2;
                count = 1;
            }

            // A lone ":" splits to nothing and Java throws.
            if (count == 0) return error.ArrayIndexOutOfBounds;
            const host = try gpa.dupe(u8, var3[0]);
            gpa.free(self.connect_host);
            self.connect_host = host;
            self.connect_port = if (count > 1) parseIntWithDefault(var3[1], 25565) else 25565;
            // TODO(port: client-8) GuiConnecting(mc, connect_host, connect_port)
            try mc.displayGuiScreen(mc.newScreen(.connecting));
        }
    }
}

/// java: GuiMultiplayer.parseIntWithDefault(Ljava/lang/String;I)I
pub fn parseIntWithDefault(var1: []const u8, var2: i32) i32 {
    return int.parseInt(trim(var1)) catch var2;
}

/// java: GuiMultiplayer.keyTyped(CI)V
pub fn keyTyped(self: *GuiMultiplayer, var1: u16, var2: i32) anyerror!void {
    try self.field_22111_h.?.textboxKeyTyped(var1, var2);
    if (var1 == 13) {
        try oop.virtual(GuiScreen, "actionPerformed", &self.base, .{self.base.control_list.items[0]});
    }

    self.base.control_list.items[0].enabled = self.field_22111_h.?.text.items.len > 0;
}

/// java: GuiMultiplayer.mouseClicked(III)V
pub fn mouseClicked(self: *GuiMultiplayer, var1: i32, var2: i32, var3: i32) anyerror!void {
    try oop.super(GuiMultiplayer, "mouseClicked", self, .{ var1, var2, var3 });
    self.field_22111_h.?.mouseClicked(var1, var2, var3);
}

/// java: GuiMultiplayer.drawScreen(IIF)V
pub fn drawScreen(self: *GuiMultiplayer, var1: i32, var2: i32, var3: f32) anyerror!void {
    const var4 = StringTranslate.getInstance();
    const gui = &self.base.base;
    const font = self.base.font_renderer;
    self.base.drawDefaultBackground();
    const center = int.idiv(self.base.width, 2);
    const quarter = int.idiv(self.base.height, 4);
    gui.drawCenteredString(font, var4.translateKey("multiplayer.title"), center, quarter -% 60 +% 20, 16777215);
    gui.drawString(font, var4.translateKey("multiplayer.info1"), center -% 140, quarter -% 60 +% 60 +% 0, 10526880);
    gui.drawString(font, var4.translateKey("multiplayer.info2"), center -% 140, quarter -% 60 +% 60 +% 9, 10526880);
    gui.drawString(font, var4.translateKey("multiplayer.ipinfo"), center -% 140, quarter -% 60 +% 60 +% 36, 10526880);
    try self.field_22111_h.?.drawTextBox();
    try oop.super(GuiMultiplayer, "drawScreen", self, .{ var1, var2, var3 });
}
