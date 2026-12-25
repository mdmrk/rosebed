const std = @import("std");

const java = @import("java");

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const TileEntity = @import("../block/TileEntity.zig");
const TileEntitySign = @import("../block/TileEntitySign.zig");
const ChatAllowedCharacters = @import("../misc/ChatAllowedCharacters.zig");
const Packet130UpdateSign = @import("../net/Packet130UpdateSign.zig");
const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;
const oop = java.oop;

const GuiEditSign = @This();

pub const Base = GuiScreen;

// TODO(port: GL11)
const GL11 = struct {
    fn glPushMatrix() void {
        @panic("TODO(port: GL11)");
    }
    fn glPopMatrix() void {
        @panic("TODO(port: GL11)");
    }
    fn glTranslatef(_: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
    fn glScalef(_: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
    fn glRotatef(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
};

// TODO(port: render-4)
const TileEntityRenderer = struct {
    fn renderTileEntityAt(_: *TileEntity, _: f64, _: f64, _: f64, _: f32) void {
        @panic("TODO(port: render-4)");
    }
};

/// java: GuiEditSign.<clinit>()V
const allowed_characters = ChatAllowedCharacters.allowedCharacters;

base: GuiScreen,
screen_title: []const u8 = "Edit sign message:",
entity_sign: *TileEntitySign,
update_counter: i32 = 0,
edit_line: i32 = 0,
button: GuiButton = undefined,

/// java: GuiEditSign.<init>(LTileEntitySign;)V
pub fn init(sign: *TileEntitySign) GuiEditSign {
    var base: GuiScreen = .init();
    base.base.kind = .edit_sign;
    return .{ .base = base, .entity_sign = sign };
}

pub fn deinit(self: *GuiEditSign, gpa: std.mem.Allocator) void {
    self.base.deinit(gpa);
}

/// java: GuiEditSign.initGui()V
pub fn initGui(self: *GuiEditSign) anyerror!void {
    self.base.control_list.clearRetainingCapacity();
    Minecraft.lwjgl.enableRepeatEvents(true);
    self.button = .init(0, int.idiv(self.base.width, 2) -% 100, int.idiv(self.base.height, 4) +% 120, "Done");
    try self.base.control_list.append(self.base.mc.gpa, &self.button);
}

/// java: GuiEditSign.onGuiClosed()V
pub fn onGuiClosed(self: *GuiEditSign) anyerror!void {
    const mc = self.base.mc;
    Minecraft.lwjgl.enableRepeatEvents(false);
    if (mc.the_world.?.multiplayer_world) {
        const sign = self.entity_sign;
        const packet = try Packet130UpdateSign.initSign(mc.gpa, sign.base.x_coord, sign.base.y_coord, sign.base.z_coord, sign.sign_text);
        mc.getSendQueue().?.addToSendQueue(&packet.base);
    }
}

/// java: GuiEditSign.updateScreen()V
pub fn updateScreen(self: *GuiEditSign) anyerror!void {
    self.update_counter +%= 1;
}

/// java: GuiEditSign.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiEditSign, button: *GuiButton) anyerror!void {
    if (button.enabled) {
        if (button.id == 0) {
            self.entity_sign.base.onInventoryChanged();
            try self.base.mc.displayGuiScreen(null);
        }
    }
}

// substring(0, length() - 1): one UTF-16 unit less, which may leave half of a surrogate pair.
fn dropLastUnit(gpa: std.mem.Allocator, text: []const u8) std.mem.Allocator.Error![]const u8 {
    var start = text.len - 1;
    while (start > 0 and (text[start] & 0xC0) == 0x80) start -= 1;
    if (text.len - start < 4) return text[0..start];
    const code = std.unicode.wtf8Decode(text[start..]) catch unreachable;
    var high: [4]u8 = undefined;
    const len = std.unicode.wtf8Encode(@intCast(0xD800 + ((code - 0x10000) >> 10)), &high) catch unreachable;
    return std.mem.concat(gpa, u8, &.{ text[0..start], high[0..len] });
}

/// java: GuiEditSign.keyTyped(CI)V
pub fn keyTyped(self: *GuiEditSign, char: u16, key: i32) anyerror!void {
    if (key == 200) {
        self.edit_line = (self.edit_line -% 1) & 3;
    }

    if (key == 208 or key == 28) {
        self.edit_line = (self.edit_line +% 1) & 3;
    }

    // The sign's allocator stands in for the garbage collector: old lines are not freed.
    const gpa = self.entity_sign.gpa;
    const line = &self.entity_sign.sign_text[@intCast(self.edit_line)];
    if (key == 14 and java.string.length(line.*) > 0) {
        line.* = try dropLastUnit(gpa, line.*);
    }

    if (std.mem.findScalar(u16, allowed_characters, char) != null and java.string.length(line.*) < 15) {
        var encoded: [4]u8 = undefined;
        const len = try std.unicode.wtf8Encode(char, &encoded);
        line.* = try std.mem.concat(gpa, u8, &.{ line.*, encoded[0..len] });
    }
}

/// java: GuiEditSign.drawScreen(IIF)V
pub fn drawScreen(self: *GuiEditSign, mouse_x: i32, mouse_y: i32, partial: f32) anyerror!void {
    self.base.drawDefaultBackground();
    self.base.base.drawCenteredString(self.base.font_renderer, self.screen_title, int.idiv(self.base.width, 2), 40, 16777215);
    GL11.glPushMatrix();
    GL11.glTranslatef(@floatFromInt(int.idiv(self.base.width, 2)), 0.0, 50.0);
    const scale: f32 = 93.75;
    GL11.glScalef(-scale, -scale, -scale);
    GL11.glRotatef(180.0, 0.0, 1.0, 0.0);
    const block = self.entity_sign.base.getBlockType();
    if (block == Block.blocksList[@intCast(Blocks.id.signPost)]) {
        const angle = @as(f32, @floatFromInt(self.entity_sign.base.getBlockMetadata() *% 360)) / 16.0;
        GL11.glRotatef(angle, 0.0, 1.0, 0.0);
        GL11.glTranslatef(0.0, -1.0625, 0.0);
    } else {
        const meta = self.entity_sign.base.getBlockMetadata();
        var angle: f32 = 0.0;
        if (meta == 2) {
            angle = 180.0;
        }

        if (meta == 4) {
            angle = 90.0;
        }

        if (meta == 5) {
            angle = -90.0;
        }

        GL11.glRotatef(angle, 0.0, 1.0, 0.0);
        GL11.glTranslatef(0.0, -1.0625, 0.0);
    }

    if (int.irem(int.idiv(self.update_counter, 6), 2) == 0) {
        self.entity_sign.line_being_edited = self.edit_line;
    }

    TileEntityRenderer.renderTileEntityAt(&self.entity_sign.base, -0.5, -0.75, -0.5, 0.0);
    self.entity_sign.line_being_edited = -1;
    GL11.glPopMatrix();
    try oop.super(GuiEditSign, "drawScreen", self, .{ mouse_x, mouse_y, partial });
}
