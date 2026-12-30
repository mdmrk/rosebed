//! `java.Deflater` against zlib's own C code: Java's `Deflater` is no more than a call to it. No fixture,
//! because the Java of a machine takes the zlib of its system, which may be another (zlib-ng).

const std = @import("std");

const java = @import("java");

extern fn compress2(dest: [*]u8, dest_len: *c_ulong, source: [*]const u8, source_len: c_ulong, level: c_int) c_int;

const gpa = std.testing.allocator;

const Stream = extern struct {
    next_in: [*]const u8 = "",
    avail_in: c_uint = 0,
    total_in: c_ulong = 0,
    next_out: [*]u8 = undefined,
    avail_out: c_uint = 0,
    total_out: c_ulong = 0,
    msg: ?[*:0]const u8 = null,
    state: ?*anyopaque = null,
    zalloc: ?*anyopaque = null,
    zfree: ?*anyopaque = null,
    @"opaque": ?*anyopaque = null,
    data_type: c_int = 0,
    adler: c_ulong = 0,
    reserved: c_ulong = 0,
};

extern fn deflateInit_(stream: *Stream, level: c_int, version: [*:0]const u8, size: c_int) c_int;
extern fn deflate(stream: *Stream, flush: c_int) c_int;
extern fn deflateEnd(stream: *Stream) c_int;
extern fn zlibVersion() [*:0]const u8;

fn inPieces(random: std.Random, input: []const u8, longest: usize, out: []u8) !usize {
    var stream: Stream = .{};
    try std.testing.expectEqual(0, deflateInit_(&stream, -1, zlibVersion(), @sizeOf(Stream)));
    defer _ = deflateEnd(&stream);
    var buffer: [512]u8 = undefined;
    var len: usize = 0;
    var at: usize = 0;
    while (true) {
        const n = @min(input.len - at, 1 + random.uintLessThan(usize, longest));
        const last = n == 0;
        stream.next_in = input[at..].ptr;
        stream.avail_in = @intCast(n);
        at += n;
        while (last or stream.avail_in > 0) {
            stream.next_out = &buffer;
            stream.avail_out = buffer.len;
            const result = deflate(&stream, if (last) 4 else 0);
            const got = buffer.len - stream.avail_out;
            @memcpy(out[len..][0..got], buffer[0..got]);
            len += got;
            if (result == 1) return len;
            try std.testing.expectEqual(0, result);
        }
    }
}

fn expectSamePieces(random: std.Random, input: []const u8, longest: usize) !void {
    const pieces = try gpa.alloc(u8, java.Deflater.bound(input.len));
    defer gpa.free(pieces);
    const len = try inPieces(random, input, longest, pieces);
    const whole = try gpa.alloc(u8, java.Deflater.bound(input.len));
    defer gpa.free(whole);
    const n = try java.Deflater.deflate(gpa, input, whole);
    try std.testing.expect(std.mem.eql(u8, pieces[0..len], whole[0..n]));
}

fn expectSame(input: []const u8) !void {
    const room = java.Deflater.bound(input.len);
    const expected = try gpa.alloc(u8, room);
    defer gpa.free(expected);
    var len: c_ulong = @intCast(room);
    try std.testing.expectEqual(0, compress2(expected.ptr, &len, input.ptr, @intCast(input.len), -1));

    const actual = try gpa.alloc(u8, room);
    defer gpa.free(actual);
    const n = try java.Deflater.deflate(gpa, input, actual);
    if (!std.mem.eql(u8, expected[0..len], actual[0..n])) {
        std.debug.print("{d} bytes: zlib gives {d}, java.Deflater {d}\n", .{ input.len, len, n });
        return error.TestExpectedEqual;
    }
}

fn fill(random: std.Random, data: []u8, kind: u32) void {
    switch (kind) {
        0 => for (data) |*b| {
            b.* = random.int(u8);
        },
        1 => {
            const values = random.intRangeAtMost(u8, 1, 40);
            for (data) |*b| b.* = random.uintLessThan(u8, values);
        },
        2, 3 => {
            var at: usize = 0;
            while (at < data.len) {
                const n = @min(data.len - at, 1 + random.uintLessThan(usize, if (kind == 2) 12 else 600));
                const what = random.uintLessThan(u32, 3);
                const from = if (at == 0) 0 else random.uintLessThan(usize, at);
                const value = random.int(u8);
                for (data[at..][0..n], 0..) |*b, i| b.* = switch (what) {
                    0 => value,
                    1 => if (at == 0) 7 else data[from + i],
                    else => random.int(u8) & 0x33,
                };
                at += n;
            }
        },
        4 => {
            const period = 32506 - 4 + random.uintLessThan(usize, 9);
            for (data, 0..) |*b, i| b.* = if (i < period) random.int(u8) else data[i - period];
        },
        else => for (data) |*b| {
            b.* = @intCast(@min(@clz(random.int(u32)) * 2 + random.uintLessThan(u32, 2), 255));
        },
    }
}

test "Deflater: gives the very bytes of zlib's deflate" {
    var prng: std.Random.DefaultPrng = .init(51);
    const random = prng.random();
    const buffer = try gpa.alloc(u8, 200000);
    defer gpa.free(buffer);

    for (0..20000) |i| {
        const data = buffer[0 .. i % 400];
        fill(random, data, random.uintLessThan(u32, 6));
        try expectSame(data);
    }
    for (0..240) |i| {
        const len = switch (i % 4) {
            0 => random.uintLessThan(usize, 20000),
            1 => 81920,
            2 => 65536 - 262 - 3 + random.uintLessThan(usize, 7),
            else => random.uintLessThan(usize, buffer.len),
        };
        fill(random, buffer[0..len], @intCast(i / 4 % 6));
        try expectSame(buffer[0..len]);
    }
}

test "Deflater: what is written in pieces, as a region file is, gives the same bytes" {
    var prng: std.Random.DefaultPrng = .init(9);
    const random = prng.random();
    const buffer = try gpa.alloc(u8, 200000);
    defer gpa.free(buffer);
    for (0..180) |i| {
        const data = buffer[0..if (i % 2 == 0) random.uintLessThan(usize, buffer.len) else 81920 + random.uintLessThan(usize, 2000)];
        fill(random, data, @intCast(i % 6));
        try expectSamePieces(random, data, ([_]usize{ 8, 700, 40000 })[i / 6 % 3]);
    }
}
