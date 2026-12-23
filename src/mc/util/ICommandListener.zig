const std = @import("std");

const ICommandListener = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    log: *const fn (listener: *anyopaque, message: []const u8) void,
    getUsername: *const fn (listener: *anyopaque) []const u8,
};

/// java: ICommandListener.log(Ljava/lang/String;)V
pub fn log(self: ICommandListener, message: []const u8) void {
    self.vtable.log(self.ptr, message);
}

/// java: ICommandListener.getUsername()Ljava/lang/String;
pub fn getUsername(self: ICommandListener) []const u8 {
    return self.vtable.getUsername(self.ptr);
}
