const java = @import("java");

const MathHelper = @import("../util/MathHelper.zig");
const ClippingHelper = @import("ClippingHelper.zig");

const nio = java.nio;
const ClippingHelperImpl = @This();

pub const Base = ClippingHelper;

const gl11 = @import("GL11.zig");

pub const GL11 = struct {
    pub const GL_MODELVIEW_MATRIX: i32 = 2982;
    pub const GL_PROJECTION_MATRIX: i32 = 2983;

    // Answers the queries in place of the GL context.
    pub var sink: ?*const fn (i32, *nio.FloatBuffer) void = null;

    fn glGetFloat(name: i32, buffer: *nio.FloatBuffer) void {
        const f = sink orelse return gl11.glGetFloat(name, buffer);
        f(name, buffer);
    }
};

base: ClippingHelper,
// The direct float buffers live inside the object; the third one is never read.
buffers: [3][16]f32 = @splat(@splat(0)),

var instance: ClippingHelperImpl = .{ .base = .{ .kind = .clipping_helper_impl } };

/// java: ClippingHelperImpl.<clinit>()V
pub fn clinit() void {}

/// java: ClippingHelperImpl.<init>()V
pub fn init() ClippingHelperImpl {
    var self: ClippingHelperImpl = .{ .base = .init() };
    self.base.kind = .clipping_helper_impl;
    return self;
}

/// java: ClippingHelperImpl.getInstance()LClippingHelper;
pub fn getInstance() *ClippingHelper {
    instance.initMatrices();
    return &instance.base;
}

/// java: ClippingHelperImpl.normalize([[FI)V
pub fn normalize(planes: *[16][16]f32, i: usize) void {
    const length = MathHelper.sqrtFloat(planes[i][0] * planes[i][0] + planes[i][1] * planes[i][1] + planes[i][2] * planes[i][2]);
    planes[i][0] /= length;
    planes[i][1] /= length;
    planes[i][2] /= length;
    planes[i][3] /= length;
}

/// java: ClippingHelperImpl.init()V
fn initMatrices(self: *ClippingHelperImpl) void {
    var projection_buffer: nio.FloatBuffer = .wrap(&self.buffers[0]);
    var modelview_buffer: nio.FloatBuffer = .wrap(&self.buffers[1]);
    GL11.glGetFloat(GL11.GL_PROJECTION_MATRIX, &projection_buffer);
    GL11.glGetFloat(GL11.GL_MODELVIEW_MATRIX, &modelview_buffer);
    projection_buffer.flip();
    projection_buffer.setLimit(16);
    projection_buffer.getArray(&self.base.projection_matrix);
    modelview_buffer.flip();
    modelview_buffer.setLimit(16);
    modelview_buffer.getArray(&self.base.modelview_matrix);
    const m = &self.base.modelview_matrix;
    const p = &self.base.projection_matrix;
    const c = &self.base.clipping_matrix;
    c[0] = m[0] * p[0] + m[1] * p[4] + m[2] * p[8] + m[3] * p[12];
    c[1] = m[0] * p[1] + m[1] * p[5] + m[2] * p[9] + m[3] * p[13];
    c[2] = m[0] * p[2] + m[1] * p[6] + m[2] * p[10] + m[3] * p[14];
    c[3] = m[0] * p[3] + m[1] * p[7] + m[2] * p[11] + m[3] * p[15];
    c[4] = m[4] * p[0] + m[5] * p[4] + m[6] * p[8] + m[7] * p[12];
    c[5] = m[4] * p[1] + m[5] * p[5] + m[6] * p[9] + m[7] * p[13];
    c[6] = m[4] * p[2] + m[5] * p[6] + m[6] * p[10] + m[7] * p[14];
    c[7] = m[4] * p[3] + m[5] * p[7] + m[6] * p[11] + m[7] * p[15];
    c[8] = m[8] * p[0] + m[9] * p[4] + m[10] * p[8] + m[11] * p[12];
    c[9] = m[8] * p[1] + m[9] * p[5] + m[10] * p[9] + m[11] * p[13];
    c[10] = m[8] * p[2] + m[9] * p[6] + m[10] * p[10] + m[11] * p[14];
    c[11] = m[8] * p[3] + m[9] * p[7] + m[10] * p[11] + m[11] * p[15];
    c[12] = m[12] * p[0] + m[13] * p[4] + m[14] * p[8] + m[15] * p[12];
    c[13] = m[12] * p[1] + m[13] * p[5] + m[14] * p[9] + m[15] * p[13];
    c[14] = m[12] * p[2] + m[13] * p[6] + m[14] * p[10] + m[15] * p[14];
    c[15] = m[12] * p[3] + m[13] * p[7] + m[14] * p[11] + m[15] * p[15];
    const f = &self.base.frustum;
    f[0][0] = c[3] - c[0];
    f[0][1] = c[7] - c[4];
    f[0][2] = c[11] - c[8];
    f[0][3] = c[15] - c[12];
    normalize(f, 0);
    f[1][0] = c[3] + c[0];
    f[1][1] = c[7] + c[4];
    f[1][2] = c[11] + c[8];
    f[1][3] = c[15] + c[12];
    normalize(f, 1);
    f[2][0] = c[3] + c[1];
    f[2][1] = c[7] + c[5];
    f[2][2] = c[11] + c[9];
    f[2][3] = c[15] + c[13];
    normalize(f, 2);
    f[3][0] = c[3] - c[1];
    f[3][1] = c[7] - c[5];
    f[3][2] = c[11] - c[9];
    f[3][3] = c[15] - c[13];
    normalize(f, 3);
    f[4][0] = c[3] - c[2];
    f[4][1] = c[7] - c[6];
    f[4][2] = c[11] - c[10];
    f[4][3] = c[15] - c[14];
    normalize(f, 4);
    f[5][0] = c[3] + c[2];
    f[5][1] = c[7] + c[6];
    f[5][2] = c[11] + c[10];
    f[5][3] = c[15] + c[14];
    normalize(f, 5);
}
