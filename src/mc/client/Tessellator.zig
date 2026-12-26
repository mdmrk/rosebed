const std = @import("std");
const builtin = @import("builtin");

const java = @import("java");

const int = java.int;
const nio = java.nio;

const Tessellator = @This();

const gl11 = @import("GL11.zig");

pub const GL11 = struct {
    pub const GL_TRIANGLES: i32 = 4;
    pub const GL_UNSIGNED_BYTE: i32 = 5121;
    pub const GL_FLOAT: i32 = 5126;
    pub const GL_BYTE: i32 = 5120;
    pub const GL_VERTEX_ARRAY: i32 = 32884;
    pub const GL_NORMAL_ARRAY: i32 = 32885;
    pub const GL_COLOR_ARRAY: i32 = 32886;
    pub const GL_TEXTURE_COORD_ARRAY: i32 = 32888;

    // `data` starts where the Java buffer's position was when it was handed over.
    pub const Pointer = struct { size: i32, type: i32, stride: i32, data: []const u8 };
    pub const Call = union(enum) {
        tex_coord_pointer: Pointer,
        color_pointer: Pointer,
        normal_pointer: Pointer,
        vertex_pointer: Pointer,
        enable_client_state: i32,
        disable_client_state: i32,
        draw_arrays: struct { mode: i32, first: i32, count: i32 },
        color4f: [4]f32,
        translatef: [3]f32,
    };

    // Receives the calls in place of the GL context.
    pub var sink: ?*const fn (Call) void = null;

    pub fn glColor4f(r: f32, g: f32, b: f32, a: f32) void {
        emit(.{ .color4f = .{ r, g, b, a } });
    }

    pub fn glTranslatef(x: f32, y: f32, z: f32) void {
        emit(.{ .translatef = .{ x, y, z } });
    }

    fn emit(call: Call) void {
        const f = sink orelse {
            _ = gl11.dispatch(call);
            return;
        };
        f(call);
    }
};

pub var convert_quads_to_triangles: bool = true;
pub var try_vbo: bool = false;

const instance_size = 2097152;
var instance_bytes: [instance_size * 4]u8 align(4) = @splat(0);
var instance_raw: [instance_size]i32 = @splat(0);

/// java: Tessellator.<clinit>()V
pub var instance: Tessellator = .{
    .byte_buffer = .{ .data = &instance_bytes, .limit = instance_size * 4 },
    .raw_buffer = &instance_raw,
    .buffer_size = instance_size,
};

byte_buffer: nio.ByteBuffer,
raw_buffer: []i32,
vertex_count: i32 = 0,
texture_u: f64 = 0,
texture_v: f64 = 0,
color: i32 = 0,
has_color: bool = false,
has_texture: bool = false,
has_normals: bool = false,
raw_buffer_index: i32 = 0,
added_vertices: i32 = 0,
is_color_disabled: bool = false,
draw_mode: i32 = 0,
x_offset: f64 = 0,
y_offset: f64 = 0,
z_offset: f64 = 0,
normal: i32 = 0,
is_drawing: bool = false,
use_vbo: bool = false,
vbo_index: i32 = 0,
vbo_count: i32 = 10,
buffer_size: i32,

/// java: Tessellator.<init>(I)V
pub fn init(gpa: std.mem.Allocator, size: i32) error{ IllegalArgument, OutOfMemory }!Tessellator {
    var byte_buffer = try nio.ByteBuffer.allocateDirect(gpa, int.ishl(size, 2));
    errdefer byte_buffer.deinit(gpa);
    const raw_buffer = try gpa.alloc(i32, @intCast(size));
    @memset(raw_buffer, 0);
    // TODO(port: GL11) the capability check and the vertex buffer objects; nothing sets try_vbo.
    if (try_vbo) @panic("TODO(port: GL11)");
    return .{ .byte_buffer = byte_buffer, .raw_buffer = raw_buffer, .buffer_size = size };
}

pub fn deinit(self: *Tessellator, gpa: std.mem.Allocator) void {
    self.byte_buffer.deinit(gpa);
    gpa.free(self.raw_buffer);
}

/// java: Tessellator.draw()V
pub fn draw(self: *Tessellator) void {
    if (!self.is_drawing) {
        @panic("Not tesselating!");
    } else {
        self.is_drawing = false;
        if (self.vertex_count > 0) {
            var int_buffer = self.byte_buffer.asIntBuffer();
            int_buffer.clear();
            const length: usize = @intCast(self.raw_buffer_index);
            @memcpy(int_buffer.data[0..length], self.raw_buffer[0..length]);
            self.byte_buffer.position = 0;
            self.byte_buffer.limit = self.raw_buffer_index *% 4;
            if (self.use_vbo) {
                self.vbo_index = int.irem(self.vbo_index +% 1, self.vbo_count);
                // TODO(port: GL11) glBindBufferARB, glBufferDataARB and the offsets into the VBO.
                @panic("TODO(port: GL11)");
            }

            const data = self.byte_buffer.data[0..@intCast(self.byte_buffer.limit)];
            if (self.has_texture) {
                GL11.emit(.{ .tex_coord_pointer = .{ .size = 2, .type = GL11.GL_FLOAT, .stride = 32, .data = data[12..] } });
                GL11.emit(.{ .enable_client_state = GL11.GL_TEXTURE_COORD_ARRAY });
            }

            if (self.has_color) {
                self.byte_buffer.position = 20;
                GL11.emit(.{ .color_pointer = .{ .size = 4, .type = GL11.GL_UNSIGNED_BYTE, .stride = 32, .data = data[20..] } });
                GL11.emit(.{ .enable_client_state = GL11.GL_COLOR_ARRAY });
            }

            if (self.has_normals) {
                self.byte_buffer.position = 24;
                GL11.emit(.{ .normal_pointer = .{ .size = 3, .type = GL11.GL_BYTE, .stride = 32, .data = data[24..] } });
                GL11.emit(.{ .enable_client_state = GL11.GL_NORMAL_ARRAY });
            }

            GL11.emit(.{ .vertex_pointer = .{ .size = 3, .type = GL11.GL_FLOAT, .stride = 32, .data = data } });
            GL11.emit(.{ .enable_client_state = GL11.GL_VERTEX_ARRAY });
            if (self.draw_mode == 7 and convert_quads_to_triangles) {
                GL11.emit(.{ .draw_arrays = .{ .mode = GL11.GL_TRIANGLES, .first = 0, .count = self.vertex_count } });
            } else {
                GL11.emit(.{ .draw_arrays = .{ .mode = self.draw_mode, .first = 0, .count = self.vertex_count } });
            }

            GL11.emit(.{ .disable_client_state = GL11.GL_VERTEX_ARRAY });
            if (self.has_texture) {
                GL11.emit(.{ .disable_client_state = GL11.GL_TEXTURE_COORD_ARRAY });
            }

            if (self.has_color) {
                GL11.emit(.{ .disable_client_state = GL11.GL_COLOR_ARRAY });
            }

            if (self.has_normals) {
                GL11.emit(.{ .disable_client_state = GL11.GL_NORMAL_ARRAY });
            }
        }

        self.reset();
    }
}

/// java: Tessellator.reset()V
fn reset(self: *Tessellator) void {
    self.vertex_count = 0;
    self.byte_buffer.position = 0;
    self.byte_buffer.limit = @intCast(self.byte_buffer.data.len);
    self.raw_buffer_index = 0;
    self.added_vertices = 0;
}

/// java: Tessellator.startDrawingQuads()V
pub fn startDrawingQuads(self: *Tessellator) void {
    self.startDrawing(7);
}

/// java: Tessellator.startDrawing(I)V
pub fn startDrawing(self: *Tessellator, mode: i32) void {
    if (self.is_drawing) {
        @panic("Already tesselating!");
    } else {
        self.is_drawing = true;
        self.reset();
        self.draw_mode = mode;
        self.has_normals = false;
        self.has_color = false;
        self.has_texture = false;
        self.is_color_disabled = false;
    }
}

/// java: Tessellator.setTextureUV(DD)V
pub fn setTextureUV(self: *Tessellator, u: f64, v: f64) void {
    self.has_texture = true;
    self.texture_u = u;
    self.texture_v = v;
}

/// java: Tessellator.setColorOpaque_F(FFF)V
pub fn setColorOpaque_F(self: *Tessellator, r: f32, g: f32, b: f32) void {
    self.setColorOpaque(int.f2i(r * 255.0), int.f2i(g * 255.0), int.f2i(b * 255.0));
}

/// java: Tessellator.setColorRGBA_F(FFFF)V
pub fn setColorRGBA_F(self: *Tessellator, r: f32, g: f32, b: f32, a: f32) void {
    self.setColorRGBA(int.f2i(r * 255.0), int.f2i(g * 255.0), int.f2i(b * 255.0), int.f2i(a * 255.0));
}

/// java: Tessellator.setColorOpaque(III)V
pub fn setColorOpaque(self: *Tessellator, r: i32, g: i32, b: i32) void {
    self.setColorRGBA(r, g, b, 255);
}

/// java: Tessellator.setColorRGBA(IIII)V
pub fn setColorRGBA(self: *Tessellator, red: i32, green: i32, blue: i32, alpha: i32) void {
    var r = red;
    var g = green;
    var b = blue;
    var a = alpha;
    if (!self.is_color_disabled) {
        if (r > 255) r = 255;
        if (g > 255) g = 255;
        if (b > 255) b = 255;
        if (a > 255) a = 255;
        if (r < 0) r = 0;
        if (g < 0) g = 0;
        if (b < 0) b = 0;
        if (a < 0) a = 0;

        self.has_color = true;
        if (builtin.cpu.arch.endian() == .little) {
            self.color = int.ishl(a, 24) | int.ishl(b, 16) | int.ishl(g, 8) | r;
        } else {
            self.color = int.ishl(r, 24) | int.ishl(g, 16) | int.ishl(b, 8) | a;
        }
    }
}

/// java: Tessellator.addVertexWithUV(DDDDD)V
pub fn addVertexWithUV(self: *Tessellator, x: f64, y: f64, z: f64, u: f64, v: f64) void {
    self.setTextureUV(u, v);
    self.addVertex(x, y, z);
}

/// java: Tessellator.addVertex(DDD)V
pub fn addVertex(self: *Tessellator, x: f64, y: f64, z: f64) void {
    self.added_vertices +%= 1;
    if (self.draw_mode == 7 and convert_quads_to_triangles and int.irem(self.added_vertices, 4) == 0) {
        var i: i32 = 0;
        while (i < 2) : (i += 1) {
            const back = 8 * (3 - i);
            if (self.has_texture) {
                self.at(3).* = self.at(3 - back).*;
                self.at(4).* = self.at(4 - back).*;
            }

            if (self.has_color) {
                self.at(5).* = self.at(5 - back).*;
            }

            self.at(0).* = self.at(0 - back).*;
            self.at(1).* = self.at(1 - back).*;
            self.at(2).* = self.at(2 - back).*;
            self.vertex_count +%= 1;
            self.raw_buffer_index +%= 8;
        }
    }

    if (self.has_texture) {
        self.at(3).* = floatBits(self.texture_u);
        self.at(4).* = floatBits(self.texture_v);
    }

    if (self.has_color) {
        self.at(5).* = self.color;
    }

    if (self.has_normals) {
        self.at(6).* = self.normal;
    }

    self.at(0).* = floatBits(x + self.x_offset);
    self.at(1).* = floatBits(y + self.y_offset);
    self.at(2).* = floatBits(z + self.z_offset);
    self.raw_buffer_index +%= 8;
    self.vertex_count +%= 1;
    if (int.irem(self.vertex_count, 4) == 0 and self.raw_buffer_index >= self.buffer_size -% 32) {
        self.draw();
        self.is_drawing = true;
    }
}

fn at(self: *Tessellator, offset: i32) *i32 {
    return &self.raw_buffer[@intCast(self.raw_buffer_index +% offset)];
}

fn floatBits(v: f64) i32 {
    return @bitCast(@as(f32, @floatCast(v)));
}

/// java: Tessellator.setColorOpaque_I(I)V
pub fn setColorOpaque_I(self: *Tessellator, rgb: i32) void {
    const r = int.ishr(rgb, 16) & 255;
    const g = int.ishr(rgb, 8) & 255;
    const b = rgb & 255;
    self.setColorOpaque(r, g, b);
}

/// java: Tessellator.setColorRGBA_I(II)V
pub fn setColorRGBA_I(self: *Tessellator, rgb: i32, a: i32) void {
    const r = int.ishr(rgb, 16) & 255;
    const g = int.ishr(rgb, 8) & 255;
    const b = rgb & 255;
    self.setColorRGBA(r, g, b, a);
}

/// java: Tessellator.disableColor()V
pub fn disableColor(self: *Tessellator) void {
    self.is_color_disabled = true;
}

/// java: Tessellator.setNormal(FFF)V
pub fn setNormal(self: *Tessellator, x: f32, y: f32, z: f32) void {
    if (!self.is_drawing) {
        std.log.scoped(.stdout).info("But..", .{});
    }

    self.has_normals = true;
    const nx: i32 = int.i2b(int.f2i(x * 128.0));
    const ny: i32 = int.i2b(int.f2i(y * 127.0));
    const nz: i32 = int.i2b(int.f2i(z * 127.0));
    self.normal = nx | int.ishl(ny, 8) | int.ishl(nz, 16);
}

/// java: Tessellator.setTranslationD(DDD)V
pub fn setTranslationD(self: *Tessellator, x: f64, y: f64, z: f64) void {
    self.x_offset = x;
    self.y_offset = y;
    self.z_offset = z;
}

/// java: Tessellator.setTranslationF(FFF)V
pub fn setTranslationF(self: *Tessellator, x: f32, y: f32, z: f32) void {
    self.x_offset += @as(f64, x);
    self.y_offset += @as(f64, y);
    self.z_offset += @as(f64, z);
}
