const std = @import("std");

const java = @import("java");
const mc = @import("mc");
const World = mc.World;

const fixture = @import("fixture.zig");

const Ground = struct {
    salt: i32,
    reads: i32 = 0,
    placed: [64]struct { x: i32, y: i32, z: i32, id: i32 } = undefined,
    count: usize = 0,
    log: [4096]u8 = undefined,
    length: usize = 0,

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const self: *Ground = @ptrCast(@alignCast(p));
        self.reads = ((self.reads *% 31 +% x) *% 31 +% y) *% 31 +% z;
        for (self.placed[0..self.count]) |b| {
            if (b.x == x and b.y == y and b.z == z) return b.id;
        }
        const n = @mod(x *% 7 +% y *% 3 +% z *% 5 +% self.salt *% (x +% 2 *% z +% 1), 6);
        return if (n < 3) 0 else if (n < 5) 87 else 1;
    }

    fn set(p: *anyopaque, x: i32, y: i32, z: i32, id: i32) bool {
        const self: *Ground = @ptrCast(@alignCast(p));
        self.placed[self.count] = .{ .x = x, .y = y, .z = z, .id = id };
        self.count += 1;
        const s = std.fmt.bufPrint(self.log[self.length..], "set({d},{d},{d},{d}) ", .{ x, y, z, id }) catch unreachable;
        self.length += s.len;
        return true;
    }
};

test "nether fire is scattered like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = Ground.getBlockId;
    vtable.setBlockWithNotify = Ground.set;
    var generator: mc.WorldGenFire = undefined;
    generator.init();
    var it = fixture.iter(@embedFile("fixtures/WorldGenFire.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("generate")) {
            var ground: Ground = .{ .salt = r.arg(i32, 4) };
            var world: World = .{ .rand = .init(0), .hooks = .{ .ptr = &ground, .vtable = &vtable } };
            var rand: java.Random = .init(r.arg(i64, 0));
            const result = generator.generate(&world, &rand, r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3));
            try r.expect(bool, 0, result);
            try r.expect(i32, 1, ground.reads);
            try r.expect(i64, 2, rand.nextLong());
            try r.expect([]const u8, 3, ground.log[0..ground.length]);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
