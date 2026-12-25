const EnumOptions = @import("EnumOptions.zig").EnumOptions;
const GuiButton = @import("GuiButton.zig");

const GuiSmallButton = @This();

pub const Base = GuiButton;

base: GuiButton,
enum_options: ?EnumOptions,

/// java: GuiSmallButton.<init>(IIILjava/lang/String;)V
pub fn init(id: i32, x: i32, y: i32, text: []const u8) GuiSmallButton {
    return initOption(id, x, y, null, text);
}

/// java: GuiSmallButton.<init>(IIIIILjava/lang/String;)V
pub fn initSized(id: i32, x: i32, y: i32, width: i32, height: i32, text: []const u8) GuiSmallButton {
    var base: GuiButton = .initSized(id, x, y, width, height, text);
    base.base.kind = .small_button;
    return .{ .base = base, .enum_options = null };
}

/// java: GuiSmallButton.<init>(IIILEnumOptions;Ljava/lang/String;)V
pub fn initOption(id: i32, x: i32, y: i32, option: ?EnumOptions, text: []const u8) GuiSmallButton {
    var base: GuiButton = .initSized(id, x, y, 150, 20, text);
    base.base.kind = .small_button;
    return .{ .base = base, .enum_options = option };
}

/// java: GuiSmallButton.returnEnumOptions()LEnumOptions;
pub fn returnEnumOptions(self: *const GuiSmallButton) ?EnumOptions {
    return self.enum_options;
}
