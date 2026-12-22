const std = @import("std");

const java = @import("java");
const oop = java.oop;
const mc = @import("mc");
const MapGenBase = mc.MapGenBase;

const fixture = @import("fixture.zig");
const Record = fixture.Record;

const recorded = @embedFile("fixtures/TerrainBehaviour.tsv");

// Calls `method` with the record's arguments from `at` on. An array argument is copied and passed as
// a slice; the values left in it are the result.
fn call(comptime name: []const u8, r: *const Record, self: anytype, at: usize) !void {
    const T = @TypeOf(self.*);
    const params = @typeInfo(@TypeOf(@field(T, name))).@"fn".param_types;
    var args: std.meta.ArgsTuple(@TypeOf(@field(T, name))) = undefined;
    args[0] = self;
    var in: [512]f64 = undefined;
    var values: []f64 = &.{};
    inline for (params[1..], 1..) |P, i| {
        if (P.? == []f64) {
            values = fixture.parseArray(f64, r.args[at + i - 1], &in);
            args[i] = values;
        } else args[i] = r.arg(P.?, at + i - 1);
    }
    const result = @call(.auto, @field(T, name), args);
    if (@TypeOf(result) != void) return r.expect(f64, 0, result);
    var want_buf: [512]f64 = undefined;
    const want = fixture.parseArray(f64, r.rets[0], &want_buf);
    for (want, values, 0..) |w, v, i| if (@as(u64, @bitCast(w)) != @as(u64, @bitCast(v))) {
        std.debug.print("fixture line {d}: {s}.{s}: value {d} of {d}: java {d} zig {d}\n", .{ r.line, r.method, name, i, want.len, w, v });
        return error.ParityMismatch;
    };
}

fn noise(comptime name: []const u8, comptime methods: []const []const u8) !void {
    if (!@hasDecl(mc, name)) return;
    const T = @field(mc, name);
    const octaves = @typeInfo(@TypeOf(T.init)).@"fn".param_types.len == 2;
    var it = fixture.iter(recorded);
    while (it.next()) |rec| {
        const r = &rec;
        if (!r.is(name)) continue;
        const op = r.arg([]const u8, 0);
        var rand: java.Random = .init(r.arg(i64, 1));
        var g: T = if (octaves) T.init(&rand, r.arg(i32, 2)) else T.init(&rand);
        var done = false;
        if (std.mem.eql(u8, op, "init")) {
            done = true;
            if (!octaves) inline for (.{ "x_coord", "y_coord", "z_coord" }, 0..) |f, i| try r.expect(f64, i, @field(g, f));
            try r.expect(i32, if (octaves) 0 else 3, rand.nextInt());
        }
        inline for (methods) |m| if (std.mem.eql(u8, op, m)) {
            done = true;
            try call(m, r, &g, if (octaves) 3 else 2);
        };
        try std.testing.expect(done);
    }
}

test "every noise generator gives the real game's numbers, bit for bit" {
    try noise("NoiseGeneratorPerlin", &.{ "generateNoise", "noise2D", "populateNoiseArray" });
    try noise("NoiseGenerator2", &.{"populateNoiseArray"});
    try noise("NoiseGeneratorOctaves", &.{ "noise2D", "generateNoiseOctaves", "generateNoiseOctaves2D" });
    try noise("NoiseGeneratorOctaves2", &.{ "generateNoise", "generateNoiseGain" });
}

fn hash(blocks: []const i8) i32 {
    var h: i32 = 1;
    for (blocks) |b| h = h *% 31 +% b;
    return h;
}

fn terrain(b: *[32768]i8, s: *java.Random) void {
    const base: i8 = if (s.nextIntBound(2) == 0) 1 else 87;
    for (0..256) |column| {
        const surface = 60 + s.nextIntBound(50);
        for (0..128) |y| b[column * 128 + y] = if (y == 0) 7 else if (y < surface - 3) base else if (y < surface) 3 else if (y == surface) 2 else 0;
    }
    var n = s.nextIntBound(12);
    while (n > 0) : (n -= 1) {
        const k: usize = @intCast(s.nextIntBound(32768));
        b[k] = @intCast(8 + s.nextIntBound(4));
    }
}

fn carver(comptime name: []const u8) !void {
    if (!@hasDecl(mc, name)) return;
    var mismatches: u32 = 0;
    var it = fixture.iter(recorded);
    while (it.next()) |rec| {
        const r = &rec;
        if (!r.is(name)) continue;
        var s: java.Random = .init(r.arg(i64, 0));
        var world: mc.World = .{ .rand = .init(0), .random_seed = s.nextLong() };
        const x = s.nextIntBound(400) - 200;
        const z = s.nextIntBound(400) - 200;
        var blocks: [32768]i8 = undefined;
        terrain(&blocks, &s);
        try std.testing.expectEqual(r.arg(i32, 4), hash(&blocks));
        const old = blocks;
        var g: @field(mc, name) = undefined;
        g.init();
        const base = oop.cast(MapGenBase, &g);
        oop.virtual(MapGenBase, "generate", base, .{ &world, x, z, &blocks });

        var got: [6]i32 = .{ 0, 0, 0, -1, hash(&blocks), base.rand.nextInt() };
        for (blocks, old, 0..) |now, before, i| if (now != before) {
            if (got[3] < 0) got[3] = @intCast(i);
            got[0] += 1;
            if (now == 0) got[1] += 1;
            if (now == 10) got[2] += 1;
        };
        const labels = [_][]const u8{ "blocks changed", "of them now air", "now lava", "index of the first changed", "hash of the blocks", "next random number" };
        var same = true;
        for (got, 0..) |v, i| same = same and v == r.ret(i32, i);
        if (same) continue;
        std.debug.print("fixture line {d}: {s} at chunk ({d},{d})\n", .{ r.line, name, x, z });
        for (labels, got, 0..) |label, v, i| std.debug.print("  {s}: java {d} zig {d}{s}\n", .{ label, r.ret(i32, i), v, if (v == r.ret(i32, i)) "" else "  <--" });
        mismatches += 1;
        if (mismatches >= 3) break;
    }
    if (mismatches > 0) return error.ParityMismatch;
}

test "every MapGen* carves the blocks the real game carves" {
    try carver("MapGenBase");
    try carver("MapGenCaves");
    try carver("MapGenCavesHell");
}
