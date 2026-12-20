const std = @import("std");

/// java: EnumSkyBlock.<clinit>()V (the tags in ordinal order, and their rows in `table`)
pub const EnumSkyBlock = enum {
    sky,
    block,

    pub const Fields = struct {
        default_light_value: i32, // java: field_1722_c
    };

    const table: std.EnumArray(EnumSkyBlock, Fields) = .init(.{
        .sky = init(15),
        .block = init(0),
    });

    /// java: EnumSkyBlock.<init>(Ljava/lang/String;II)V (name and ordinal are the tag's)
    fn init(default_light_value: i32) Fields {
        return .{ .default_light_value = default_light_value };
    }

    pub fn fields(self: EnumSkyBlock) Fields {
        return table.get(self);
    }

    /// java: EnumSkyBlock.values()[LEnumSkyBlock;
    pub fn values() []const EnumSkyBlock {
        return std.enums.values(EnumSkyBlock);
    }
};
