// TODO(port: packet-base): only what NetworkManager calls.

const NetHandler = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    isServerHandler: *const fn (ptr: *anyopaque) bool,
    handleErrorMessage: *const fn (ptr: *anyopaque, reason: []const u8, args: []const []const u8) void,
};

pub fn isServerHandler(self: NetHandler) bool {
    return self.vtable.isServerHandler(self.ptr);
}

pub fn handleErrorMessage(self: NetHandler, reason: []const u8, args: []const []const u8) void {
    self.vtable.handleErrorMessage(self.ptr, reason, args);
}
