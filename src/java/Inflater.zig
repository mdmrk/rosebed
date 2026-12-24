//! One call of `java.util.zip.Inflater.inflate` on a whole zlib stream. `std.compress.flate` differs
//! from zlib in what it delivers from a cut off stream and does not compare the checksum.

const std = @import("std");

pub const Error = error{DataFormat};

/// Fills `output` with what `input` inflates to and returns how much of it was written. A stream
/// that is cut off, asks for a dictionary or is longer than `output` is no error.
pub fn inflate(input: []const u8, output: []u8) Error!usize {
    var s: State = .{ .input = input, .output = output };
    s.run() catch |e| switch (e) {
        // Out of input or of room: zlib returns what it has.
        error.Stop => {},
        error.DataFormat => return error.DataFormat,
    };
    return s.len;
}

const Fail = error{ Stop, DataFormat };

const max_bits = 15;

const Huffman = struct {
    count: [max_bits + 1]u16 = @splat(0),
    symbol: [320]u16 = undefined,
    longest: u4 = 0,

    // zlib's inflate_table: which sets of code lengths it accepts.
    fn init(lengths: []const u8, code_lengths: bool) Error!Huffman {
        var h: Huffman = .{};
        for (lengths) |l| h.count[l] += 1;
        h.count[0] = 0;
        var left: i32 = 1;
        for (1..max_bits + 1) |l| {
            left = left * 2 - h.count[l];
            if (left < 0) return error.DataFormat;
            if (h.count[l] != 0) h.longest = @intCast(l);
        }
        if (h.longest != 0 and left > 0 and (code_lengths or h.longest != 1)) return error.DataFormat;
        var offset: [max_bits + 1]u16 = @splat(0);
        for (1..max_bits) |l| offset[l + 1] = offset[l] + h.count[l];
        for (lengths, 0..) |l, symbol| {
            if (l == 0) continue;
            h.symbol[offset[l]] = @intCast(symbol);
            offset[l] += 1;
        }
        return h;
    }
};

const State = struct {
    input: []const u8,
    output: []u8,
    pos: usize = 0,
    bit_buffer: u32 = 0,
    bit_count: u5 = 0,
    len: usize = 0,

    fn bits(s: *State, n: u5) Fail!u32 {
        while (s.bit_count < n) {
            if (s.pos == s.input.len) return error.Stop;
            s.bit_buffer |= @as(u32, s.input[s.pos]) << s.bit_count;
            s.pos += 1;
            s.bit_count += 8;
        }
        const value = s.bit_buffer & ((@as(u32, 1) << n) - 1);
        s.bit_buffer >>= n;
        s.bit_count -= n;
        return value;
    }

    // Drops the rest of the current byte.
    fn byteAlign(s: *State) void {
        s.bit_buffer >>= @intCast(s.bit_count % 8);
        s.bit_count -= s.bit_count % 8;
    }

    fn byte(s: *State) Fail!u32 {
        return s.bits(8);
    }

    fn decode(s: *State, h: *const Huffman) Fail!u16 {
        var code: i32 = 0;
        var first: i32 = 0;
        var index: i32 = 0;
        for (1..@as(usize, h.longest) + 1) |l| {
            code |= @intCast(try s.bits(1));
            const count: i32 = h.count[l];
            if (code - first < count) return h.symbol[@intCast(index + code - first)];
            index += count;
            first = (first + count) << 1;
            code <<= 1;
        }
        // zlib's table for no codes at all is one bit wide and invalid.
        if (h.longest == 0) _ = try s.bits(1);
        return error.DataFormat;
    }

    fn run(s: *State) Fail!void {
        const cmf = try s.byte();
        const flags = try s.byte();
        if ((cmf * 256 + flags) % 31 != 0) return error.DataFormat;
        if (cmf & 15 != 8 or cmf >> 4 > 7) return error.DataFormat;
        if (flags & 32 != 0) return;

        var last = false;
        while (!last) {
            last = try s.bits(1) != 0;
            switch (try s.bits(2)) {
                0 => try s.stored(),
                1 => try s.fixed(),
                2 => try s.dynamic(),
                else => return error.DataFormat,
            }
        }

        s.byteAlign();
        var check: u32 = 0;
        for (0..4) |_| check = (check << 8) | try s.byte();
        if (check != std.hash.Adler32.hash(s.output[0..s.len])) return error.DataFormat;
    }

    fn stored(s: *State) Fail!void {
        s.byteAlign();
        const size = try s.bits(16);
        const complement = try s.bits(16);
        if (size != complement ^ 0xffff) return error.DataFormat;
        const n = @min(size, s.input.len - s.pos, s.output.len - s.len);
        @memcpy(s.output[s.len..][0..n], s.input[s.pos..][0..n]);
        s.len += n;
        s.pos += n;
        if (n != size) return error.Stop;
    }

    fn fixed(s: *State) Fail!void {
        var lengths: [288]u8 = undefined;
        @memset(lengths[0..144], 8);
        @memset(lengths[144..256], 9);
        @memset(lengths[256..280], 7);
        @memset(lengths[280..], 8);
        const literals: Huffman = try .init(&lengths, false);
        const distances: Huffman = try .init(&@as([32]u8, @splat(5)), false);
        try s.codes(&literals, &distances);
    }

    fn dynamic(s: *State) Fail!void {
        const header = try s.bits(14);
        const literal_count = (header & 31) + 257;
        const distance_count = ((header >> 5) & 31) + 1;
        const code_count = (header >> 10) + 4;
        if (literal_count > 286 or distance_count > 30) return error.DataFormat;

        const order = [19]u8{ 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 };
        var code_lengths: [19]u8 = @splat(0);
        for (order[0..code_count]) |symbol| code_lengths[symbol] = @intCast(try s.bits(3));
        const lengths_code: Huffman = try .init(&code_lengths, true);

        var lengths: [320]u8 = @splat(0);
        const total = literal_count + distance_count;
        var have: u32 = 0;
        while (have < total) {
            // With no code at all zlib reads every length as zero, one bit each.
            const symbol: u16 = if (lengths_code.longest == 0) blk: {
                _ = try s.bits(1);
                break :blk 0;
            } else try s.decode(&lengths_code);
            if (symbol < 16) {
                lengths[have] = @intCast(symbol);
                have += 1;
                continue;
            }
            var value: u8 = 0;
            var repeat: u32 = 0;
            if (symbol == 16) {
                repeat = 3 + try s.bits(2);
                if (have == 0) return error.DataFormat;
                value = lengths[have - 1];
            } else if (symbol == 17) {
                repeat = 3 + try s.bits(3);
            } else {
                repeat = 11 + try s.bits(7);
            }
            if (have + repeat > total) return error.DataFormat;
            @memset(lengths[have..][0..repeat], value);
            have += repeat;
        }

        if (lengths[256] == 0) return error.DataFormat;
        const literals: Huffman = try .init(lengths[0..literal_count], false);
        const distances: Huffman = try .init(lengths[literal_count..total], false);
        try s.codes(&literals, &distances);
    }

    fn codes(s: *State, literals: *const Huffman, distances: *const Huffman) Fail!void {
        const length_base = [29]u16{ 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258 };
        const length_extra = [29]u5{ 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 };
        const distance_base = [30]u16{ 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577 };
        const distance_extra = [30]u5{ 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 };
        while (true) {
            const symbol = try s.decode(literals);
            if (symbol < 256) {
                if (s.len == s.output.len) return error.Stop;
                s.output[s.len] = @intCast(symbol);
                s.len += 1;
                continue;
            }
            if (symbol == 256) return;
            if (symbol > 285) return error.DataFormat;
            const length = length_base[symbol - 257] + try s.bits(length_extra[symbol - 257]);
            const code = try s.decode(distances);
            if (code > 29) return error.DataFormat;
            const distance = distance_base[code] + try s.bits(distance_extra[code]);
            if (s.len == s.output.len) return error.Stop;
            if (distance > s.len) return error.DataFormat;
            for (0..length) |_| {
                if (s.len == s.output.len) return error.Stop;
                s.output[s.len] = s.output[s.len - distance];
                s.len += 1;
            }
        }
    }
};

test "a stored block, its checksum and a cut off stream" {
    const stream = [_]u8{ 0x78, 0x01, 0x01, 0x03, 0x00, 0xfc, 0xff, 'a', 'b', 'c', 0x02, 0x4d, 0x01, 0x27 };
    var out: [8]u8 = undefined;
    try std.testing.expectEqual(@as(usize, 3), try inflate(&stream, &out));
    try std.testing.expectEqualStrings("abc", out[0..3]);
    try std.testing.expectEqual(@as(usize, 2), try inflate(stream[0..9], &out));
    var bad = stream;
    bad[13] = 0;
    try std.testing.expectError(error.DataFormat, inflate(&bad, &out));
}
