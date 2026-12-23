const std = @import("std");

const IUpdatePlayerListBox = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    update: *const fn (box: *anyopaque) void,
};

/// java: IUpdatePlayerListBox.update()V
pub fn update(self: IUpdatePlayerListBox) void {
    self.vtable.update(self.ptr);
}
