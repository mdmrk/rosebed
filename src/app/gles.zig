const std = @import("std");

const es = @import("gles");

pub const info = es.info;
pub const APIENTRY = es.APIENTRY;
pub const PROC = es.PROC;
pub const ProcTable = es.ProcTable;
pub const @"enum" = es.@"enum";
pub const uint = es.uint;
pub const VERSION = es.VERSION;
pub const RENDERER = es.RENDERER;
pub const UNSIGNED_INT = es.UNSIGNED_INT;

pub const GetString = es.GetString;
pub const GetError = es.GetError;
pub const ClearColor = es.ClearColor;
pub const Clear = es.Clear;
pub const DepthFunc = es.DepthFunc;
pub const DepthMask = es.DepthMask;
pub const ColorMask = es.ColorMask;
pub const CullFace = es.CullFace;
pub const BlendFunc = es.BlendFunc;
pub const Viewport = es.Viewport;
pub const LineWidth = es.LineWidth;
pub const PolygonOffset = es.PolygonOffset;
pub const PixelStorei = es.PixelStorei;
pub const GenTextures = es.GenTextures;
pub const DeleteTextures = es.DeleteTextures;
pub const TexImage2D = es.TexImage2D;
pub const TexSubImage2D = es.TexSubImage2D;
pub const GenQueries = es.GenQueries;
pub const EndQuery = es.EndQuery;
pub const GetQueryObjectuiv = es.GetQueryObjectuiv;

const gpa = std.heap.c_allocator;

const Mat4 = [16]f32;
const identity: Mat4 = .{ 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 };

const vertex_size = 32;

const alpha_test = 0x0BC0;
const color_material = 0x0B57;
const fog = 0x0B60;
const lighting = 0x0B50;
const light0 = 0x4000;
const normalize = 0x0BA1;
const rescale_normal = 0x803A;
const modelview = 0x1700;
const projection = 0x1701;

const Stack = struct {
    items: [32]Mat4 = @splat(identity),
    top: usize = 0,

    fn current(self: *Stack) *Mat4 {
        return &self.items[self.top];
    }
};

const Light = struct {
    enabled: bool = false,
    direction: [3]f32 = .{ 0, 0, 1 },
    ambient: [3]f32 = .{ 0, 0, 0 },
    diffuse: [3]f32 = .{ 0, 0, 0 },
};

const Arrays = packed struct { texture: bool = false, color: bool = false, normal: bool = false };

const Draw = struct { mode: @"enum", first: i32, count: i32, arrays: Arrays };

const Command = union(enum) {
    draw: Draw,
    call: uint,
    matrix_mode: @"enum",
    push,
    pop,
    multiply: Mat4,
    color: [4]f32,
    normal: [3]f32,
    enable: @"enum",
    disable: @"enum",
    bind: uint,
};

const List = struct { commands: std.ArrayList(Command) = .empty, buffer: uint = 0 };

const Uniforms = struct {
    u_mvp: Mat4 = @splat(0),
    u_eye_z: [4]f32 = @splat(0),
    u_normal: [9]f32 = @splat(0),
    u_texture: Mat4 = @splat(0),
    u_textured: i32 = -1,
    u_flat: i32 = -1,
    u_lit: i32 = -1,
    u_normalize: i32 = -1,
    u_track: i32 = -1,
    u_track_diffuse: i32 = -1,
    u_ambient: [3]f32 = @splat(-1),
    u_direction0: [3]f32 = @splat(0),
    u_direction1: [3]f32 = @splat(0),
    u_diffuse0: [3]f32 = @splat(-1),
    u_diffuse1: [3]f32 = @splat(-1),
    u_material_ambient: [4]f32 = @splat(-1),
    u_material_diffuse: [4]f32 = @splat(-1),
    u_alpha: f32 = -2,
    u_fog: i32 = -1,
    u_fog_range: [3]f32 = @splat(-1),
    u_fog_color: [4]f32 = @splat(-1),
};

const State = struct {
    program: uint = 0,
    stream: uint = 0,
    locations: [std.meta.fieldNames(Uniforms).len]i32 = undefined,
    uploaded: Uniforms = .{},

    matrices: [3]Stack = @splat(.{}),
    matrix_mode: usize = 0,
    color: [4]f32 = @splat(1),
    normal: [3]f32 = .{ 0, 0, 1 },
    textured: bool = false,
    alpha_test: bool = false,
    alpha_ref: f32 = 0,
    flat: bool = false,
    lit: bool = false,
    normalize: bool = false,
    rescale: bool = false,
    lights: [2]Light = .{ .{ .diffuse = @splat(1) }, .{} },
    model_ambient: [3]f32 = @splat(0.2),
    color_material: bool = false,
    track_diffuse: bool = true,
    material_ambient: [4]f32 = .{ 0.2, 0.2, 0.2, 1 },
    material_diffuse: [4]f32 = .{ 0.8, 0.8, 0.8, 1 },
    fog: bool = false,
    fog_mode: i32 = 0x0800,
    fog_range: [3]f32 = .{ 0, 1, 1 },
    fog_color: [4]f32 = @splat(0),

    arrays: Arrays = .{},
    pointer: usize = 0,
};

var state: State = .{};
var lists: std.ArrayList(List) = .empty;
var recording: ?usize = null;
var recorded: std.ArrayList(u8) = .empty;

const vertex_shader =
    \\#version 300 es
    \\precision highp float;
    \\precision highp int;
    \\layout(location = 0) in vec3 a_position;
    \\layout(location = 1) in vec2 a_texture;
    \\layout(location = 2) in vec4 a_color;
    \\layout(location = 3) in vec3 a_normal;
    \\uniform mat4 u_mvp;
    \\uniform vec4 u_eye_z;
    \\uniform mat3 u_normal;
    \\uniform mat4 u_texture;
    \\uniform int u_lit, u_normalize, u_track, u_track_diffuse;
    \\uniform vec3 u_ambient, u_direction0, u_direction1, u_diffuse0, u_diffuse1;
    \\uniform vec4 u_material_ambient, u_material_diffuse;
    \\invariant gl_Position;
    \\out vec4 v_color;
    \\flat out vec4 v_flat;
    \\out vec2 v_texture;
    \\out float v_distance;
    \\void main() {
    \\    vec4 position = vec4(a_position, 1.0);
    \\    gl_Position = u_mvp * position;
    \\    v_distance = dot(u_eye_z, position);
    \\    v_texture = (u_texture * vec4(a_texture, 0.0, 1.0)).xy;
    \\    vec4 color = a_color;
    \\    if (u_lit != 0) {
    \\        vec4 ambient = u_track != 0 ? a_color : u_material_ambient;
    \\        vec4 diffuse = u_track != 0 && u_track_diffuse != 0 ? a_color : u_material_diffuse;
    \\        vec3 n = u_normal * a_normal;
    \\        if (u_normalize != 0) n = normalize(n);
    \\        vec3 light = max(dot(n, u_direction0), 0.0) * u_diffuse0 + max(dot(n, u_direction1), 0.0) * u_diffuse1;
    \\        color = vec4(ambient.rgb * u_ambient + diffuse.rgb * light, diffuse.a);
    \\    }
    \\    v_color = clamp(color, 0.0, 1.0);
    \\    v_flat = v_color;
    \\}
;

const fragment_shader =
    \\#version 300 es
    \\precision highp float;
    \\precision highp int;
    \\uniform sampler2D u_sampler;
    \\uniform int u_textured, u_flat, u_fog;
    \\uniform float u_alpha;
    \\uniform vec3 u_fog_range;
    \\uniform vec4 u_fog_color;
    \\in vec4 v_color;
    \\flat in vec4 v_flat;
    \\in vec2 v_texture;
    \\in float v_distance;
    \\out vec4 o_color;
    \\void main() {
    \\    vec4 color = u_flat != 0 ? v_flat : v_color;
    \\    if (u_textured != 0) color *= texture(u_sampler, v_texture);
    \\    if (color.a <= u_alpha) discard;
    \\    if (u_fog != 0) {
    \\        float d = abs(v_distance);
    \\        float f = u_fog == 1 ? (u_fog_range.y - d) / (u_fog_range.y - u_fog_range.x) : exp(-u_fog_range.z * d);
    \\        color.rgb = mix(u_fog_color.rgb, color.rgb, clamp(f, 0.0, 1.0));
    \\    }
    \\    o_color = color;
    \\}
;

fn compile(kind: @"enum", source: [:0]const u8) uint {
    const shader = es.CreateShader(kind);
    es.ShaderSource(shader, 1, &.{source.ptr}, null);
    es.CompileShader(shader);
    es.AttachShader(state.program, shader);
    return shader;
}

pub fn makeProcTableCurrent(procs: ?*const ProcTable) void {
    es.makeProcTableCurrent(procs);
    if (procs == null) return;
    state = .{ .program = es.CreateProgram() };
    for ([_]uint{ compile(es.VERTEX_SHADER, vertex_shader), compile(es.FRAGMENT_SHADER, fragment_shader) }) |shader| es.DeleteShader(shader);
    es.LinkProgram(state.program);
    var linked: i32 = 0;
    es.GetProgramiv(state.program, es.LINK_STATUS, @ptrCast(&linked));
    if (linked == 0) {
        var log: [1024]u8 = @splat(0);
        es.GetProgramInfoLog(state.program, log.len, null, &log);
        std.log.err("shader: {s}", .{std.mem.sliceTo(&log, 0)});
    }
    es.UseProgram(state.program);
    inline for (comptime std.meta.fieldNames(Uniforms), &state.locations) |name, *location| location.* = es.GetUniformLocation(state.program, name);
    es.GenBuffers(1, @ptrCast(&state.stream));
    es.EnableVertexAttribArray(0);
}

fn upload(uniforms: Uniforms) void {
    inline for (comptime std.meta.fieldNames(Uniforms), state.locations) |name, location| {
        const value = &@field(uniforms, name);
        if (!std.meta.eql(value.*, @field(state.uploaded, name))) switch (@TypeOf(value.*)) {
            i32 => es.Uniform1i(location, value.*),
            f32 => es.Uniform1f(location, value.*),
            [3]f32 => es.Uniform3f(location, value[0], value[1], value[2]),
            [4]f32 => es.Uniform4f(location, value[0], value[1], value[2], value[3]),
            [9]f32 => es.UniformMatrix3fv(location, 1, es.FALSE, @ptrCast(value)),
            Mat4 => es.UniformMatrix4fv(location, 1, es.FALSE, @ptrCast(value)),
            else => comptime unreachable,
        };
    }
    state.uploaded = uniforms;
}

fn multiply(a: *const Mat4, b: *const Mat4) Mat4 {
    var out: Mat4 = undefined;
    for (0..4) |column| for (0..4) |row| {
        var sum: f32 = 0;
        for (0..4) |i| sum += a[i * 4 + row] * b[column * 4 + i];
        out[column * 4 + row] = sum;
    };
    return out;
}

fn normalMatrix(m: *const Mat4, rescale: bool) [9]f32 {
    var out: [9]f32 = undefined;
    for (0..3) |column| for (0..3) |row| {
        const c1 = (column + 1) % 3;
        const c2 = (column + 2) % 3;
        const r1 = (row + 1) % 3;
        const r2 = (row + 2) % 3;
        out[column * 3 + row] = m[c1 * 4 + r1] * m[c2 * 4 + r2] - m[c1 * 4 + r2] * m[c2 * 4 + r1];
    };
    const determinant = m[0] * out[0] + m[1] * out[1] + m[2] * out[2];
    var scale: f32 = if (determinant != 0) 1 / determinant else 0;
    if (rescale) {
        const length = @sqrt(out[6] * out[6] + out[7] * out[7] + out[8] * out[8]) * @abs(scale);
        if (length != 0) scale /= length;
    }
    for (&out) |*value| value.* *= scale;
    return out;
}

fn draw(command: Draw, buffer: uint) void {
    const mv = state.matrices[0].current();
    var ambient = state.model_ambient;
    for (state.lights) |light| if (light.enabled) {
        for (&ambient, light.ambient) |*sum, value| sum.* += value;
    };
    const off: [3]f32 = @splat(0);
    upload(.{
        .u_mvp = multiply(state.matrices[1].current(), mv),
        .u_eye_z = .{ mv[2], mv[6], mv[10], mv[14] },
        .u_normal = if (state.lit) normalMatrix(mv, state.rescale and !state.normalize) else state.uploaded.u_normal,
        .u_texture = state.matrices[2].current().*,
        .u_textured = @intFromBool(state.textured),
        .u_flat = @intFromBool(state.flat),
        .u_lit = @intFromBool(state.lit),
        .u_normalize = @intFromBool(state.normalize),
        .u_track = @intFromBool(state.color_material),
        .u_track_diffuse = @intFromBool(state.track_diffuse),
        .u_ambient = ambient,
        .u_direction0 = state.lights[0].direction,
        .u_direction1 = state.lights[1].direction,
        .u_diffuse0 = if (state.lights[0].enabled) state.lights[0].diffuse else off,
        .u_diffuse1 = if (state.lights[1].enabled) state.lights[1].diffuse else off,
        .u_material_ambient = state.material_ambient,
        .u_material_diffuse = state.material_diffuse,
        .u_alpha = if (state.alpha_test) state.alpha_ref else -1,
        .u_fog = if (!state.fog) 0 else if (state.fog_mode == es.LINEAR) 1 else 2,
        .u_fog_range = state.fog_range,
        .u_fog_color = state.fog_color,
    });

    es.BindBuffer(es.ARRAY_BUFFER, buffer);
    es.VertexAttribPointer(0, 3, es.FLOAT, es.FALSE, vertex_size, 0);
    if (command.arrays.texture) {
        es.EnableVertexAttribArray(1);
        es.VertexAttribPointer(1, 2, es.FLOAT, es.FALSE, vertex_size, 12);
    } else {
        es.DisableVertexAttribArray(1);
        es.VertexAttrib2f(1, 0, 0);
    }
    if (command.arrays.color) {
        es.EnableVertexAttribArray(2);
        es.VertexAttribPointer(2, 4, es.UNSIGNED_BYTE, es.TRUE, vertex_size, 20);
    } else {
        es.DisableVertexAttribArray(2);
        es.VertexAttrib4f(2, state.color[0], state.color[1], state.color[2], state.color[3]);
    }
    if (command.arrays.normal) {
        es.EnableVertexAttribArray(3);
        es.VertexAttribPointer(3, 3, es.BYTE, es.TRUE, vertex_size, 24);
    } else {
        es.DisableVertexAttribArray(3);
        es.VertexAttrib3f(3, state.normal[0], state.normal[1], state.normal[2]);
    }
    es.DrawArrays(command.mode, command.first, command.count);
}

fn run(command: Command) void {
    if (recording) |list| {
        lists.items[list].commands.append(gpa, command) catch @panic("OOM");
        return;
    }
    const stack = &state.matrices[state.matrix_mode];
    switch (command) {
        .draw => unreachable,
        .call => |list| {
            const buffer = lists.items[list].buffer;
            for (lists.items[list].commands.items) |inner| switch (inner) {
                .draw => |d| draw(d, buffer),
                else => run(inner),
            };
        },
        .matrix_mode => |mode| state.matrix_mode = mode - modelview,
        .push => {
            stack.items[stack.top + 1] = stack.items[stack.top];
            stack.top += 1;
        },
        .pop => stack.top -|= 1,
        .multiply => |m| stack.current().* = multiply(stack.current(), &m),
        .color => |color| state.color = color,
        .normal => |normal| state.normal = normal,
        .enable => |cap| set(cap, true),
        .disable => |cap| set(cap, false),
        .bind => |texture| es.BindTexture(es.TEXTURE_2D, texture),
    }
}

fn set(cap: @"enum", on: bool) void {
    switch (cap) {
        es.TEXTURE_2D => state.textured = on,
        alpha_test => state.alpha_test = on,
        fog => state.fog = on,
        lighting => state.lit = on,
        light0, light0 + 1 => state.lights[cap - light0].enabled = on,
        normalize => state.normalize = on,
        rescale_normal => state.rescale = on,
        color_material => {
            if (state.color_material and !on) keepMaterial();
            state.color_material = on;
        },
        else => if (on) es.Enable(cap) else es.Disable(cap),
    }
}

fn keepMaterial() void {
    state.material_ambient = state.color;
    if (state.track_diffuse) state.material_diffuse = state.color;
}

pub fn Enable(cap: @"enum") void {
    run(.{ .enable = cap });
}
pub fn Disable(cap: @"enum") void {
    run(.{ .disable = cap });
}
pub fn BindTexture(_: @"enum", texture: uint) void {
    run(.{ .bind = texture });
}
pub fn ShadeModel(mode: @"enum") void {
    state.flat = mode == 0x1D00;
}
pub fn ClearDepth(depth: f64) void {
    es.ClearDepthf(@floatCast(depth));
}
pub fn AlphaFunc(_: @"enum", ref: f32) void {
    state.alpha_ref = ref;
}
pub fn TexParameteri(target: @"enum", pname: @"enum", param: i32) void {
    es.TexParameteri(target, pname, if (param == 0x2900) es.CLAMP_TO_EDGE else param);
}
pub fn BeginQuery(_: @"enum", id: uint) void {
    es.BeginQuery(es.ANY_SAMPLES_PASSED, id);
}

pub fn ReadPixels(x: i32, y: i32, width: i32, height: i32, format: @"enum", kind: @"enum", data: ?*anyopaque) void {
    if (format != es.RGB) return es.ReadPixels(x, y, width, height, format, kind, data);
    const count: usize = @intCast(width * height);
    const rgba = gpa.alloc([4]u8, count) catch return;
    defer gpa.free(rgba);
    es.ReadPixels(x, y, width, height, es.RGBA, kind, rgba.ptr);
    const rgb: [*][3]u8 = @ptrCast(data.?);
    for (rgba, rgb[0..count]) |from, *to| to.* = from[0..3].*;
}

pub fn MatrixMode(mode: @"enum") void {
    run(.{ .matrix_mode = mode });
}
pub fn LoadIdentity() void {
    state.matrices[state.matrix_mode].current().* = identity;
}
pub fn PushMatrix() void {
    run(.push);
}
pub fn PopMatrix() void {
    run(.pop);
}
pub fn MultMatrixf(m: *const Mat4) void {
    run(.{ .multiply = m.* });
}
pub fn Ortho(l: f64, r: f64, b: f64, t: f64, n: f64, f: f64) void {
    var m = identity;
    m[0] = @floatCast(2 / (r - l));
    m[5] = @floatCast(2 / (t - b));
    m[10] = @floatCast(-2 / (f - n));
    m[12] = @floatCast(-(r + l) / (r - l));
    m[13] = @floatCast(-(t + b) / (t - b));
    m[14] = @floatCast(-(f + n) / (f - n));
    MultMatrixf(&m);
}
pub fn Translatef(x: f32, y: f32, z: f32) void {
    var m = identity;
    m[12..15].* = .{ x, y, z };
    MultMatrixf(&m);
}
pub fn Scalef(x: f32, y: f32, z: f32) void {
    MultMatrixf(&.{ x, 0, 0, 0, 0, y, 0, 0, 0, 0, z, 0, 0, 0, 0, 1 });
}
pub fn Scaled(x: f64, y: f64, z: f64) void {
    Scalef(@floatCast(x), @floatCast(y), @floatCast(z));
}
pub fn Rotatef(angle: f32, ax: f32, ay: f32, az: f32) void {
    const length = @sqrt(ax * ax + ay * ay + az * az);
    if (length == 0) return;
    const x = ax / length;
    const y = ay / length;
    const z = az / length;
    const s = @sin(std.math.degreesToRadians(angle));
    const c = @cos(std.math.degreesToRadians(angle));
    const k = 1 - c;
    MultMatrixf(&.{
        x * x * k + c,     y * x * k + z * s, z * x * k - y * s, 0,
        x * y * k - z * s, y * y * k + c,     z * y * k + x * s, 0,
        x * z * k + y * s, y * z * k - x * s, z * z * k + c,     0,
        0,                 0,                 0,                 1,
    });
}
pub fn GetFloatv(pname: @"enum", data: [*]f32) void {
    switch (pname) {
        0x0BA6 => data[0..16].* = state.matrices[0].current().*,
        0x0BA7 => data[0..16].* = state.matrices[projection - modelview].current().*,
        else => es.GetFloatv(pname, data),
    }
}

pub fn Color3f(r: f32, g: f32, b: f32) void {
    Color4f(r, g, b, 1);
}
pub fn Color4f(r: f32, g: f32, b: f32, a: f32) void {
    run(.{ .color = .{ r, g, b, a } });
}
pub fn Normal3f(x: f32, y: f32, z: f32) void {
    run(.{ .normal = .{ x, y, z } });
}

pub fn ColorMaterial(_: @"enum", mode: @"enum") void {
    if (state.color_material) keepMaterial();
    state.track_diffuse = mode == 0x1602;
}
pub fn Lightfv(id: @"enum", pname: @"enum", params: [*]const f32) void {
    const light = &state.lights[id - light0];
    switch (pname) {
        0x1200 => light.ambient = params[0..3].*,
        0x1201 => light.diffuse = params[0..3].*,
        0x1203 => {
            const m = state.matrices[0].current();
            var length: f32 = 0;
            for (&light.direction, 0..) |*value, row| {
                value.* = m[row] * params[0] + m[4 + row] * params[1] + m[8 + row] * params[2];
                length += value.* * value.*;
            }
            for (&light.direction) |*value| value.* /= @sqrt(length);
        },
        else => {},
    }
}
pub fn LightModelfv(_: @"enum", params: [*]const f32) void {
    state.model_ambient = params[0..3].*;
}
pub fn Fogi(pname: @"enum", value: i32) void {
    if (pname == 0x0B65) state.fog_mode = value;
}
pub fn Fogf(pname: @"enum", value: f32) void {
    switch (pname) {
        0x0B62 => state.fog_range[2] = value,
        0x0B63 => state.fog_range[0] = value,
        0x0B64 => state.fog_range[1] = value,
        else => {},
    }
}
pub fn Fogfv(pname: @"enum", params: [*]const f32) void {
    if (pname == 0x0B66) state.fog_color = params[0..4].*;
}

fn setArray(array: @"enum", on: bool) void {
    switch (array) {
        0x8075 => state.arrays.normal = on,
        0x8076 => state.arrays.color = on,
        0x8078 => state.arrays.texture = on,
        else => {},
    }
}
pub fn EnableClientState(array: @"enum") void {
    setArray(array, true);
}
pub fn DisableClientState(array: @"enum") void {
    setArray(array, false);
}
pub fn VertexPointer(_: i32, _: @"enum", stride: i32, pointer: usize) void {
    std.debug.assert(stride == vertex_size);
    state.pointer = pointer;
}
pub fn TexCoordPointer(_: i32, _: @"enum", _: i32, _: usize) void {}
pub fn ColorPointer(_: i32, _: @"enum", _: i32, _: usize) void {}
pub fn NormalPointer(_: @"enum", _: i32, _: usize) void {}

pub fn DrawArrays(mode: @"enum", first: i32, count: i32) void {
    const from: [*]const u8 = @ptrFromInt(state.pointer);
    const bytes = from[@intCast(first * vertex_size)..@intCast((first + count) * vertex_size)];
    if (recording) |list| {
        const start: i32 = @intCast(recorded.items.len / vertex_size);
        recorded.appendSlice(gpa, bytes) catch @panic("OOM");
        const commands = lists.items[list].commands.items;
        if (mode == es.TRIANGLES and commands.len > 0) switch (commands[commands.len - 1]) {
            .draw => |*last| if (last.mode == mode and last.arrays == state.arrays) {
                last.count += count;
                return;
            },
            else => {},
        };
        return run(.{ .draw = .{ .mode = mode, .first = start, .count = count, .arrays = state.arrays } });
    }
    es.BindBuffer(es.ARRAY_BUFFER, state.stream);
    es.BufferData(es.ARRAY_BUFFER, @intCast(bytes.len), bytes.ptr, es.STREAM_DRAW);
    draw(.{ .mode = mode, .first = 0, .count = count, .arrays = state.arrays }, state.stream);
}

pub fn GenLists(count: i32) uint {
    if (lists.items.len == 0) lists.append(gpa, .{}) catch return 0;
    const first = lists.items.len;
    lists.appendNTimes(gpa, .{}, @intCast(count)) catch return 0;
    return @intCast(first);
}
pub fn DeleteLists(first: uint, count: i32) void {
    const end = first + @as(uint, @intCast(count));
    for (lists.items[first..end]) |*list| {
        if (list.buffer != 0) es.DeleteBuffers(1, @ptrCast(&list.buffer));
        list.commands.deinit(gpa);
        list.* = .{};
    }
    if (end == lists.items.len) lists.shrinkRetainingCapacity(first);
}
pub fn NewList(list: uint, _: @"enum") void {
    lists.items[list].commands.clearRetainingCapacity();
    recorded.clearRetainingCapacity();
    recording = list;
}
pub fn EndList() void {
    const list = &lists.items[recording orelse return];
    recording = null;
    if (recorded.items.len == 0) return;
    if (list.buffer == 0) es.GenBuffers(1, @ptrCast(&list.buffer));
    es.BindBuffer(es.ARRAY_BUFFER, list.buffer);
    es.BufferData(es.ARRAY_BUFFER, @intCast(recorded.items.len), recorded.items.ptr, es.STATIC_DRAW);
}
pub fn CallList(list: uint) void {
    run(.{ .call = list });
}
pub fn CallLists(count: i32, _: @"enum", names: *const anyopaque) void {
    const ids: [*]const uint = @ptrCast(@alignCast(names));
    for (ids[0..@intCast(count)]) |id| CallList(id);
}
