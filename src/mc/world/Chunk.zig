const std = @import("std");

const World = @import("World.zig");

const Chunk = @This();

// TODO(port: Chunk) Java's Chunk(World, byte[], int, int); it keeps the blocks.
pub fn initBlocks(_: std.mem.Allocator, _: *World, _: *[32768]i8, _: i32, _: i32) !*Chunk {
    @panic("TODO(port: Chunk)");
}

pub fn getBlockID(_: *Chunk, _: i32, _: i32, _: i32) i32 {
    @panic("TODO(port: Chunk)");
}

pub fn getHeightValue(_: *Chunk, _: i32, _: i32) i32 {
    @panic("TODO(port: Chunk)");
}
