const std = @import("std");

/// java: EnumMovingObjectType.<clinit>()V (the tags, in ordinal order)
/// java: EnumMovingObjectType.<init>(Ljava/lang/String;I)V (a tag's name and ordinal)
pub const EnumMovingObjectType = enum {
    tile,
    entity,

    /// java: EnumMovingObjectType.values()[LEnumMovingObjectType;
    pub fn values() []const EnumMovingObjectType {
        return std.enums.values(EnumMovingObjectType);
    }
};
