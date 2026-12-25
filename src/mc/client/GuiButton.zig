const java = @import("java");

const Gui = @import("Gui.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;
const oop = java.oop;

const GuiButton = @This();

pub const Base = Gui;

// TODO(port: GL11)
const GL11 = struct {
    const GL_TEXTURE_2D: i32 = 3553;

    fn glBindTexture(_: i32, _: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
};

base: Gui = .{ .kind = .button },
width: i32 = 200,
height: i32 = 20,
x_position: i32,
y_position: i32,
display_string: []const u8,
id: i32,
enabled: bool = true,
enabled2: bool = true,

/// java: GuiButton.<init>(IIILjava/lang/String;)V
pub fn init(id: i32, x: i32, y: i32, text: []const u8) GuiButton {
    return initSized(id, x, y, 200, 20, text);
}

/// java: GuiButton.<init>(IIIIILjava/lang/String;)V
pub fn initSized(id: i32, x: i32, y: i32, width: i32, height: i32, text: []const u8) GuiButton {
    return .{ .id = id, .x_position = x, .y_position = y, .width = width, .height = height, .display_string = text };
}

/// java: GuiButton.getHoverState(Z)I
pub fn getHoverState(self: *GuiButton, hovered: bool) i32 {
    var state: i8 = 1;
    if (!self.enabled) {
        state = 0;
    } else if (hovered) {
        state = 2;
    }

    return state;
}

fn contains(self: *const GuiButton, x: i32, y: i32) bool {
    return x >= self.x_position and y >= self.y_position and x < self.x_position +% self.width and y < self.y_position +% self.height;
}

/// java: GuiButton.drawButton(LMinecraft;II)V
pub fn drawButton(self: *GuiButton, mc: *Minecraft, mouse_x: i32, mouse_y: i32) void {
    if (self.enabled2) {
        const font = &mc.font_renderer;
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, mc.render_engine.getTexture("/gui/gui.png"));
        GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
        const hovered = self.contains(mouse_x, mouse_y);
        const state = oop.virtual(GuiButton, "getHoverState", self, .{hovered});
        const half = int.idiv(self.width, 2);
        const v = 46 +% state *% 20;
        self.base.drawTexturedModalRect(self.x_position, self.y_position, 0, v, half, self.height);
        self.base.drawTexturedModalRect(self.x_position +% half, self.y_position, 200 -% half, v, half, self.height);
        oop.virtual(GuiButton, "mouseDragged", self, .{ mc, mouse_x, mouse_y });
        const color: i32 = if (!self.enabled) -6250336 else if (hovered) 16777120 else 14737632;
        self.base.drawCenteredString(font, self.display_string, self.x_position +% int.idiv(self.width, 2), self.y_position +% int.idiv(self.height -% 8, 2), color);
    }
}

/// java: GuiButton.mouseDragged(LMinecraft;II)V
pub fn mouseDragged(_: *GuiButton, _: *Minecraft, _: i32, _: i32) void {}

/// java: GuiButton.mouseReleased(II)V
pub fn mouseReleased(_: *GuiButton, _: i32, _: i32) void {}

/// java: GuiButton.mousePressed(LMinecraft;II)Z
pub fn mousePressed(self: *GuiButton, _: *Minecraft, x: i32, y: i32) bool {
    return self.enabled and self.contains(x, y);
}
