const std = @import("std");

/// java: EnumStatus.<clinit>()V (the tags, in ordinal order)
/// java: EnumStatus.<init>(Ljava/lang/String;I)V (a tag's name and ordinal)
pub const EnumStatus = enum {
    ok,
    not_possible_here,
    not_possible_now,
    too_far_away,
    other_problem,

    /// java: EnumStatus.values()[LEnumStatus;
    pub fn values() []const EnumStatus {
        return std.enums.values(EnumStatus);
    }
};
