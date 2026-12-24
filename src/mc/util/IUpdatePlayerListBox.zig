const IUpdatePlayerListBox = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    update: *const fn (*anyopaque) void,
};

pub fn from(comptime T: type, impl: *T) IUpdatePlayerListBox {
    const gen = struct {
        fn run(p: *anyopaque) void {
            T.update(@ptrCast(@alignCast(p)));
        }
        const vtable: VTable = .{ .update = run };
    };
    return .{ .ptr = impl, .vtable = &gen.vtable };
}

/// java: IUpdatePlayerListBox.update()V
pub fn update(self: IUpdatePlayerListBox) void {
    self.vtable.update(self.ptr);
}
