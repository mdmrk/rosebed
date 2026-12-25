const std = @import("std");

pub const ByteBuffer = struct {
    data: []align(4) u8,
    position: i32 = 0,
    limit: i32,

    pub fn allocateDirect(gpa: std.mem.Allocator, capacity: i32) error{ IllegalArgument, OutOfMemory }!ByteBuffer {
        if (capacity < 0) return error.IllegalArgument;
        const data = try gpa.alignedAlloc(u8, .@"4", @intCast(capacity));
        @memset(data, 0);
        return .{ .data = data, .limit = capacity };
    }

    pub fn deinit(self: ByteBuffer, gpa: std.mem.Allocator) void {
        gpa.free(self.data);
    }

    pub fn asIntBuffer(self: ByteBuffer) IntBuffer {
        return .wrap(std.mem.bytesAsSlice(i32, self.data[0 .. self.data.len / 4 * 4]));
    }

    pub fn asFloatBuffer(self: ByteBuffer) FloatBuffer {
        return .wrap(std.mem.bytesAsSlice(f32, self.data[0 .. self.data.len / 4 * 4]));
    }
};

pub const IntBuffer = Buffer(i32);
pub const FloatBuffer = Buffer(f32);

fn Buffer(comptime T: type) type {
    return struct {
        const Self = @This();

        data: []align(4) T,
        position: i32 = 0,
        limit: i32,

        pub fn wrap(data: []align(4) T) Self {
            return .{ .data = data, .limit = @intCast(data.len) };
        }

        pub fn deinit(self: Self, gpa: std.mem.Allocator) void {
            gpa.free(self.data);
        }

        pub fn capacity(self: *const Self) i32 {
            return @intCast(self.data.len);
        }

        pub fn clear(self: *Self) void {
            self.position = 0;
            self.limit = self.capacity();
        }

        pub fn flip(self: *Self) void {
            self.limit = self.position;
            self.position = 0;
        }

        pub fn setLimit(self: *Self, limit: i32) void {
            std.debug.assert(limit >= 0 and limit <= self.capacity());
            self.limit = limit;
            if (self.position > limit) self.position = limit;
        }

        pub fn remaining(self: *const Self) i32 {
            return self.limit - self.position;
        }

        pub fn put(self: *Self, value: T) error{BufferOverflow}!void {
            if (self.position >= self.limit) return error.BufferOverflow;
            self.data[@intCast(self.position)] = value;
            self.position += 1;
        }

        pub fn get(self: *const Self, index: i32) T {
            std.debug.assert(index < self.limit);
            return self.data[@intCast(index)];
        }

        pub fn getArray(self: *Self, dst: []T) void {
            std.debug.assert(dst.len <= self.remaining());
            @memcpy(dst, self.data[@intCast(self.position)..][0..dst.len]);
            self.position += @intCast(dst.len);
        }
    };
}
