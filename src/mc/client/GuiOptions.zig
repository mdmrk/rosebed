const std = @import("std");

const java = @import("java");

const StringTranslate = @import("../misc/StringTranslate.zig");
const EnumOptions = @import("EnumOptions.zig").EnumOptions;
const GameSettings = @import("GameSettings.zig");
const GuiButton = @import("GuiButton.zig");
const GuiControls = @import("GuiControls.zig");
const GuiScreen = @import("GuiScreen.zig");
const GuiSlider = @import("GuiSlider.zig");
const GuiSmallButton = @import("GuiSmallButton.zig");
const GuiVideoSettings = @import("GuiVideoSettings.zig");

const int = java.int;
const oop = java.oop;

const GuiOptions = @This();

pub const Base = GuiScreen;

/// java: GuiOptions.<clinit>()V
const field_22135_k = [_]EnumOptions{ .MUSIC, .SOUND, .INVERT_MOUSE, .SENSITIVITY, .DIFFICULTY };

base: GuiScreen,
parent_screen: *GuiScreen,
screen_title: []const u8 = "Options",
options: *GameSettings,
small_buttons: [field_22135_k.len]GuiSmallButton = undefined,
sliders: [field_22135_k.len]GuiSlider = undefined,
buttons: [3]GuiButton = undefined,
// The small buttons' labels, by option ordinal.
labels: [std.enums.values(EnumOptions).len][GuiSlider.label_len]u8 = undefined,

/// java: GuiOptions.<init>(LGuiScreen;LGameSettings;)V
pub fn init(parent: *GuiScreen, options: *GameSettings) GuiOptions {
    var base: GuiScreen = .init();
    base.base.kind = .options;
    return .{ .base = base, .parent_screen = parent, .options = options };
}

pub fn deinit(self: *GuiOptions, gpa: std.mem.Allocator) void {
    self.base.deinit(gpa);
}

/// java: GuiOptions.initGui()V
pub fn initGui(self: *GuiOptions) anyerror!void {
    const gpa = self.base.mc.gpa;
    const translate = StringTranslate.getInstance();
    self.screen_title = translate.translateKey("options.title");

    for (field_22135_k, 0..) |option, slot| {
        const i: i32 = @intCast(slot);
        const x = int.idiv(self.base.width, 2) -% 155 +% int.irem(i, 2) *% 160;
        const y = int.idiv(self.base.height, 6) +% 24 *% (i >> 1);
        const id = option.returnEnumOrdinal();
        if (!option.getEnumFloat()) {
            const label = try GuiSlider.optionLabel(self.options, &self.labels[@intCast(id)], option);
            self.small_buttons[slot] = .initOption(id, x, y, option, label);
            try self.base.control_list.append(gpa, &self.small_buttons[slot].base);
        } else {
            const slider = &self.sliders[slot];
            slider.* = .init(id, x, y, option, "", self.options.getOptionFloatValue(option));
            slider.base.display_string = try GuiSlider.optionLabel(self.options, &slider.text, option);
            try self.base.control_list.append(gpa, &slider.base);
        }
    }

    const x = int.idiv(self.base.width, 2) -% 100;
    const top = int.idiv(self.base.height, 6);
    self.buttons[0] = .init(101, x, top +% 96 +% 12, translate.translateKey("options.video"));
    try self.base.control_list.append(gpa, &self.buttons[0]);
    self.buttons[1] = .init(100, x, top +% 120 +% 12, translate.translateKey("options.controls"));
    try self.base.control_list.append(gpa, &self.buttons[1]);
    self.buttons[2] = .init(200, x, top +% 168, translate.translateKey("gui.done"));
    try self.base.control_list.append(gpa, &self.buttons[2]);
}

/// java: GuiOptions.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiOptions, button: *GuiButton) anyerror!void {
    const mc = self.base.mc;
    if (button.enabled) {
        if (button.id < 100 and oop.instanceOf(GuiSmallButton, button)) {
            try self.options.setOptionValue(oop.cast(GuiSmallButton, button).returnEnumOptions().?, 1);
            button.display_string = try GuiSlider.optionLabel(self.options, &self.labels[@intCast(button.id)], EnumOptions.getEnumOptions(button.id).?);
        }

        if (button.id == 101) {
            mc.game_settings.saveOptions();
            if (mc.video_settings) |*old| old.deinit(mc.gpa);
            mc.video_settings = .init(&self.base, self.options);
            try mc.displayGuiScreen(&mc.video_settings.?.base);
        }

        if (button.id == 100) {
            mc.game_settings.saveOptions();
            if (mc.controls) |*old| old.deinit(mc.gpa);
            mc.controls = .init(&self.base, self.options);
            try mc.displayGuiScreen(&mc.controls.?.base);
        }

        if (button.id == 200) {
            mc.game_settings.saveOptions();
            try mc.displayGuiScreen(self.parent_screen);
        }
    }
}

/// java: GuiOptions.drawScreen(IIF)V
pub fn drawScreen(self: *GuiOptions, mouse_x: i32, mouse_y: i32, partial: f32) anyerror!void {
    self.base.drawDefaultBackground();
    self.base.base.drawCenteredString(self.base.font_renderer, self.screen_title, int.idiv(self.base.width, 2), 20, 16777215);
    try oop.super(GuiOptions, "drawScreen", self, .{ mouse_x, mouse_y, partial });
}
