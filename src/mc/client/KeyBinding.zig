const KeyBinding = @This();

key_description: []const u8 = "",
key_code: i32 = 0,

/// java: KeyBinding.<init>(Ljava/lang/String;I)V
pub fn init(key_description: []const u8, key_code: i32) KeyBinding {
    return .{ .key_description = key_description, .key_code = key_code };
}
