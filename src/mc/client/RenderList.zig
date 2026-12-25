const std = @import("std");

const java = @import("java");

const GLAllocation = @import("GLAllocation.zig");

const nio = java.nio;
const RenderList = @This();

const gl11 = @import("GL11.zig");

pub const GL11 = struct {
    pub const Call = union(enum) {
        push_matrix,
        translatef: [3]f32,
        call_lists: *const nio.IntBuffer,
        pop_matrix,
    };

    // Receives the calls in place of the GL context.
    pub var sink: ?*const fn (Call) void = null;

    fn emit(call: Call) void {
        const f = sink orelse {
            _ = gl11.dispatch(call);
            return;
        };
        f(call);
    }
    fn glPushMatrix() void {
        emit(.push_matrix);
    }
    fn glTranslatef(x: f32, y: f32, z: f32) void {
        emit(.{ .translatef = .{ x, y, z } });
    }
    fn glCallLists(lists: *const nio.IntBuffer) void {
        emit(.{ .call_lists = lists });
    }
    fn glPopMatrix() void {
        emit(.pop_matrix);
    }
};

field_1242_a: i32 = 0,
field_1241_b: i32 = 0,
field_1240_c: i32 = 0,
field_1239_d: f32 = 0,
field_1238_e: f32 = 0,
field_1237_f: f32 = 0,
field_1236_g: nio.IntBuffer,
field_1235_h: bool = false,
field_1234_i: bool = false,

/// java: RenderList.<init>()V
pub fn init(gpa: std.mem.Allocator) error{ IllegalArgument, OutOfMemory }!RenderList {
    return .{ .field_1236_g = try GLAllocation.createDirectIntBuffer(gpa, 65536) };
}

pub fn deinit(self: *RenderList, gpa: std.mem.Allocator) void {
    self.field_1236_g.deinit(gpa);
}

/// java: RenderList.func_861_a(IIIDDD)V
pub fn func_861_a(self: *RenderList, x: i32, y: i32, z: i32, view_x: f64, view_y: f64, view_z: f64) void {
    self.field_1235_h = true;
    self.field_1236_g.clear();
    self.field_1242_a = x;
    self.field_1241_b = y;
    self.field_1240_c = z;
    self.field_1239_d = @floatCast(view_x);
    self.field_1238_e = @floatCast(view_y);
    self.field_1237_f = @floatCast(view_z);
}

/// java: RenderList.func_862_a(III)Z
pub fn func_862_a(self: *const RenderList, x: i32, y: i32, z: i32) bool {
    return if (!self.field_1235_h) false else x == self.field_1242_a and y == self.field_1241_b and z == self.field_1240_c;
}

/// java: RenderList.func_858_a(I)V
pub fn func_858_a(self: *RenderList, list: i32) error{BufferOverflow}!void {
    try self.field_1236_g.put(list);
    if (self.field_1236_g.remaining() == 0) {
        self.func_860_a();
    }
}

/// java: RenderList.func_860_a()V
pub fn func_860_a(self: *RenderList) void {
    if (self.field_1235_h) {
        if (!self.field_1234_i) {
            self.field_1236_g.flip();
            self.field_1234_i = true;
        }

        if (self.field_1236_g.remaining() > 0) {
            GL11.glPushMatrix();
            GL11.glTranslatef(@as(f32, @floatFromInt(self.field_1242_a)) - self.field_1239_d, @as(f32, @floatFromInt(self.field_1241_b)) - self.field_1238_e, @as(f32, @floatFromInt(self.field_1240_c)) - self.field_1237_f);
            GL11.glCallLists(&self.field_1236_g);
            GL11.glPopMatrix();
        }
    }
}

/// java: RenderList.func_859_b()V
pub fn func_859_b(self: *RenderList) void {
    self.field_1235_h = false;
    self.field_1234_i = false;
}
