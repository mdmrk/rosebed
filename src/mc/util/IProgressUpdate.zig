const IProgressUpdate = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    resetProgressAndMessage: *const fn (*anyopaque, []const u8) void,
    displayLoadingString: *const fn (*anyopaque, []const u8) void,
    setLoadingProgress: *const fn (*anyopaque, i32) void,
};

pub fn from(comptime T: type, impl: *T) IProgressUpdate {
    const gen = struct {
        fn reset(p: *anyopaque, message: []const u8) void {
            T.resetProgressAndMessage(@ptrCast(@alignCast(p)), message);
        }
        fn display(p: *anyopaque, message: []const u8) void {
            T.displayLoadingString(@ptrCast(@alignCast(p)), message);
        }
        fn progress(p: *anyopaque, percent: i32) void {
            T.setLoadingProgress(@ptrCast(@alignCast(p)), percent);
        }
        const vtable: VTable = .{ .resetProgressAndMessage = reset, .displayLoadingString = display, .setLoadingProgress = progress };
    };
    return .{ .ptr = impl, .vtable = &gen.vtable };
}

/// java: IProgressUpdate.func_594_b(Ljava/lang/String;)V
pub fn resetProgressAndMessage(self: IProgressUpdate, message: []const u8) void {
    self.vtable.resetProgressAndMessage(self.ptr, message);
}

/// java: IProgressUpdate.displayLoadingString(Ljava/lang/String;)V
pub fn displayLoadingString(self: IProgressUpdate, message: []const u8) void {
    self.vtable.displayLoadingString(self.ptr, message);
}

/// java: IProgressUpdate.setLoadingProgress(I)V
pub fn setLoadingProgress(self: IProgressUpdate, percent: i32) void {
    self.vtable.setLoadingProgress(self.ptr, percent);
}
