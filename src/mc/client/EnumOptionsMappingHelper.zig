const std = @import("std");

const EnumOptions = @import("EnumOptions.zig").EnumOptions;

/// java: EnumOptionsMappingHelper.<clinit>()V
pub const enumOptionsMappingHelperArray: [std.enums.values(EnumOptions).len]i32 = blk: {
    var array: [std.enums.values(EnumOptions).len]i32 = @splat(0);
    array[@backingInt(EnumOptions.INVERT_MOUSE)] = 1;
    array[@backingInt(EnumOptions.VIEW_BOBBING)] = 2;
    array[@backingInt(EnumOptions.ANAGLYPH)] = 3;
    array[@backingInt(EnumOptions.ADVANCED_OPENGL)] = 4;
    array[@backingInt(EnumOptions.AMBIENT_OCCLUSION)] = 5;
    break :blk array;
};
