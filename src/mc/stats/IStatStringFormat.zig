const std = @import("std");

const java = @import("java");

const IStatStringFormat = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    formatString: *const fn (*anyopaque, std.mem.Allocator, []const u8) java.Format.Error![]u8,
};

/// java: IStatStringFormat.formatString(Ljava/lang/String;)Ljava/lang/String;
pub fn formatString(self: IStatStringFormat, gpa: std.mem.Allocator, text: []const u8) java.Format.Error![]u8 {
    return self.vtable.formatString(self.ptr, gpa, text);
}
