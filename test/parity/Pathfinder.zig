const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const IBlockAccess = mc.IBlockAccess;
const Path = mc.Path;
const PathEntity = mc.PathEntity;
const PathPoint = mc.PathPoint;

// The world of the generator.
const Blocks = struct {
    mode: i32 = 0,
    seed: i32 = 0,

    fn hash(x: i32, y: i32, z: i32, seed: i32) i32 {
        var h: i32 = (x *% 73856093) ^ (y *% 19349663) ^ (z *% 83492791) ^ seed;
        h ^= java.int.iushr(h, 13);
        h *%= 1274126177;
        return java.int.iushr(h, 8) & 0x7fffff;
    }

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const self: *Blocks = @ptrCast(@alignCast(p));
        const h = hash(x, y, z, self.seed);
        const ground: i32 = if ((self.mode & 1) == 0) 64 else 2;
        const rough: i32 = if (self.mode < 2) 2 else if (self.mode < 4) 4 else 7;
        const top = ground + @rem(hash(x, 0, z, self.seed), rough);
        const m = @rem(h, 100);
        if (y < top) return if (m < 3) 0 else 1;
        if (y == top) return if (m < 8) 9 else if (m < 12) 11 else if (m < 16) 64 else if (m < 19) 71 else if (m < 24) 6 else if (m < 28) 1 else if (m < 30) 20 else 0;
        return if (m < 4) 1 else if (m < 6) 64 else if (m < 7) 9 else 0;
    }

    fn getBlockMetadata(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const self: *Blocks = @ptrCast(@alignCast(p));
        return @rem(hash(z, y, x, self.seed), 16);
    }
};

fn entity(x: f64, y: f64, z: f64, width: f32, height: f32) mc.Entity {
    const half: f64 = width / 2.0;
    return .{
        .pos_x = x,
        .pos_y = y,
        .pos_z = z,
        .width = width,
        .height = height,
        .bounding_box = .{ .min_x = x - half, .min_y = y, .min_z = z - half, .max_x = x + half, .max_y = y + height, .max_z = z + half },
    };
}

// The coordinates, the length, the end, then the positions of a walk along the path.
fn expectPath(r: *const fixture.Record, path: ?*PathEntity, e: *const mc.Entity) !void {
    var expected: [4096]i32 = undefined;
    const coords = fixture.parseArray(i32, r.rets[0], &expected);
    const p = path orelse {
        try std.testing.expectEqual(0, coords.len);
        return;
    };
    defer p.destroy();
    try std.testing.expectEqual(coords.len, p.points.len * 3);
    for (p.points, 0..) |point, i| {
        try std.testing.expectEqualSlices(i32, coords[i * 3 ..][0..3], &.{ point.x_coord, point.y_coord, point.z_coord });
    }
    try r.expect(i32, 1, p.path_length);
    const last = p.func_22328_c().?;
    try r.expect(i32, 2, last.x_coord);
    try r.expect(i32, 3, last.y_coord);
    try r.expect(i32, 4, last.z_coord);
    var ret: usize = 5;
    var steps: i32 = 0;
    while (!p.isFinished()) {
        const v = p.getPosition(e);
        if (steps < 3) {
            try r.expect(f64, ret, v.x_coord);
            try r.expect(f64, ret + 1, v.y_coord);
            try r.expect(f64, ret + 2, v.z_coord);
            ret += 3;
        }
        p.incrementPathIndex();
        steps += 1;
    }
    try r.expect(i32, ret, steps);
}

test "paths, the open heap and path points are those of b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    const Block = mc.Block;
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();

    var blocks: Blocks = .{};
    var vtable: IBlockAccess.VTable = undefined;
    vtable.getBlockId = Blocks.getBlockId;
    vtable.getBlockMetadata = Blocks.getBlockMetadata;
    var finder = try mc.Pathfinder.init(gpa, .{ .ptr = &blocks, .vtable = &vtable });
    defer finder.deinit();

    var heap = try Path.init(gpa);
    defer heap.deinit(gpa);
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var added: std.ArrayList(*PathPoint) = .empty;
    defer added.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/Pathfinder.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("point")) {
            const x = r.arg(i32, 0);
            const y = r.arg(i32, 1);
            const z = r.arg(i32, 2);
            var a: PathPoint = .init(x, y, z);
            const b: PathPoint = .init(r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5));
            const c: PathPoint = .init(x, y, z);
            // The last record is the pair whose hashes collide.
            const collision = x == 0 and r.arg(i32, 3) == 32768;
            try r.expect(i32, 0, if (collision) a.hashCode() else PathPoint.func_22329_a(x, y, z));
            try r.expect(i32, 1, a.hashCode());
            try r.expect(f32, 2, a.distanceTo(&b));
            try r.expect(bool, 3, a.equals(&b));
            try r.expect(bool, 4, collision or a.equals(&c));
            try r.expect(bool, 5, a.isAssigned());
            const text = try a.toString(gpa);
            defer gpa.free(text);
            try std.testing.expectEqualStrings(r.ret([]const u8, 6), text);
        } else if (r.is("clearPath")) {
            heap.clearPath();
        } else if (r.is("addPoint")) {
            const point = try arena.allocator().create(PathPoint);
            point.* = .init(r.arg(i32, 0), 0, 0);
            point.distance_to_target = r.arg(f32, 1);
            try added.append(gpa, point);
            _ = try heap.addPoint(gpa, point);
            try r.expect(i32, 0, point.index);
            try r.expect(bool, 1, heap.isPathEmpty());
        } else if (r.is("dequeue")) {
            const point = heap.dequeue();
            try r.expect(i32, 0, point.x_coord);
            try r.expect(bool, 1, heap.isPathEmpty());
        } else if (r.is("changeDistance")) {
            const point = added.items[@intCast(r.arg(i32, 0))];
            heap.changeDistance(point, r.arg(f32, 1));
            try r.expect(i32, 0, point.index);
        } else if (r.is("toEntity") or r.is("toXYZ")) {
            blocks.mode = r.arg(i32, 0);
            blocks.seed = r.arg(i32, 1);
            var e = entity(r.arg(f64, 2), r.arg(f64, 3), r.arg(f64, 4), r.arg(f32, 5), r.arg(f32, 6));
            const range = r.arg(f32, 7);
            if (r.is("toEntity")) {
                var target = entity(r.arg(f64, 8), r.arg(f64, 9), r.arg(f64, 10), 0.6, 1.8);
                try expectPath(r, try finder.createEntityPathTo(&e, &target, range), &e);
            } else {
                try expectPath(r, try finder.createEntityPathToXYZ(&e, r.arg(i32, 8), r.arg(i32, 9), r.arg(i32, 10), range), &e);
            }
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
