const std = @import("std");

/// java: EnumOptions.<clinit>()V
pub const EnumOptions = enum(i32) {
    MUSIC,
    SOUND,
    INVERT_MOUSE,
    SENSITIVITY,
    RENDER_DISTANCE,
    VIEW_BOBBING,
    ANAGLYPH,
    ADVANCED_OPENGL,
    FRAMERATE_LIMIT,
    DIFFICULTY,
    GRAPHICS,
    AMBIENT_OCCLUSION,
    GUI_SCALE,

    const Data = struct { enum_string: []const u8, enum_float: bool, enum_boolean: bool };

    /// java: EnumOptions.<init>(Ljava/lang/String;ILjava/lang/String;ZZ)V
    fn init(string: []const u8, is_float: bool, is_boolean: bool) Data {
        return .{ .enum_string = string, .enum_float = is_float, .enum_boolean = is_boolean };
    }

    const table = std.enums.EnumArray(EnumOptions, Data).init(.{
        .MUSIC = init("options.music", true, false),
        .SOUND = init("options.sound", true, false),
        .INVERT_MOUSE = init("options.invertMouse", false, true),
        .SENSITIVITY = init("options.sensitivity", true, false),
        .RENDER_DISTANCE = init("options.renderDistance", false, false),
        .VIEW_BOBBING = init("options.viewBobbing", false, true),
        .ANAGLYPH = init("options.anaglyph", false, true),
        .ADVANCED_OPENGL = init("options.advancedOpengl", false, true),
        .FRAMERATE_LIMIT = init("options.framerateLimit", false, false),
        .DIFFICULTY = init("options.difficulty", false, false),
        .GRAPHICS = init("options.graphics", false, false),
        .AMBIENT_OCCLUSION = init("options.ao", false, true),
        .GUI_SCALE = init("options.guiScale", false, false),
    });

    /// java: EnumOptions.values()[LEnumOptions;
    pub fn values() []const EnumOptions {
        return std.enums.values(EnumOptions);
    }

    /// java: EnumOptions.valueOf(Ljava/lang/String;)LEnumOptions;
    pub fn valueOf(name: []const u8) ?EnumOptions {
        return std.meta.stringToEnum(EnumOptions, name);
    }

    /// java: EnumOptions.getEnumOptions(I)LEnumOptions;
    pub fn getEnumOptions(ordinal: i32) ?EnumOptions {
        for (values()) |option| {
            if (option.returnEnumOrdinal() == ordinal) return option;
        }
        return null;
    }

    /// java: EnumOptions.getEnumFloat()Z
    pub fn getEnumFloat(self: EnumOptions) bool {
        return table.get(self).enum_float;
    }

    /// java: EnumOptions.getEnumBoolean()Z
    pub fn getEnumBoolean(self: EnumOptions) bool {
        return table.get(self).enum_boolean;
    }

    /// java: EnumOptions.returnEnumOrdinal()I
    pub fn returnEnumOrdinal(self: EnumOptions) i32 {
        return @backingInt(self);
    }

    /// java: EnumOptions.getEnumString()Ljava/lang/String;
    pub fn getEnumString(self: EnumOptions) []const u8 {
        return table.get(self).enum_string;
    }
};
