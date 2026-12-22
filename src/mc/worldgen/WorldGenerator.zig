const std = @import("std");

const java = @import("java");
const World = @import("../world/World.zig");

const WorldGenerator = @This();

pub const VTable = struct {
    generate: *const fn (self: *anyopaque, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool,
    setGeneratorPosition: *const fn (self: *anyopaque, x: f64, y: f64, z: f64) void,
};

vtable: *const VTable,

/// java: WorldGenerator.<init>()V
pub fn init(vtable: *const VTable) WorldGenerator {
    return .{ .vtable = vtable };
}

pub fn setGeneratorPosition(self: *WorldGenerator, x: f64, y: f64, z: f64) void {
    self.vtable.setGeneratorPosition(self, x, y, z);
}

/// java: WorldGenerator.func_517_a(DDD)V
pub fn baseSetGeneratorPosition(_: *anyopaque, _: f64, _: f64, _: f64) void {}

/// java: WorldGenerator.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenerator, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    return self.vtable.generate(self, world, rand, x, y, z);
}
