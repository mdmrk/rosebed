const std = @import("std");

const java = @import("java");
const World = @import("World.zig");

const WorldServer = @This();

pub const Base = World;

base: World = .{ .rand = java.Random.init(0) },

// TODO(port: server-2)
pub fn func_28096_a(_: *WorldServer, _: ?*anyopaque, _: i32, _: i32, _: i32, _: i32) void {
    @panic("TODO(port: server-2)");
}

// TODO(port: server-2)
pub fn func_28101_a(_: *WorldServer, _: ?*anyopaque, _: i32, _: i32, _: i32, _: i32, _: i32) void {
    @panic("TODO(port: server-2)");
}
