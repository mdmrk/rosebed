const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const ClippingHelper = @import("ClippingHelper.zig");
const ClippingHelperImpl = @import("ClippingHelperImpl.zig");
const ICamera = @import("ICamera.zig");

const Frustrum = @This();

clipping_helper: *ClippingHelper,
x_position: f64 = 0,
y_position: f64 = 0,
z_position: f64 = 0,

/// java: Frustrum.<init>()V
pub fn init() Frustrum {
    return .{ .clipping_helper = ClippingHelperImpl.getInstance() };
}

pub fn interface(self: *Frustrum) ICamera {
    return .from(Frustrum, self);
}

/// java: Frustrum.setPosition(DDD)V
pub fn setPosition(self: *Frustrum, x: f64, y: f64, z: f64) void {
    self.x_position = x;
    self.y_position = y;
    self.z_position = z;
}

/// java: Frustrum.isBoxInFrustum(DDDDDD)Z
pub fn isBoxInFrustum(self: *const Frustrum, x0: f64, y0: f64, z0: f64, x1: f64, y1: f64, z1: f64) bool {
    return self.clipping_helper.isBoxInFrustum(x0 - self.x_position, y0 - self.y_position, z0 - self.z_position, x1 - self.x_position, y1 - self.y_position, z1 - self.z_position);
}

/// java: Frustrum.isBoundingBoxInFrustum(LAxisAlignedBB;)Z
pub fn isBoundingBoxInFrustum(self: *const Frustrum, box: *const AxisAlignedBB) bool {
    return self.isBoxInFrustum(box.min_x, box.min_y, box.min_z, box.max_x, box.max_y, box.max_z);
}
