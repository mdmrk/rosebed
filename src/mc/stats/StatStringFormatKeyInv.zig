const std = @import("std");

const java = @import("java");

const Minecraft = @import("../client/Minecraft.zig");
const IStatStringFormat = @import("IStatStringFormat.zig");

const StatStringFormatKeyInv = @This();

mc: *Minecraft,

/// java: StatStringFormatKeyInv.<init>(LMinecraft;)V
pub fn init(mc: *Minecraft) StatStringFormatKeyInv {
    return .{ .mc = mc };
}

pub fn statStringFormat(self: *StatStringFormatKeyInv) IStatStringFormat {
    return .{ .ptr = self, .vtable = &vtable };
}

const vtable: IStatStringFormat.VTable = .{ .formatString = call };

fn call(ptr: *anyopaque, gpa: std.mem.Allocator, text: []const u8) java.Format.Error![]u8 {
    return formatString(@ptrCast(@alignCast(ptr)), gpa, text);
}

/// java: StatStringFormatKeyInv.formatString(Ljava/lang/String;)Ljava/lang/String;
pub fn formatString(self: *StatStringFormatKeyInv, gpa: std.mem.Allocator, text: []const u8) java.Format.Error![]u8 {
    const name = keyName(self.mc.game_settings.key_bind_inventory.key_code) orelse "null";
    return java.Format.format(gpa, text, &.{.{ .string = name }});
}

/// `org.lwjgl.input.Keyboard.getKeyName` (LWJGL 2). The platform layer owns the key codes.
pub fn keyName(code: i32) ?[]const u8 {
    if (code < 0 or code >= key_names.len) return null;
    return key_names[@intCast(code)];
}

const key_names = blk: {
    var names: [256]?[]const u8 = @splat(null);
    // Consecutive codes, starting at the number.
    const runs = .{
        .{ 0, .{ "NONE", "ESCAPE", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "MINUS", "EQUALS", "BACK", "TAB", "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "LBRACKET", "RBRACKET", "RETURN", "LCONTROL", "A", "S", "D", "F", "G", "H", "J", "K", "L", "SEMICOLON", "APOSTROPHE", "GRAVE", "LSHIFT", "BACKSLASH", "Z", "X", "C", "V", "B", "N", "M", "COMMA", "PERIOD", "SLASH", "RSHIFT", "MULTIPLY", "LMENU", "SPACE", "CAPITAL", "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "NUMLOCK", "SCROLL", "NUMPAD7", "NUMPAD8", "NUMPAD9", "SUBTRACT", "NUMPAD4", "NUMPAD5", "NUMPAD6", "ADD", "NUMPAD1", "NUMPAD2", "NUMPAD3", "NUMPAD0", "DECIMAL" } },
        .{ 87, .{ "F11", "F12" } },
        .{ 100, .{ "F13", "F14", "F15", "F16", "F17", "F18" } },
        .{ 112, .{ "KANA", "F19" } },
        .{ 121, .{"CONVERT"} },
        .{ 123, .{"NOCONVERT"} },
        .{ 125, .{"YEN"} },
        .{ 141, .{"NUMPADEQUALS"} },
        .{ 144, .{ "CIRCUMFLEX", "AT", "COLON", "UNDERLINE", "KANJI", "STOP", "AX", "UNLABELED" } },
        .{ 156, .{ "NUMPADENTER", "RCONTROL" } },
        .{ 167, .{"SECTION"} },
        .{ 179, .{"NUMPADCOMMA"} },
        .{ 181, .{"DIVIDE"} },
        .{ 183, .{ "SYSRQ", "RMENU" } },
        .{ 196, .{ "FUNCTION", "PAUSE" } },
        .{ 199, .{ "HOME", "UP", "PRIOR" } },
        .{ 203, .{"LEFT"} },
        .{ 205, .{"RIGHT"} },
        .{ 207, .{ "END", "DOWN", "NEXT", "INSERT", "DELETE" } },
        .{ 218, .{ "CLEAR", "LMETA", "RMETA", "APPS", "POWER", "SLEEP" } },
    };
    for (runs) |run| {
        for (run[1], 0..) |name, i| names[run[0] + i] = name;
    }
    break :blk names;
};
