const ICommandListener = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    log: *const fn (*anyopaque, []const u8) void,
    getUsername: *const fn (*anyopaque) []const u8,
};

pub fn from(comptime T: type, impl: *T) ICommandListener {
    const gen = struct {
        fn logMessage(p: *anyopaque, message: []const u8) void {
            T.log(@ptrCast(@alignCast(p)), message);
        }
        fn name(p: *anyopaque) []const u8 {
            return T.getUsername(@ptrCast(@alignCast(p)));
        }
        const vtable: VTable = .{ .log = logMessage, .getUsername = name };
    };
    return .{ .ptr = impl, .vtable = &gen.vtable };
}

/// java: ICommandListener.log(Ljava/lang/String;)V
pub fn log(self: ICommandListener, message: []const u8) void {
    self.vtable.log(self.ptr, message);
}

/// java: ICommandListener.getUsername()Ljava/lang/String;
pub fn getUsername(self: ICommandListener) []const u8 {
    return self.vtable.getUsername(self.ptr);
}
