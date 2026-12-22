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

/// java: WorldGenerator.func_517_a(DDD)V
pub fn setGeneratorPosition(self: *WorldGenerator, x: f64, y: f64, z: f64) void {
    _ = self;
    _ = x;
    _ = y;
    _ = z;
}

/// java: WorldGenerator.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenerator, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    _ = self;
    _ = world;
    _ = rand;
    _ = x;
    _ = y;
    _ = z;
    // The Java method is abstract: the vtable entry is the body, and every concrete
    // generator overrides it, so the base class has no code of its own.
    @panic("TODO(port: WorldGenerator) abstract generate has no base-class body");
}
