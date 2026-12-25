const std = @import("std");

const java = @import("java");

const ChatAllowedCharacters = @import("../misc/ChatAllowedCharacters.zig");
const Gui = @import("Gui.zig");
const GuiScreen = @import("GuiScreen.zig");

const int = java.int;
const oop = java.oop;

const GuiTextField = @This();

pub const Base = Gui;

base: Gui = .{ .kind = .text_field },
gpa: std.mem.Allocator,
font_renderer: *Gui.FontRenderer,
x_pos: i32,
y_pos: i32,
width: i32,
height: i32,
// UTF-16, as a Java String counts it.
text: std.ArrayList(u16) = .empty,
max_string_length: i32 = 0,
cursor_counter: i32 = 0,
is_focused: bool = false,
is_enabled: bool = true,
parent_gui_screen: *GuiScreen,

/// java: GuiTextField.<init>(LGuiScreen;LFontRenderer;IIIILjava/lang/String;)V
pub fn init(gpa: std.mem.Allocator, parent: *GuiScreen, font: *Gui.FontRenderer, x: i32, y: i32, width: i32, height: i32, text: []const u8) !GuiTextField {
    var self: GuiTextField = .{ .gpa = gpa, .parent_gui_screen = parent, .font_renderer = font, .x_pos = x, .y_pos = y, .width = width, .height = height };
    try self.setText(text);
    return self;
}

pub fn deinit(self: *GuiTextField) void {
    self.text.deinit(self.gpa);
}

/// java: GuiTextField.setText(Ljava/lang/String;)V
pub fn setText(self: *GuiTextField, text: []const u8) !void {
    const units = try std.unicode.wtf8ToWtf16LeAlloc(self.gpa, text);
    self.text.deinit(self.gpa);
    self.text = .fromOwnedSlice(units);
}

/// java: GuiTextField.getText()Ljava/lang/String;
pub fn getText(self: *const GuiTextField, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    return std.unicode.wtf16LeToWtf8Alloc(gpa, self.text.items);
}

/// java: GuiTextField.updateCursorCounter()V
pub fn updateCursorCounter(self: *GuiTextField) void {
    self.cursor_counter +%= 1;
}

fn length(self: *const GuiTextField) i32 {
    return @intCast(self.text.items.len);
}

/// java: GuiTextField.textboxKeyTyped(CI)V
pub fn textboxKeyTyped(self: *GuiTextField, char: u16, key: i32) !void {
    if (self.is_enabled and self.is_focused) {
        if (char == 9) {
            oop.virtual(GuiScreen, "selectNextField", self.parent_gui_screen, .{});
        }

        if (char == 22) {
            const clipboard = GuiScreen.getClipboardString() orelse "";
            const units = try std.unicode.wtf8ToWtf16LeAlloc(self.gpa, clipboard);
            defer self.gpa.free(units);

            var count: i32 = 32 -% self.length();
            if (count > @as(i32, @intCast(units.len))) {
                count = @intCast(units.len);
            }

            if (count > 0) {
                try self.text.appendSlice(self.gpa, units[0..@intCast(count)]);
            }
        }

        if (key == 14 and self.length() > 0) {
            _ = self.text.pop();
        }

        if (std.mem.indexOfScalar(u16, ChatAllowedCharacters.allowedCharacters, char) != null and (self.length() < self.max_string_length or self.max_string_length == 0)) {
            try self.text.append(self.gpa, char);
        }
    }
}

/// java: GuiTextField.mouseClicked(III)V
pub fn mouseClicked(self: *GuiTextField, x: i32, y: i32, _: i32) void {
    const inside = self.is_enabled and x >= self.x_pos and x < self.x_pos +% self.width and y >= self.y_pos and y < self.y_pos +% self.height;
    self.setFocused(inside);
}

/// java: GuiTextField.setFocused(Z)V
pub fn setFocused(self: *GuiTextField, focused: bool) void {
    if (focused and !self.is_focused) {
        self.cursor_counter = 0;
    }

    self.is_focused = focused;
}

/// java: GuiTextField.drawTextBox()V
pub fn drawTextBox(self: *GuiTextField) !void {
    self.base.drawRect(self.x_pos -% 1, self.y_pos -% 1, self.x_pos +% self.width +% 1, self.y_pos +% self.height +% 1, -6250336);
    self.base.drawRect(self.x_pos, self.y_pos, self.x_pos +% self.width, self.y_pos +% self.height, -16777216);
    const text = try self.getText(self.gpa);
    defer self.gpa.free(text);
    const y = self.y_pos +% int.idiv(self.height -% 8, 2);
    if (self.is_enabled) {
        const cursor = self.is_focused and int.irem(int.idiv(self.cursor_counter, 6), 2) == 0;
        const shown = try std.mem.concat(self.gpa, u8, &.{ text, if (cursor) "_" else "" });
        defer self.gpa.free(shown);
        self.base.drawString(self.font_renderer, shown, self.x_pos +% 4, y, 14737632);
    } else {
        self.base.drawString(self.font_renderer, text, self.x_pos +% 4, y, 7368816);
    }
}

/// java: GuiTextField.setMaxStringLength(I)V
pub fn setMaxStringLength(self: *GuiTextField, max: i32) void {
    self.max_string_length = max;
}
