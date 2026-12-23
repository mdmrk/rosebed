const std = @import("std");

const IStatType = @This();

ptr: *const anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    func_27192_a: *const fn (*const anyopaque, std.mem.Allocator, i32) std.mem.Allocator.Error![]u8,
};

/// java: IStatType.func_27192_a(I)Ljava/lang/String;
pub fn func_27192_a(self: IStatType, gpa: std.mem.Allocator, value: i32) std.mem.Allocator.Error![]u8 {
    return self.vtable.func_27192_a(self.ptr, gpa, value);
}
