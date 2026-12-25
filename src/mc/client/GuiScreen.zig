const std = @import("std");

const java = @import("java");

const Gui = @import("Gui.zig");
const GuiButton = @import("GuiButton.zig");
const GuiParticle = @import("GuiParticle.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;
const oop = java.oop;

const GuiScreen = @This();

pub const Base = Gui;

// TODO(port: GL11)
const GL11 = struct {
    const GL_LIGHTING: i32 = 2896;
    const GL_FOG: i32 = 2912;
    const GL_TEXTURE_2D: i32 = 3553;

    fn glDisable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glBindTexture(_: i32, _: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
};

// TODO(port: Tessellator)
const Tessellator = struct {
    fn startDrawingQuads() void {
        @panic("TODO(port: Tessellator)");
    }
    fn setColorOpaque_I(_: i32) void {
        @panic("TODO(port: Tessellator)");
    }
    fn addVertexWithUV(_: f64, _: f64, _: f64, _: f64, _: f64) void {
        @panic("TODO(port: Tessellator)");
    }
    fn draw() void {
        @panic("TODO(port: Tessellator)");
    }
};

// TODO(port: client-7) the screens that are not ported yet: which one it is, and nothing they do
pub const Screen = enum { unused, main_menu, game_over, sleep_mp, conflict_warning, connecting, ingame_menu, inventory, chat, connect_failed };

base: Gui = .{ .kind = .screen },
screen: ?Screen = null,
mc: *Minecraft = undefined,
width: i32 = 0,
height: i32 = 0,
// Whoever adds a button owns it.
control_list: std.ArrayList(*GuiButton) = .empty,
field_948_f: bool = false,
font_renderer: *Gui.FontRenderer = undefined,
field_25091_h: ?GuiParticle = null,
selected_button: ?*GuiButton = null,
/// What a Java subclass's deleteWorld does (a test's).
delete_world_override: ?*const fn (*GuiScreen, bool, i32) anyerror!void = null,

/// java: GuiScreen.<init>()V
pub fn init() GuiScreen {
    return .{};
}

pub fn deinit(self: *GuiScreen, gpa: std.mem.Allocator) void {
    self.control_list.deinit(gpa);
    if (self.field_25091_h) |*particles| particles.deinit(gpa);
}

/// java: GuiScreen.drawScreen(IIF)V
pub fn drawScreen(self: *GuiScreen, mouse_x: i32, mouse_y: i32, _: f32) anyerror!void {
    var i: usize = 0;
    while (i < self.control_list.items.len) : (i += 1) {
        self.control_list.items[i].drawButton(self.mc, mouse_x, mouse_y);
    }
}

/// java: GuiScreen.keyTyped(CI)V
pub fn keyTyped(self: *GuiScreen, _: u16, key: i32) anyerror!void {
    if (key == 1) {
        try self.mc.displayGuiScreen(null);
        try self.mc.setIngameFocus();
    }
}

// AWT's clipboard, which the window backend provides.
/// java: GuiScreen.getClipboardString()Ljava/lang/String;
pub fn getClipboardString() ?[]const u8 {
    return Minecraft.lwjgl.getClipboardString();
}

/// java: GuiScreen.mouseClicked(III)V
pub fn mouseClicked(self: *GuiScreen, x: i32, y: i32, button: i32) anyerror!void {
    if (button == 0) {
        var i: usize = 0;
        while (i < self.control_list.items.len) : (i += 1) {
            const control = self.control_list.items[i];
            if (oop.virtual(GuiButton, "mousePressed", control, .{ self.mc, x, y })) {
                self.selected_button = control;
                self.mc.snd_manager.playSoundFX("random.click", 1.0, 1.0);
                try oop.virtual(GuiScreen, "actionPerformed", self, .{control});
            }
        }
    }
}

/// java: GuiScreen.mouseMovedOrUp(III)V
pub fn mouseMovedOrUp(self: *GuiScreen, x: i32, y: i32, button: i32) anyerror!void {
    if (self.selected_button != null and button == 0) {
        oop.virtual(GuiButton, "mouseReleased", self.selected_button.?, .{ x, y });
        self.selected_button = null;
    }
}

/// java: GuiScreen.actionPerformed(LGuiButton;)V
pub fn actionPerformed(_: *GuiScreen, _: *GuiButton) anyerror!void {}

/// java: GuiScreen.setWorldAndResolution(LMinecraft;II)V
pub fn setWorldAndResolution(self: *GuiScreen, mc: *Minecraft, width: i32, height: i32) anyerror!void {
    if (self.field_25091_h) |*particles| particles.deinit(mc.gpa);
    self.field_25091_h = .init(mc);
    self.mc = mc;
    self.font_renderer = &mc.font_renderer;
    self.width = width;
    self.height = height;
    self.control_list.clearRetainingCapacity();
    try oop.virtual(GuiScreen, "initGui", self, .{});
}

/// java: GuiScreen.initGui()V
pub fn initGui(_: *GuiScreen) anyerror!void {}

/// java: GuiScreen.handleInput()V
pub fn handleInput(self: *GuiScreen) anyerror!void {
    while (Minecraft.lwjgl.mouseNext()) {
        try oop.virtual(GuiScreen, "handleMouseInput", self, .{});
    }

    while (Minecraft.lwjgl.keyboardNext()) {
        try oop.virtual(GuiScreen, "handleKeyboardInput", self, .{});
    }
}

/// java: GuiScreen.handleMouseInput()V
pub fn handleMouseInput(self: *GuiScreen) anyerror!void {
    const lwjgl = &Minecraft.lwjgl;
    const pressed = lwjgl.getEventButtonState();
    const x = int.idiv(lwjgl.getEventX() *% self.width, self.mc.display_width);
    const y = self.height -% int.idiv(lwjgl.getEventY() *% self.height, self.mc.display_height) -% 1;
    if (pressed) {
        try oop.virtual(GuiScreen, "mouseClicked", self, .{ x, y, lwjgl.getEventButton() });
    } else {
        try oop.virtual(GuiScreen, "mouseMovedOrUp", self, .{ x, y, lwjgl.getEventButton() });
    }
}

/// java: GuiScreen.handleKeyboardInput()V
pub fn handleKeyboardInput(self: *GuiScreen) anyerror!void {
    const lwjgl = &Minecraft.lwjgl;
    if (lwjgl.getEventKeyState()) {
        // Keyboard.KEY_F11
        if (lwjgl.getEventKey() == 87) {
            self.mc.toggleFullscreen();
            return;
        }

        try oop.virtual(GuiScreen, "keyTyped", self, .{ lwjgl.getEventCharacter(), lwjgl.getEventKey() });
    }
}

/// java: GuiScreen.updateScreen()V
pub fn updateScreen(_: *GuiScreen) anyerror!void {}

/// java: GuiScreen.onGuiClosed()V
pub fn onGuiClosed(_: *GuiScreen) anyerror!void {}

/// java: GuiScreen.drawDefaultBackground()V
pub fn drawDefaultBackground(self: *GuiScreen) void {
    self.drawWorldBackground(0);
}

/// java: GuiScreen.drawWorldBackground(I)V
pub fn drawWorldBackground(self: *GuiScreen, offset: i32) void {
    if (self.mc.the_world != null) {
        self.base.drawGradientRect(0, 0, self.width, self.height, -1072689136, -804253680);
    } else {
        self.drawBackground(offset);
    }
}

/// java: GuiScreen.drawBackground(I)V
pub fn drawBackground(self: *GuiScreen, offset: i32) void {
    GL11.glDisable(GL11.GL_LIGHTING);
    GL11.glDisable(GL11.GL_FOG);
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, self.mc.render_engine.getTexture("/gui/background.png"));
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    const tile: f32 = 32.0;
    Tessellator.startDrawingQuads();
    Tessellator.setColorOpaque_I(4210752);
    const width: f32 = @floatFromInt(self.width);
    const height: f32 = @floatFromInt(self.height);
    const shift: f32 = @floatFromInt(offset);
    const top: f64 = @floatFromInt(0 +% offset);
    Tessellator.addVertexWithUV(0.0, @floatFromInt(self.height), 0.0, 0.0, height / tile + shift);
    Tessellator.addVertexWithUV(@floatFromInt(self.width), @floatFromInt(self.height), 0.0, width / tile, height / tile + shift);
    Tessellator.addVertexWithUV(@floatFromInt(self.width), 0.0, 0.0, width / tile, top);
    Tessellator.addVertexWithUV(0.0, 0.0, 0.0, 0.0, top);
    Tessellator.draw();
}

/// java: GuiScreen.doesGuiPauseGame()Z
pub fn doesGuiPauseGame(_: *GuiScreen) bool {
    return true;
}

/// java: GuiScreen.deleteWorld(ZI)V
pub fn deleteWorld(self: *GuiScreen, yes: bool, world: i32) anyerror!void {
    if (self.delete_world_override) |delete| try delete(self, yes, world);
}

/// java: GuiScreen.selectNextField()V
pub fn selectNextField(_: *GuiScreen) void {}
