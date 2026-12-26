const std = @import("std");

const java = @import("java");

const nio = java.nio;
const GLAllocation = @This();

const gl11 = @import("GL11.zig");

pub const GL11 = struct {
    // Names the lists in place of the GL context.
    pub var gen_lists: ?*const fn (i32) i32 = null;

    fn glGenLists(count: i32) i32 {
        const f = gen_lists orelse return gl11.glGenLists(count);
        return f(count);
    }
    pub var gen_textures: ?*const fn (*nio.IntBuffer) void = null;

    fn glGenTextures(names: *nio.IntBuffer) void {
        const f = gen_textures orelse return gl11.glGenTextures(names);
        f(names);
    }
    pub var delete_lists: ?*const fn (i32, i32) void = null;

    fn glDeleteLists(list: i32, count: i32) void {
        if (delete_lists) |f| f(list, count) else gl11.glDeleteLists(list, count);
    }
    fn glDeleteTextures(names: *const nio.IntBuffer) void {
        gl11.glDeleteTextures(names.data[@intCast(names.position)..@intCast(names.limit)]);
    }
};

pub var display_lists: std.ArrayList(i32) = .empty;
pub var texture_names: std.ArrayList(i32) = .empty;

/// java: GLAllocation.<clinit>()V
pub fn clinit() void {}

/// java: GLAllocation.<init>()V
pub fn init() GLAllocation {
    return .{};
}

/// java: GLAllocation.generateDisplayLists(I)I
pub fn generateDisplayLists(gpa: std.mem.Allocator, count: i32) std.mem.Allocator.Error!i32 {
    const first = GL11.glGenLists(count);
    try display_lists.append(gpa, first);
    try display_lists.append(gpa, count);
    return first;
}

/// java: GLAllocation.generateTextureNames(Ljava/nio/IntBuffer;)V
pub fn generateTextureNames(gpa: std.mem.Allocator, names: *nio.IntBuffer) std.mem.Allocator.Error!void {
    GL11.glGenTextures(names);

    var i = names.position;
    while (i < names.limit) : (i += 1) {
        try texture_names.append(gpa, names.get(i));
    }
}

/// java: GLAllocation.func_28194_b(I)V
pub fn func_28194_b(list: i32) error{IndexOutOfBounds}!void {
    // Finds the first equal value, which can be a count rather than a list name (b1.7.3 bug).
    const i = std.mem.findScalar(i32, display_lists.items, list) orelse return error.IndexOutOfBounds;
    GL11.glDeleteLists(display_lists.items[i], display_lists.items[i + 1]);
    _ = display_lists.orderedRemove(i);
    _ = display_lists.orderedRemove(i);
}

/// java: GLAllocation.deleteTexturesAndDisplayLists()V
pub fn deleteTexturesAndDisplayLists(gpa: std.mem.Allocator) error{ IllegalArgument, OutOfMemory, BufferOverflow }!void {
    var i: usize = 0;
    while (i < display_lists.items.len) : (i += 2) {
        GL11.glDeleteLists(display_lists.items[i], display_lists.items[i + 1]);
    }

    var names = try createDirectIntBuffer(gpa, @intCast(texture_names.items.len));
    defer names.deinit(gpa);
    names.flip();
    GL11.glDeleteTextures(&names);

    // The limit is 0 here, so any texture name overflows and the lists are never cleared (b1.7.3 bug).
    for (texture_names.items) |name| {
        try names.put(name);
    }

    names.flip();
    GL11.glDeleteTextures(&names);
    display_lists.clearRetainingCapacity();
    texture_names.clearRetainingCapacity();
}

/// java: GLAllocation.createDirectByteBuffer(I)Ljava/nio/ByteBuffer;
pub fn createDirectByteBuffer(gpa: std.mem.Allocator, capacity: i32) error{ IllegalArgument, OutOfMemory }!nio.ByteBuffer {
    const buffer = try nio.ByteBuffer.allocateDirect(gpa, capacity);
    return buffer;
}

/// java: GLAllocation.createDirectIntBuffer(I)Ljava/nio/IntBuffer;
pub fn createDirectIntBuffer(gpa: std.mem.Allocator, capacity: i32) error{ IllegalArgument, OutOfMemory }!nio.IntBuffer {
    return (try createDirectByteBuffer(gpa, java.int.ishl(capacity, 2))).asIntBuffer();
}

/// java: GLAllocation.createDirectFloatBuffer(I)Ljava/nio/FloatBuffer;
pub fn createDirectFloatBuffer(gpa: std.mem.Allocator, capacity: i32) error{ IllegalArgument, OutOfMemory }!nio.FloatBuffer {
    return (try createDirectByteBuffer(gpa, java.int.ishl(capacity, 2))).asFloatBuffer();
}
