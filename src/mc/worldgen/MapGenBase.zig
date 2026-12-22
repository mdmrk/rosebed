const java = @import("java");
const oop = java.oop;

const World = @import("../world/World.zig");

const MapGenBase = @This();

pub const Kind = enum {
    plain,
    caves,
    caves_hell,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => MapGenBase,
            .caves => @import("MapGenCaves.zig"),
            .caves_hell => @import("MapGenCavesHell.zig"),
        };
    }
};

kind: Kind = .plain,
range: i32 = 8,
rand: java.Random,

/// java: MapGenBase.<init>()V
pub fn init(self: *MapGenBase) void {
    self.* = .{ .rand = .init(0) }; // Java's seed is arbitrary: generate always sets its own
}

/// java: MapGenBase.func_867_a(LIChunkProvider;LWorld;II[B)V
pub fn generate(self: *MapGenBase, world: *World, chunk_x: i32, chunk_z: i32, blocks: []i8) void {
    const range = self.range;
    self.rand.setSeed(world.getRandomSeed());
    const x_seed = @divTrunc(self.rand.nextLong(), 2) *% 2 +% 1;
    const z_seed = @divTrunc(self.rand.nextLong(), 2) *% 2 +% 1;

    var x = chunk_x -% range;
    while (x <= chunk_x +% range) : (x +%= 1) {
        var z = chunk_z -% range;
        while (z <= chunk_z +% range) : (z +%= 1) {
            self.rand.setSeed((@as(i64, x) *% x_seed +% @as(i64, z) *% z_seed) ^ world.getRandomSeed());
            oop.virtual(MapGenBase, "recursiveGenerate", self, .{ world, x, z, chunk_x, chunk_z, blocks });
        }
    }
}

/// java: MapGenBase.func_868_a(LWorld;IIII[B)V
pub fn recursiveGenerate(_: *MapGenBase, _: *World, _: i32, _: i32, _: i32, _: i32, _: []i8) void {}
