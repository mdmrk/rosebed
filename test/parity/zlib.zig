//! `java.Deflater` against zlib's own C code: Java's `Deflater` is no more than a call to it. No fixture,
//! because the Java of a machine takes the zlib of its system, which may be another (zlib-ng).

const std = @import("std");

const java = @import("java");

extern fn compress2(dest: [*]u8, dest_len: *c_ulong, source: [*]const u8, source_len: c_ulong, level: c_int) c_int;

const gpa = std.testing.allocator;

fn expectSame(input: []const u8) !void {
    const room = input.len + input.len / 100 + 100;
    const expected = try gpa.alloc(u8, room);
    defer gpa.free(expected);
    var len: c_ulong = room;
    try std.testing.expectEqual(0, compress2(expected.ptr, &len, input.ptr, input.len, -1));

    const actual = try gpa.alloc(u8, room);
    defer gpa.free(actual);
    const n = try java.Deflater.deflate(gpa, input, actual);
    if (!std.mem.eql(u8, expected[0..len], actual[0..n])) {
        std.debug.print("{d} bytes: zlib gives {d}, java.Deflater {d}\n", .{ input.len, len, n });
        return error.TestExpectedEqual;
    }
}

/// Bytes such as those of a chunk, and others that lead to each kind of block.
fn fill(random: std.Random, data: []u8, kind: u32) void {
    switch (kind) {
        // Noise, in a few values or in all.
        0 => for (data) |*b| {
            b.* = random.int(u8);
        },
        1 => {
            const values = random.intRangeAtMost(u8, 1, 40);
            for (data) |*b| b.* = random.uintLessThan(u8, values);
        },
        // Runs, and copies of what came before from any distance.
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
        // The same again at about the longest distance that a match may have.
        4 => {
            const period = 32506 - 4 + random.uintLessThan(usize, 9);
            for (data, 0..) |*b, i| b.* = if (i < period) random.int(u8) else data[i - period];
        },
        // Frequencies so uneven that the codes would be too long.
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

    // Small regions, where the stream is cut off.
    for (0..20000) |i| {
        const data = buffer[0 .. i % 400];
        fill(random, data, random.uintLessThan(u32, 6));
        try expectSame(data);
    }
    // Up to a whole chunk (81920 bytes), and past where the window moves for the first time.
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
