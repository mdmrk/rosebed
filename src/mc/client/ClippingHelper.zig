const ClippingHelper = @This();

pub const Kind = enum {
    plain,
    clipping_helper_impl,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => ClippingHelper,
            .clipping_helper_impl => @import("ClippingHelperImpl.zig"),
        };
    }
};

kind: Kind = .plain,
frustum: [16][16]f32 = @splat(@splat(0)),
projection_matrix: [16]f32 = @splat(0),
modelview_matrix: [16]f32 = @splat(0),
clipping_matrix: [16]f32 = @splat(0),

/// java: ClippingHelper.<init>()V
pub fn init() ClippingHelper {
    return .{};
}

/// java: ClippingHelper.isBoxInFrustum(DDDDDD)Z
pub fn isBoxInFrustum(self: *const ClippingHelper, x0: f64, y0: f64, z0: f64, x1: f64, y1: f64, z1: f64) bool {
    for (self.frustum[0..6]) |plane| {
        const a: f64 = plane[0];
        const b: f64 = plane[1];
        const c: f64 = plane[2];
        const d: f64 = plane[3];
        if (!(a * x0 + b * y0 + c * z0 + d > 0.0) and
            !(a * x1 + b * y0 + c * z0 + d > 0.0) and
            !(a * x0 + b * y1 + c * z0 + d > 0.0) and
            !(a * x1 + b * y1 + c * z0 + d > 0.0) and
            !(a * x0 + b * y0 + c * z1 + d > 0.0) and
            !(a * x1 + b * y0 + c * z1 + d > 0.0) and
            !(a * x0 + b * y1 + c * z1 + d > 0.0) and
            !(a * x1 + b * y1 + c * z1 + d > 0.0))
        {
            return false;
        }
    }

    return true;
}
