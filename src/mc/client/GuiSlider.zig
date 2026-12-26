const std = @import("std");

const java = @import("java");

const EnumOptions = @import("EnumOptions.zig").EnumOptions;
const GameSettings = @import("GameSettings.zig");
const GuiButton = @import("GuiButton.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;
const oop = java.oop;

const GuiSlider = @This();

pub const Base = GuiButton;

const gl11 = @import("GL11.zig");

const GL11 = struct {
    const glColor4f = gl11.glColor4f;
};

pub const label_len = 256;

base: GuiButton,
slider_value: f32 = 1.0,
dragging: bool = false,
id_float: EnumOptions,
// The label once the slider has moved.
text: [label_len]u8 = undefined,

/// java: GuiSlider.<init>(IIILEnumOptions;Ljava/lang/String;F)V
pub fn init(id: i32, x: i32, y: i32, option: EnumOptions, label: []const u8, value: f32) GuiSlider {
    var base: GuiButton = .initSized(id, x, y, 150, 20, label);
    base.base.kind = .slider;
    return .{ .base = base, .id_float = option, .slider_value = value };
}

// GameSettings.getKeyBinding into storage the button's owner keeps.
pub fn optionLabel(settings: *const GameSettings, buffer: []u8, option: EnumOptions) error{ ArrayIndexOutOfBounds, OutOfMemory }![]u8 {
    var fixed: std.heap.FixedBufferAllocator = .init(buffer);
    return settings.getKeyBinding(fixed.allocator(), option);
}

/// java: GuiSlider.getHoverState(Z)I
pub fn getHoverState(_: *GuiSlider, _: bool) i32 {
    return 0;
}

// The value under the mouse, stored in the settings and shown.
fn slideTo(self: *GuiSlider, mc: *Minecraft, mouse_x: i32) !void {
    self.slider_value = @as(f32, @floatFromInt(mouse_x -% (self.base.x_position +% 4))) / @as(f32, @floatFromInt(self.base.width -% 8));
    if (self.slider_value < 0.0) {
        self.slider_value = 0.0;
    }

    if (self.slider_value > 1.0) {
        self.slider_value = 1.0;
    }

    try mc.game_settings.setOptionFloatValue(self.id_float, self.slider_value);
    self.base.display_string = optionLabel(mc.game_settings, &self.text, self.id_float) catch |err| @panic(@errorName(err));
}

/// java: GuiSlider.mouseDragged(LMinecraft;II)V
pub fn mouseDragged(self: *GuiSlider, mc: *Minecraft, mouse_x: i32, _: i32) void {
    if (self.base.enabled2) {
        if (self.dragging) {
            // Without a sound system the click that starts the drag has failed already.
            self.slideTo(mc, mouse_x) catch |err| @panic(@errorName(err));
        }

        GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
        const knob = self.base.x_position +% int.f2i(self.slider_value * @as(f32, @floatFromInt(self.base.width -% 8)));
        self.base.base.drawTexturedModalRect(knob, self.base.y_position, 0, 66, 4, 20);
        self.base.base.drawTexturedModalRect(knob +% 4, self.base.y_position, 196, 66, 4, 20);
    }
}

/// java: GuiSlider.mousePressed(LMinecraft;II)Z
pub fn mousePressed(self: *GuiSlider, mc: *Minecraft, x: i32, y: i32) anyerror!bool {
    if (try oop.super(GuiSlider, "mousePressed", self, .{ mc, x, y })) {
        try self.slideTo(mc, x);
        self.dragging = true;
        return true;
    } else {
        return false;
    }
}

/// java: GuiSlider.mouseReleased(II)V
pub fn mouseReleased(self: *GuiSlider, _: i32, _: i32) void {
    self.dragging = false;
}
