const InventoryBasic = @import("InventoryBasic.zig");

const IInvBasic = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    func_20134_a: *const fn (*anyopaque, *InventoryBasic) void,
};

pub fn from(comptime T: type, impl: *T) IInvBasic {
    const gen = struct {
        fn changed(p: *anyopaque, inventory: *InventoryBasic) void {
            T.func_20134_a(@ptrCast(@alignCast(p)), inventory);
        }
        const vtable: VTable = .{ .func_20134_a = changed };
    };
    return .{ .ptr = impl, .vtable = &gen.vtable };
}

/// java: IInvBasic.func_20134_a(LInventoryBasic;)V
pub fn func_20134_a(self: IInvBasic, inventory: *InventoryBasic) void {
    self.vtable.func_20134_a(self.ptr, inventory);
}
