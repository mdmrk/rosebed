const std = @import("std");

const gl = @import("gl");

const nio = @import("java").nio;

/// The fixed-function OpenGL calls of the game, sent to the current context (a 2.1 or
/// compatibility one). Without a context, as in tests, the calls do nothing.
pub var active: bool = false;

fn e(value: i32) gl.@"enum" {
    return @bitCast(value);
}

pub fn glGetError() i32 {
    return if (active) @bitCast(gl.GetError()) else 0;
}
pub fn glEnable(cap: i32) void {
    if (active) gl.Enable(e(cap));
}
pub fn glDisable(cap: i32) void {
    if (active) gl.Disable(e(cap));
}
pub fn glShadeModel(mode: i32) void {
    if (active) gl.ShadeModel(e(mode));
}
pub fn glClearDepth(depth: f64) void {
    if (active) gl.ClearDepth(depth);
}
pub fn glClearColor(r: f32, g: f32, b: f32, a: f32) void {
    if (active) gl.ClearColor(r, g, b, a);
}
pub fn glClear(mask: i32) void {
    if (active) gl.Clear(@bitCast(mask));
}
pub fn glDepthFunc(func: i32) void {
    if (active) gl.DepthFunc(e(func));
}
pub fn glAlphaFunc(func: i32, ref: f32) void {
    if (active) gl.AlphaFunc(e(func), ref);
}
pub fn glCullFace(mode: i32) void {
    if (active) gl.CullFace(e(mode));
}
pub fn glMatrixMode(mode: i32) void {
    if (active) gl.MatrixMode(e(mode));
}
pub fn glLoadIdentity() void {
    if (active) gl.LoadIdentity();
}
pub fn glPushMatrix() void {
    if (active) gl.PushMatrix();
}
pub fn glPopMatrix() void {
    if (active) gl.PopMatrix();
}
pub fn glOrtho(l: f64, r: f64, b: f64, t: f64, n: f64, f: f64) void {
    if (active) gl.Ortho(l, r, b, t, n, f);
}
pub fn glTranslatef(x: f32, y: f32, z: f32) void {
    if (active) gl.Translatef(x, y, z);
}
pub fn glRotatef(angle: f32, x: f32, y: f32, z: f32) void {
    if (active) gl.Rotatef(angle, x, y, z);
}
pub fn glScalef(x: f32, y: f32, z: f32) void {
    if (active) gl.Scalef(x, y, z);
}
pub fn glScaled(x: f64, y: f64, z: f64) void {
    if (active) gl.Scaled(x, y, z);
}
pub fn glViewport(x: i32, y: i32, w: i32, h: i32) void {
    if (active) gl.Viewport(x, y, w, h);
}
pub fn glBindTexture(target: i32, texture: i32) void {
    if (active) gl.BindTexture(e(target), @bitCast(texture));
}
pub fn glBlendFunc(src: i32, dst: i32) void {
    if (active) gl.BlendFunc(e(src), e(dst));
}
pub fn glDepthMask(flag: bool) void {
    if (active) gl.DepthMask(@intFromBool(flag));
}
pub fn glColorMask(r: bool, g: bool, b: bool, a: bool) void {
    if (active) gl.ColorMask(@intFromBool(r), @intFromBool(g), @intFromBool(b), @intFromBool(a));
}
pub fn glColor3f(r: f32, g: f32, b: f32) void {
    if (active) gl.Color3f(r, g, b);
}
pub fn glColor4f(r: f32, g: f32, b: f32, a: f32) void {
    if (active) gl.Color4f(r, g, b, a);
}
pub fn glNormal3f(x: f32, y: f32, z: f32) void {
    if (active) gl.Normal3f(x, y, z);
}
pub fn glLineWidth(width: f32) void {
    if (active) gl.LineWidth(width);
}
pub fn glPolygonOffset(factor: f32, units: f32) void {
    if (active) gl.PolygonOffset(factor, units);
}
pub fn glColorMaterial(face: i32, mode: i32) void {
    if (active) gl.ColorMaterial(e(face), e(mode));
}
pub fn glLight(light: i32, pname: i32, params: *const nio.FloatBuffer) void {
    if (active) gl.Lightfv(e(light), e(pname), params.data[@intCast(params.position)..].ptr);
}
pub fn glLightModel(pname: i32, params: *const nio.FloatBuffer) void {
    if (active) gl.LightModelfv(e(pname), params.data[@intCast(params.position)..].ptr);
}
pub fn glFog(pname: i32, values: []const f32) void {
    if (active) gl.Fogfv(e(pname), values.ptr);
}
pub fn glFogi(pname: i32, value: i32) void {
    if (active) gl.Fogi(e(pname), value);
}
pub fn glFogf(pname: i32, value: f32) void {
    if (active) gl.Fogf(e(pname), value);
}
pub fn glTexParameteri(target: i32, pname: i32, param: i32) void {
    if (active) gl.TexParameteri(e(target), e(pname), param);
}
pub fn glTexImage2D(target: i32, level: i32, internal_format: i32, width: i32, height: i32, border: i32, format: i32, kind: i32, data: []const u8) void {
    if (active) gl.TexImage2D(e(target), level, internal_format, width, height, border, e(format), e(kind), data.ptr);
}
pub fn glTexSubImage2D(target: i32, level: i32, x: i32, y: i32, width: i32, height: i32, format: i32, kind: i32, data: []const u8) void {
    if (active) gl.TexSubImage2D(e(target), level, x, y, width, height, e(format), e(kind), data.ptr);
}
pub fn glPixelStorei(pname: i32, param: i32) void {
    if (active) gl.PixelStorei(e(pname), param);
}
pub fn glReadPixels(x: i32, y: i32, width: i32, height: i32, format: i32, kind: i32, data: []u8) void {
    if (active) gl.ReadPixels(x, y, width, height, e(format), e(kind), data.ptr);
}
pub fn glGenTextures(names: *nio.IntBuffer) void {
    if (active) gl.GenTextures(names.remaining(), @ptrCast(names.data[@intCast(names.position)..].ptr));
}
pub fn glDeleteTextures(names: []const i32) void {
    if (active) gl.DeleteTextures(@intCast(names.len), @ptrCast(names.ptr));
}
pub fn glGetFloat(pname: i32, buffer: *nio.FloatBuffer) void {
    if (active) gl.GetFloatv(e(pname), buffer.data[@intCast(buffer.position)..].ptr);
}
pub fn glGenLists(count: i32) i32 {
    return if (active) @bitCast(gl.GenLists(count)) else 0;
}
pub fn glDeleteLists(list: i32, count: i32) void {
    if (active) gl.DeleteLists(@bitCast(list), count);
}
pub fn glNewList(list: i32, mode: i32) void {
    if (active) gl.NewList(@bitCast(list), e(mode));
}
pub fn glEndList() void {
    if (active) gl.EndList();
}
pub fn glCallList(list: i32) void {
    if (active) gl.CallList(@bitCast(list));
}
pub fn glCallLists(lists: []const i32) void {
    if (active) gl.CallLists(@intCast(lists.len), gl.UNSIGNED_INT, lists.ptr);
}
pub fn glEnableClientState(array: i32) void {
    if (active) gl.EnableClientState(e(array));
}
pub fn glDisableClientState(array: i32) void {
    if (active) gl.DisableClientState(e(array));
}
pub fn glDrawArrays(mode: i32, first: i32, count: i32) void {
    if (active) gl.DrawArrays(e(mode), first, count);
}

// GLU.gluPerspective, as LWJGL computes it.
pub fn gluPerspective(fovy: f32, aspect: f32, near: f32, far: f32) void {
    if (!active) return;
    const radians: f32 = fovy / 2 * @as(f32, @floatCast(@as(f64, std.math.pi))) / 180;
    const delta_z = far - near;
    const sine: f32 = @floatCast(@sin(@as(f64, radians)));
    if (delta_z == 0 or sine == 0 or aspect == 0) return;
    const cotangent: f32 = @as(f32, @floatCast(@cos(@as(f64, radians)))) / sine;
    const matrix = [16]f32{
        cotangent / aspect, 0,         0,                         0,
        0,                  cotangent, 0,                         0,
        0,                  0,         -(far + near) / delta_z,   -1,
        0,                  0,         -2 * near * far / delta_z, 0,
    };
    gl.MultMatrixf(&matrix);
}

/// Sends one of the `Call` unions that the renderer classes emit. Its tag names the function.
pub fn dispatch(call: anytype) i32 {
    if (!active) return 0;
    switch (call) {
        inline else => |payload, tag| {
            const name = @tagName(tag);
            const eql = std.mem.eql;
            if (comptime eql(u8, name, "tex_coord_pointer")) {
                gl.TexCoordPointer(payload.size, e(payload.type), payload.stride, @intFromPtr(payload.data.ptr));
            } else if (comptime eql(u8, name, "color_pointer")) {
                gl.ColorPointer(payload.size, e(payload.type), payload.stride, @intFromPtr(payload.data.ptr));
            } else if (comptime eql(u8, name, "vertex_pointer")) {
                gl.VertexPointer(payload.size, e(payload.type), payload.stride, @intFromPtr(payload.data.ptr));
            } else if (comptime eql(u8, name, "normal_pointer")) {
                gl.NormalPointer(e(payload.type), payload.stride, @intFromPtr(payload.data.ptr));
            } else if (comptime eql(u8, name, "call_lists")) {
                if (@TypeOf(payload) == []const i32) {
                    glCallLists(payload);
                } else glCallLists(payload.data[@intCast(payload.position)..@intCast(payload.limit)]);
            } else if (comptime eql(u8, name, "gen_queries")) {
                gl.GenQueries(payload.remaining(), @ptrCast(payload.data[@intCast(payload.position)..].ptr));
            } else if (comptime eql(u8, name, "get_query_object")) {
                var result: gl.uint = 0;
                gl.GetQueryObjectuiv(@bitCast(payload[0]), e(payload[1]), @ptrCast(&result));
                return @bitCast(result);
            } else if (comptime eql(u8, name, "begin_query")) {
                gl.BeginQuery(e(payload[0]), @bitCast(payload[1]));
            } else if (comptime eql(u8, name, "end_query")) {
                gl.EndQuery(e(payload));
            } else {
                const f = @field(@This(), functionName(name));
                const P = @TypeOf(payload);
                if (P == void) {
                    f();
                } else switch (@typeInfo(P)) {
                    .array => |a| {
                        var args: std.meta.ArgsTuple(@TypeOf(f)) = undefined;
                        comptime std.debug.assert(args.len == a.len);
                        inline for (0..a.len) |i| args[i] = payload[i];
                        @call(.auto, f, args);
                    },
                    .@"struct" => {
                        var args: std.meta.ArgsTuple(@TypeOf(f)) = undefined;
                        inline for (comptime std.meta.fieldNames(P), 0..) |field, i| args[i] = @field(payload, field);
                        @call(.auto, f, args);
                    },
                    else => f(payload),
                }
            }
        },
    }
    return 0;
}

/// `push_matrix` is glPushMatrix, `perspective` is gluPerspective.
fn functionName(comptime tag: []const u8) []const u8 {
    if (std.mem.eql(u8, tag, "perspective")) return "gluPerspective";
    var out: []const u8 = "gl";
    var upper = true;
    var it: usize = 0;
    while (it < tag.len) : (it += 1) {
        if (tag[it] == '_') {
            upper = true;
            continue;
        }
        const after_digit = it > 0 and std.ascii.isDigit(tag[it - 1]);
        out = out ++ [1]u8{if (upper or (after_digit and std.mem.endsWith(u8, tag, "2d"))) std.ascii.toUpper(tag[it]) else tag[it]};
        upper = false;
    }
    return out;
}
