const std = @import("std");

/// java: EnumMobType.<clinit>()V (the tags, in ordinal order)
/// java: EnumMobType.<init>(Ljava/lang/String;I)V (a tag's name and ordinal)
pub const EnumMobType = enum {
    everything,
    mobs,
    players,

    /// java: EnumMobType.values()[LEnumMobType;
    pub fn values() []const EnumMobType {
        return std.enums.values(EnumMobType);
    }
};
