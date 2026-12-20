const std = @import("std");

const java = @import("java");

const StringTranslate = @import("StringTranslate.zig");

const StatCollector = @This();

/// java: StatCollector.<clinit>()V
const localizedName = StringTranslate.getInstance();

/// java: StatCollector.translateToLocal(Ljava/lang/String;)Ljava/lang/String;
pub fn translateToLocal(key: []const u8) []const u8 {
    return localizedName.translateKey(key);
}

/// java: StatCollector.translateToLocalFormatted(Ljava/lang/String;[Ljava/lang/Object;)Ljava/lang/String;
pub fn translateToLocalFormatted(gpa: std.mem.Allocator, key: []const u8, args: []const java.Format.Arg) java.Format.Error![]u8 {
    return localizedName.translateKeyFormat(gpa, key, args);
}
