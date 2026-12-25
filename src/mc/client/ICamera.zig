const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");

const ICamera = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    isBoundingBoxInFrustum: *const fn (*anyopaque, *const AxisAlignedBB) bool,
    setPosition: *const fn (*anyopaque, f64, f64, f64) void,
};

pub fn from(comptime T: type, impl: *T) ICamera {
    const gen = struct {
        fn visible(p: *anyopaque, box: *const AxisAlignedBB) bool {
            return T.isBoundingBoxInFrustum(@ptrCast(@alignCast(p)), box);
        }
        fn position(p: *anyopaque, x: f64, y: f64, z: f64) void {
            T.setPosition(@ptrCast(@alignCast(p)), x, y, z);
        }
        const vtable: VTable = .{ .isBoundingBoxInFrustum = visible, .setPosition = position };
    };
    return .{ .ptr = impl, .vtable = &gen.vtable };
}

/// java: ICamera.isBoundingBoxInFrustum(LAxisAlignedBB;)Z
pub fn isBoundingBoxInFrustum(self: ICamera, box: *const AxisAlignedBB) bool {
    return self.vtable.isBoundingBoxInFrustum(self.ptr, box);
}

/// java: ICamera.setPosition(DDD)V
pub fn setPosition(self: ICamera, x: f64, y: f64, z: f64) void {
    self.vtable.setPosition(self.ptr, x, y, z);
}
