const java = @import("java");

const Vec3D = @import("../util/Vec3D.zig");

const nio = java.nio;
const RenderHelper = @This();

// TODO(port: GL11)
const GL11 = struct {
    const GL_FRONT_AND_BACK: i32 = 1032;
    const GL_LIGHTING: i32 = 2896;
    const GL_LIGHT_MODEL_AMBIENT: i32 = 2899;
    const GL_COLOR_MATERIAL: i32 = 2903;
    const GL_AMBIENT: i32 = 4608;
    const GL_DIFFUSE: i32 = 4609;
    const GL_SPECULAR: i32 = 4610;
    const GL_POSITION: i32 = 4611;
    const GL_AMBIENT_AND_DIFFUSE: i32 = 5634;
    const GL_FLAT: i32 = 7424;
    const GL_LIGHT0: i32 = 16384;
    const GL_LIGHT1: i32 = 16385;

    fn glEnable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glDisable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glColorMaterial(_: i32, _: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glLight(_: i32, _: i32, _: *const nio.FloatBuffer) void {
        @panic("TODO(port: GL11)");
    }
    fn glShadeModel(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glLightModel(_: i32, _: *const nio.FloatBuffer) void {
        @panic("TODO(port: GL11)");
    }
};

// Stands in for both lighting calls until there is a GL context; the argument is "enable".
pub var hook: ?*const fn (bool) void = null;

var field_1695_a_storage: [16]f32 = @splat(0);
var field_1695_a: nio.FloatBuffer = .{ .data = &field_1695_a_storage, .limit = 16 };

/// java: RenderHelper.<clinit>()V
pub fn clinit() void {}

/// java: RenderHelper.<init>()V
pub fn init() RenderHelper {
    return .{};
}

/// java: RenderHelper.disableStandardItemLighting()V
pub fn disableStandardItemLighting() void {
    if (hook) |f| return f(false);
    GL11.glDisable(GL11.GL_LIGHTING);
    GL11.glDisable(GL11.GL_LIGHT0);
    GL11.glDisable(GL11.GL_LIGHT1);
    GL11.glDisable(GL11.GL_COLOR_MATERIAL);
}

/// java: RenderHelper.enableStandardItemLighting()V
pub fn enableStandardItemLighting() void {
    if (hook) |f| return f(true);
    GL11.glEnable(GL11.GL_LIGHTING);
    GL11.glEnable(GL11.GL_LIGHT0);
    GL11.glEnable(GL11.GL_LIGHT1);
    GL11.glEnable(GL11.GL_COLOR_MATERIAL);
    GL11.glColorMaterial(GL11.GL_FRONT_AND_BACK, GL11.GL_AMBIENT_AND_DIFFUSE);
    const ambient: f32 = 0.4;
    const diffuse: f32 = 0.6;
    const specular: f32 = 0.0;
    var direction = Vec3D.createVector(@as(f32, 0.2), 1.0, @as(f32, -0.7)).normalize();
    GL11.glLight(GL11.GL_LIGHT0, GL11.GL_POSITION, func_1157_a(direction.x_coord, direction.y_coord, direction.z_coord, 0.0));
    GL11.glLight(GL11.GL_LIGHT0, GL11.GL_DIFFUSE, func_1156_a(diffuse, diffuse, diffuse, 1.0));
    GL11.glLight(GL11.GL_LIGHT0, GL11.GL_AMBIENT, func_1156_a(0.0, 0.0, 0.0, 1.0));
    GL11.glLight(GL11.GL_LIGHT0, GL11.GL_SPECULAR, func_1156_a(specular, specular, specular, 1.0));
    direction = Vec3D.createVector(@as(f32, -0.2), 1.0, @as(f32, 0.7)).normalize();
    GL11.glLight(GL11.GL_LIGHT1, GL11.GL_POSITION, func_1157_a(direction.x_coord, direction.y_coord, direction.z_coord, 0.0));
    GL11.glLight(GL11.GL_LIGHT1, GL11.GL_DIFFUSE, func_1156_a(diffuse, diffuse, diffuse, 1.0));
    GL11.glLight(GL11.GL_LIGHT1, GL11.GL_AMBIENT, func_1156_a(0.0, 0.0, 0.0, 1.0));
    GL11.glLight(GL11.GL_LIGHT1, GL11.GL_SPECULAR, func_1156_a(specular, specular, specular, 1.0));
    GL11.glShadeModel(GL11.GL_FLAT);
    GL11.glLightModel(GL11.GL_LIGHT_MODEL_AMBIENT, func_1156_a(ambient, ambient, ambient, 1.0));
}

/// java: RenderHelper.func_1157_a(DDDD)Ljava/nio/FloatBuffer;
pub fn func_1157_a(x: f64, y: f64, z: f64, w: f64) *nio.FloatBuffer {
    return func_1156_a(@floatCast(x), @floatCast(y), @floatCast(z), @floatCast(w));
}

/// java: RenderHelper.func_1156_a(FFFF)Ljava/nio/FloatBuffer;
pub fn func_1156_a(x: f32, y: f32, z: f32, w: f32) *nio.FloatBuffer {
    field_1695_a.clear();
    for ([_]f32{ x, y, z, w }) |v| field_1695_a.put(v) catch unreachable;
    field_1695_a.flip();
    return &field_1695_a;
}
