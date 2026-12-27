const std = @import("std");

const java = @import("java");

const StringTranslate = @import("../misc/StringTranslate.zig");
const EnumOptions = @import("EnumOptions.zig").EnumOptions;
const GameSettings = @import("GameSettings.zig");
const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");
const GuiSlider = @import("GuiSlider.zig");
const GuiSmallButton = @import("GuiSmallButton.zig");
const ScaledResolution = @import("ScaledResolution.zig");

const int = java.int;
const oop = java.oop;

const GuiVideoSettings = @This();

pub const Base = GuiScreen;

/// java: GuiVideoSettings.<clinit>()V
const field_22108_k = [_]EnumOptions{ .GRAPHICS, .RENDER_DISTANCE, .AMBIENT_OCCLUSION, .FRAMERATE_LIMIT, .ANAGLYPH, .VIEW_BOBBING, .GUI_SCALE, .ADVANCED_OPENGL };

base: GuiScreen,
field_22110_h: *GuiScreen,
field_22107_a: []const u8 = "Video Settings",
gui_game_settings: *GameSettings,
small_buttons: [field_22108_k.len]GuiSmallButton = undefined,
sliders: [field_22108_k.len]GuiSlider = undefined,
done: GuiButton = undefined,
// The small buttons' labels, by option ordinal.
labels: [std.enums.values(EnumOptions).len][GuiSlider.label_len]u8 = undefined,

/// java: GuiVideoSettings.<init>(LGuiScreen;LGameSettings;)V
pub fn init(parent: *GuiScreen, settings: *GameSettings) GuiVideoSettings {
    var base: GuiScreen = .init();
    base.base.kind = .video_settings;
    return .{ .base = base, .field_22110_h = parent, .gui_game_settings = settings };
}

pub fn deinit(self: *GuiVideoSettings, gpa: std.mem.Allocator) void {
    self.base.deinit(gpa);
}

/// java: GuiVideoSettings.initGui()V
pub fn initGui(self: *GuiVideoSettings) anyerror!void {
    const gpa = self.base.mc.gpa;
    const settings = self.gui_game_settings;
    const translate = StringTranslate.getInstance();
    self.field_22107_a = translate.translateKey("options.videoTitle");

    for (field_22108_k, 0..) |option, slot| {
        const i: i32 = @intCast(slot);
        const x = int.idiv(self.base.width, 2) -% 155 +% int.irem(i, 2) *% 160;
        const y = int.idiv(self.base.height, 6) +% 24 *% (i >> 1);
        const id = option.returnEnumOrdinal();
        if (!option.getEnumFloat()) {
            const label = try GuiSlider.optionLabel(settings, &self.labels[@intCast(id)], option);
            self.small_buttons[slot] = .initOption(id, x, y, option, label);
            try self.base.control_list.append(gpa, &self.small_buttons[slot].base);
        } else {
            const slider = &self.sliders[slot];
            slider.* = .init(id, x, y, option, "", settings.getOptionFloatValue(option));
            slider.base.display_string = try GuiSlider.optionLabel(settings, &slider.text, option);
            try self.base.control_list.append(gpa, &slider.base);
        }
    }

    self.done = .init(200, int.idiv(self.base.width, 2) -% 100, int.idiv(self.base.height, 6) +% 168, translate.translateKey("gui.done"));
    try self.base.control_list.append(gpa, &self.done);
}

/// java: GuiVideoSettings.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiVideoSettings, button: *GuiButton) anyerror!void {
    const mc = self.base.mc;
    if (button.enabled) {
        if (button.id < 100 and oop.instanceOf(GuiSmallButton, button)) {
            try self.gui_game_settings.setOptionValue(oop.cast(GuiSmallButton, button).returnEnumOptions().?, 1);
            button.display_string = try GuiSlider.optionLabel(self.gui_game_settings, &self.labels[@intCast(button.id)], EnumOptions.getEnumOptions(button.id).?);
        }

        if (button.id == 200) {
            mc.game_settings.saveOptions();
            try mc.displayGuiScreen(self.field_22110_h);
        }

        const resolution: ScaledResolution = .init(mc.game_settings, mc.display_width, mc.display_height);
        const width = resolution.getScaledWidth();
        const height = resolution.getScaledHeight();
        try self.base.setWorldAndResolution(mc, width, height);
    }
}

/// java: GuiVideoSettings.drawScreen(IIF)V
pub fn drawScreen(self: *GuiVideoSettings, mouse_x: i32, mouse_y: i32, partial: f32) anyerror!void {
    self.base.drawDefaultBackground();
    self.base.base.drawCenteredString(self.base.font_renderer, self.field_22107_a, int.idiv(self.base.width, 2), 20, 16777215);
    try oop.super(GuiVideoSettings, "drawScreen", self, .{ mouse_x, mouse_y, partial });
}
