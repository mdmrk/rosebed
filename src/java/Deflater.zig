//! One call of `java.util.zip.Deflater.deflate` on a whole input, at the default level. It gives the
//! very bytes of zlib's `deflate` (level 6), which `std.compress.flate` does not: where a stream that
//! does not fit is cut off depends on them. After zlib 1.3.2 by Jean-loup Gailly and Mark Adler
//! (zlib licence); `test/parity/zlib.zig` compares it with the original.

const std = @import("std");

/// Writes to `output` the zlib stream of `input` and returns how much of it there is. What does not
/// fit is lost.
pub fn deflate(gpa: std.mem.Allocator, input: []const u8, output: []u8) std.mem.Allocator.Error!usize {
    const s = try gpa.create(State);
    defer gpa.destroy(s);
    s.* = .{ .input = input, .output = output };
    s.byte(0x78);
    s.byte(0x9c);
    s.compress();
    const check = std.hash.Adler32.hash(input);
    var shift: u5 = 24;
    while (true) : (shift -= 8) {
        s.byte(@truncate(check >> shift));
        if (shift == 0) break;
    }
    return s.len;
}

const min_match = 3;
const max_match = 258;
const min_lookahead = max_match + min_match + 1;
const window_half = 1 << 15;
const max_distance = window_half - min_lookahead;
/// A match of three bytes is not worth it from further away.
const too_far = 4096;
const hash_size = 1 << 15;
const max_symbols = (1 << 14) - 1;

// Level 6 of zlib's configuration table.
const good_match = 8;
const max_lazy = 16;
const nice_match = 128;
const max_chain = 128;

const literal_codes = 286;
const distance_codes = 30;
const length_codes = 19;
const heap_size = 2 * literal_codes + 1;
const max_bits = 15;
const end_block = 256;

/// What a node of a tree holds changes on the way, as in zlib.
const Node = struct {
    /// Its frequency, then its code.
    value: u16 = 0,
    /// Its father, then the length of its code.
    len: u16 = 0,
};

const Symbol = struct {
    /// 0 for a literal.
    distance: u16,
    /// The literal, or the length of the match less 3.
    value: u8,
};

const Kind = enum {
    literals,
    distances,
    lengths,

    fn extraBits(kind: Kind, code: usize) u4 {
        return switch (kind) {
            .literals => if (code < 265 or code == 285) 0 else @intCast((code - 257) / 4 - 1),
            .distances => if (code < 4) 0 else @intCast(code / 2 - 1),
            .lengths => switch (code) {
                16 => 2,
                17 => 3,
                18 => 7,
                else => 0,
            },
        };
    }
};

const Tree = struct {
    kind: Kind,
    nodes: []Node,
    fixed: ?[]const Node,
    codes: u16,
    max_len: u16,
    max_code: usize = 0,
};

const fixed_literals: [288]Node = blk: {
    @setEvalBranchQuota(20000);
    var nodes: [288]Node = @splat(.{ .len = 8 });
    for (nodes[144..256]) |*n| n.len = 9;
    for (nodes[256..280]) |*n| n.len = 7;
    var count: [max_bits + 1]u16 = @splat(0);
    for (nodes) |n| count[n.len] += 1;
    assignCodes(&nodes, &count);
    break :blk nodes;
};

const fixed_distances: [distance_codes]Node = blk: {
    var nodes: [distance_codes]Node = undefined;
    for (&nodes, 0..) |*n, i| n.* = .{ .value = reverse(@intCast(i), 5), .len = 5 };
    break :blk nodes;
};

fn reverse(code: u16, len: u16) u16 {
    return @bitReverse(code) >> @intCast(16 - len);
}

// zlib's gen_codes.
fn assignCodes(nodes: []Node, count: *const [max_bits + 1]u16) void {
    var next: [max_bits + 1]u16 = @splat(0);
    var code: u16 = 0;
    for (1..max_bits + 1) |bits| {
        code = (code +% count[bits - 1]) << 1;
        next[bits] = code;
    }
    for (nodes) |*n| {
        if (n.len == 0) continue;
        n.value = reverse(next[n.len], n.len);
        next[n.len] +%= 1;
    }
}

/// The code of the length of a match less 3.
fn lengthCode(value: u8) u16 {
    if (value == 255) return 285;
    if (value < 8) return 257 + @as(u16, value);
    const n: u3 = std.math.log2_int(u8, value);
    return 257 + 4 * (@as(u16, n) - 1) + ((value >> (n - 2)) & 3);
}

/// The code of a distance less 1.
fn distanceCode(distance: u16) u16 {
    if (distance < 4) return distance;
    const n: u4 = std.math.log2_int(u16, distance);
    return 2 * @as(u16, n) + ((distance >> (n - 1)) & 1);
}

const State = struct {
    input: []const u8,
    output: []u8,
    len: usize = 0,
    bit_buffer: u32 = 0,
    bit_count: u5 = 0,

    window: [2 * window_half]u8 = @splat(0),
    // Places in the window; 0 is none, so nothing matches the first byte of it.
    head: [hash_size]u16 = @splat(0),
    prev: [window_half]u16 = @splat(0),
    start: usize = 0,
    lookahead: usize = 0,
    // Below zero once the window has moved past it.
    block_start: isize = 0,

    symbols: [max_symbols]Symbol = undefined,
    symbol_count: usize = 0,
    literals: [heap_size]Node = @splat(.{}),
    distances: [2 * distance_codes + 1]Node = @splat(.{}),
    lengths: [2 * length_codes + 1]Node = @splat(.{}),
    heap: [heap_size]u16 = undefined,
    heap_len: usize = 0,
    heap_max: usize = 0,
    depth: [heap_size]u8 = undefined,
    // The bits of the block with trees of its own and with the fixed ones.
    own_bits: u32 = 0,
    fixed_bits: u32 = 0,

    fn byte(s: *State, value: u8) void {
        if (s.len == s.output.len) return;
        s.output[s.len] = value;
        s.len += 1;
    }

    fn send(s: *State, value: u32, count: u5) void {
        s.bit_buffer |= value << s.bit_count;
        s.bit_count += count;
        while (s.bit_count >= 8) {
            s.byte(@truncate(s.bit_buffer));
            s.bit_buffer >>= 8;
            s.bit_count -= 8;
        }
    }

    fn sendCode(s: *State, nodes: []const Node, code: usize) void {
        s.send(nodes[code].value, @intCast(nodes[code].len));
    }

    fn byteAlign(s: *State) void {
        if (s.bit_count > 0) s.byte(@truncate(s.bit_buffer));
        s.bit_buffer = 0;
        s.bit_count = 0;
    }

    fn fillWindow(s: *State) void {
        while (true) {
            if (s.start >= window_half + max_distance) {
                @memcpy(s.window[0..window_half], s.window[window_half..]);
                s.start -= window_half;
                s.block_start -= window_half;
                for (&s.head) |*p| p.* -|= window_half;
                for (&s.prev) |*p| p.* -|= window_half;
            }
            if (s.input.len == 0) return;
            const to = s.window[s.start + s.lookahead ..];
            const n = @min(to.len, s.input.len);
            @memcpy(to[0..n], s.input[0..n]);
            s.input = s.input[n..];
            s.lookahead += n;
            if (s.lookahead >= min_lookahead) return;
        }
    }

    /// Notes the three bytes at `at` and returns where they, or others with their hash, last were.
    fn insert(s: *State, at: usize) u16 {
        const w = s.window[at..][0..3];
        const hash = ((@as(usize, w[0]) << 10) ^ (@as(usize, w[1]) << 5) ^ w[2]) % hash_size;
        const last = s.head[hash];
        s.prev[at % window_half] = last;
        s.head[hash] = @intCast(at);
        return last;
    }

    const Match = struct { start: usize, len: usize };

    /// The longest match along the chain from `first` that is longer than `best.len`, or `best`.
    fn longestMatch(s: *State, first: u16, best: Match) Match {
        var found = best;
        var chain: u32 = if (best.len >= good_match) max_chain / 4 else max_chain;
        const limit = s.start -| max_distance;
        const nice = @min(nice_match, s.lookahead);
        const scan = s.window[s.start..][0..max_match];
        var at: usize = first;
        while (true) {
            const match = s.window[at..][0..max_match];
            if (match[found.len] == scan[found.len] and match[found.len - 1] == scan[found.len - 1]) {
                const len = std.mem.indexOfDiff(u8, match, scan) orelse max_match;
                if (len > found.len) {
                    found = .{ .start = at, .len = len };
                    if (len >= nice) break;
                }
            }
            at = s.prev[at % window_half];
            chain -= 1;
            if (at <= limit or chain == 0) break;
        }
        found.len = @min(found.len, s.lookahead);
        return found;
    }

    // zlib's deflate_slow: a match only counts if there is no better one at the next byte.
    fn compress(s: *State) void {
        var match: Match = .{ .start = 0, .len = min_match - 1 };
        var pending = false;
        while (true) {
            if (s.lookahead < min_lookahead) {
                const before = s.start;
                s.fillWindow();
                // Where the last match was moves with the window, maybe to one byte before it.
                match.start -%= before - s.start;
                if (s.lookahead == 0) break;
            }
            const last = if (s.lookahead >= min_match) s.insert(s.start) else 0;
            const previous = match;
            match.len = min_match - 1;
            if (last != 0 and previous.len < max_lazy and s.start - last <= max_distance) {
                match = s.longestMatch(last, previous);
                if (match.len == min_match and s.start -% match.start > too_far) match.len = min_match - 1;
            }
            if (previous.len >= min_match and match.len <= previous.len) {
                const max_insert = s.start + s.lookahead - min_match;
                const full = s.tally(@intCast(s.start -% 1 -% previous.start), @intCast(previous.len - min_match));
                s.lookahead -= previous.len - 1;
                for (0..previous.len - 2) |_| {
                    s.start += 1;
                    if (s.start <= max_insert) _ = s.insert(s.start);
                }
                s.start += 1;
                pending = false;
                match.len = min_match - 1;
                if (full) s.flushBlock(false);
                continue;
            }
            if (pending and s.tally(0, s.window[s.start - 1])) s.flushBlock(false);
            pending = true;
            s.start += 1;
            s.lookahead -= 1;
        }
        if (pending) _ = s.tally(0, s.window[s.start - 1]);
        s.flushBlock(true);
    }

    /// Notes a literal, or a match if there is a distance. True when the block is full.
    fn tally(s: *State, distance: u16, value: u8) bool {
        s.symbols[s.symbol_count] = .{ .distance = distance, .value = value };
        s.symbol_count += 1;
        if (distance == 0) {
            s.literals[value].value += 1;
        } else {
            s.literals[lengthCode(value)].value += 1;
            s.distances[distanceCode(distance - 1)].value += 1;
        }
        return s.symbol_count == max_symbols;
    }

    fn flushBlock(s: *State, last: bool) void {
        const stored_len: usize = @intCast(@as(isize, @intCast(s.start)) - s.block_start);
        s.own_bits = 0;
        s.fixed_bits = 0;
        s.literals[end_block].value = 1;

        var literals: Tree = .{ .kind = .literals, .nodes = &s.literals, .fixed = &fixed_literals, .codes = literal_codes, .max_len = max_bits };
        var distances: Tree = .{ .kind = .distances, .nodes = &s.distances, .fixed = &fixed_distances, .codes = distance_codes, .max_len = max_bits };
        var lengths: Tree = .{ .kind = .lengths, .nodes = &s.lengths, .fixed = null, .codes = length_codes, .max_len = 7 };
        s.build(&literals);
        s.build(&distances);
        s.codeLengths(literals, false);
        s.codeLengths(distances, false);
        s.build(&lengths);
        const order = [length_codes]u8{ 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 };
        var length_count: usize = length_codes;
        while (length_count > 4 and s.lengths[order[length_count - 1]].len == 0) length_count -= 1;
        s.own_bits +%= @intCast(3 * length_count + 5 + 5 + 4);

        const fixed_bytes = (s.fixed_bits + 3 + 7) >> 3;
        const best = @min((s.own_bits + 3 + 7) >> 3, fixed_bytes);
        const final = @intFromBool(last);
        if (stored_len + 4 <= best and s.block_start >= 0) {
            s.send(final, 3);
            s.byteAlign();
            const size: u16 = @intCast(stored_len);
            for ([_]u16{ size, ~size }) |v| s.send(v, 16);
            for (s.window[@intCast(s.block_start)..][0..stored_len]) |b| s.byte(b);
        } else if (best == fixed_bytes) {
            s.send(2 + @as(u32, final), 3);
            s.sendSymbols(&fixed_literals, &fixed_distances);
        } else {
            s.send(4 + @as(u32, final), 3);
            s.send(@intCast(literals.max_code + 1 - 257), 5);
            s.send(@intCast(distances.max_code), 5);
            s.send(@intCast(length_count - 4), 4);
            for (order[0..length_count]) |code| s.send(s.lengths[code].len, 3);
            s.codeLengths(literals, true);
            s.codeLengths(distances, true);
            s.sendSymbols(&s.literals, &s.distances);
        }
        if (last) s.byteAlign();

        for (s.literals[0..literal_codes]) |*n| n.value = 0;
        for (s.distances[0..distance_codes]) |*n| n.value = 0;
        for (s.lengths[0..length_codes]) |*n| n.value = 0;
        s.symbol_count = 0;
        s.block_start = @intCast(s.start);
    }

    fn sendSymbols(s: *State, literals: []const Node, distances: []const Node) void {
        for (s.symbols[0..s.symbol_count]) |symbol| {
            if (symbol.distance == 0) {
                s.sendCode(literals, symbol.value);
                continue;
            }
            const length_code = lengthCode(symbol.value);
            s.sendCode(literals, length_code);
            const length_extra = Kind.literals.extraBits(length_code);
            s.send(symbol.value & ((@as(u32, 1) << length_extra) - 1), length_extra);
            const distance = symbol.distance - 1;
            const distance_code = distanceCode(distance);
            s.sendCode(distances, distance_code);
            const distance_extra = Kind.distances.extraBits(distance_code);
            s.send(distance & ((@as(u32, 1) << distance_extra) - 1), distance_extra);
        }
        s.sendCode(literals, end_block);
    }

    // zlib's scan_tree and send_tree: counts the codes that tell the lengths of a tree, or sends them.
    fn codeLengths(s: *State, tree: Tree, sending: bool) void {
        const nodes = tree.nodes;
        nodes[tree.max_code + 1].len = 0xffff;
        var previous: u16 = 0xffff;
        var count: u16 = 0;
        var max: u16 = if (nodes[0].len == 0) 138 else 7;
        var min: u16 = if (nodes[0].len == 0) 3 else 4;
        for (0..tree.max_code + 1) |n| {
            const len = nodes[n].len;
            const next = nodes[n + 1].len;
            count += 1;
            if (count < max and len == next) continue;
            if (count < min) {
                for (0..count) |_| s.lengthSymbol(sending, len, 0);
            } else if (len != 0) {
                if (len != previous) {
                    s.lengthSymbol(sending, len, 0);
                    count -= 1;
                }
                s.lengthSymbol(sending, 16, count -% 3);
            } else if (count <= 10) {
                s.lengthSymbol(sending, 17, count - 3);
            } else {
                s.lengthSymbol(sending, 18, count - 11);
            }
            count = 0;
            previous = len;
            max = if (next == 0) 138 else if (len == next) 6 else 7;
            min = if (next == 0 or len == next) 3 else 4;
        }
    }

    fn lengthSymbol(s: *State, sending: bool, code: u16, extra: u16) void {
        if (!sending) {
            s.lengths[code].value += 1;
            return;
        }
        s.sendCode(&s.lengths, code);
        s.send(extra, Kind.lengths.extraBits(code));
    }

    fn smaller(s: *State, nodes: []const Node, n: u16, m: u16) bool {
        if (nodes[n].value != nodes[m].value) return nodes[n].value < nodes[m].value;
        return s.depth[n] <= s.depth[m];
    }

    fn siftDown(s: *State, nodes: []const Node, from: usize) void {
        const v = s.heap[from];
        var k = from;
        var j = 2 * k;
        while (j <= s.heap_len) : (j *= 2) {
            if (j < s.heap_len and s.smaller(nodes, s.heap[j + 1], s.heap[j])) j += 1;
            if (s.smaller(nodes, v, s.heap[j])) break;
            s.heap[k] = s.heap[j];
            k = j;
        }
        s.heap[k] = v;
    }

    // zlib's build_tree: from the frequencies to the codes.
    fn build(s: *State, tree: *Tree) void {
        const nodes = tree.nodes;
        s.heap_len = 0;
        s.heap_max = heap_size;
        var max_code: ?u16 = null;
        for (0..tree.codes) |n| {
            if (nodes[n].value == 0) {
                nodes[n].len = 0;
                continue;
            }
            s.heap_len += 1;
            s.heap[s.heap_len] = @intCast(n);
            s.depth[n] = 0;
            max_code = @intCast(n);
        }
        // There are always two codes at least.
        while (s.heap_len < 2) {
            var node: u16 = 0;
            if (max_code == null or max_code.? < 2) {
                node = if (max_code) |m| m + 1 else 0;
                max_code = node;
            }
            s.heap_len += 1;
            s.heap[s.heap_len] = node;
            nodes[node].value = 1;
            s.depth[node] = 0;
            s.own_bits -%= 1;
            if (tree.fixed) |fixed| s.fixed_bits -%= fixed[node].len;
        }
        tree.max_code = max_code.?;

        var k = s.heap_len / 2;
        while (k >= 1) : (k -= 1) s.siftDown(nodes, k);
        var node = tree.codes;
        while (true) {
            const n = s.heap[1];
            s.heap[1] = s.heap[s.heap_len];
            s.heap_len -= 1;
            s.siftDown(nodes, 1);
            const m = s.heap[1];
            s.heap[s.heap_max - 1] = n;
            s.heap[s.heap_max - 2] = m;
            s.heap_max -= 2;
            nodes[node].value = nodes[n].value + nodes[m].value;
            s.depth[node] = @max(s.depth[n], s.depth[m]) + 1;
            nodes[n].len = node;
            nodes[m].len = node;
            s.heap[1] = node;
            node += 1;
            s.siftDown(nodes, 1);
            if (s.heap_len < 2) break;
        }
        s.heap_max -= 1;
        s.heap[s.heap_max] = s.heap[1];

        const count = s.measure(tree.*);
        assignCodes(nodes[0 .. tree.max_code + 1], &count);
    }

    // zlib's gen_bitlen: the length of each code, none longer than the tree allows.
    fn measure(s: *State, tree: Tree) [max_bits + 1]u16 {
        const nodes = tree.nodes;
        var count: [max_bits + 1]u16 = @splat(0);
        var overflow: i32 = 0;
        nodes[s.heap[s.heap_max]].len = 0;
        for (s.heap[s.heap_max + 1 ..]) |n| {
            var bits = nodes[nodes[n].len].len + 1;
            if (bits > tree.max_len) {
                bits = tree.max_len;
                overflow += 1;
            }
            nodes[n].len = bits;
            if (n > tree.max_code) continue;
            count[bits] += 1;
            const extra: u32 = tree.kind.extraBits(n);
            s.own_bits +%= @as(u32, nodes[n].value) * (bits + extra);
            if (tree.fixed) |fixed| s.fixed_bits +%= @as(u32, nodes[n].value) * (fixed[n].len + extra);
        }
        if (overflow == 0) return count;

        while (overflow > 0) : (overflow -= 2) {
            var bits = tree.max_len - 1;
            while (count[bits] == 0) bits -= 1;
            count[bits] -= 1;
            count[bits + 1] += 2;
            count[tree.max_len] -= 1;
        }
        var h: usize = heap_size;
        var bits = tree.max_len;
        while (bits != 0) : (bits -= 1) {
            var left = count[bits];
            while (left != 0) {
                h -= 1;
                const m = s.heap[h];
                if (m > tree.max_code) continue;
                s.own_bits +%= (@as(u32, bits) -% nodes[m].len) *% nodes[m].value;
                nodes[m].len = bits;
                left -= 1;
            }
        }
        return count;
    }
};

test "a short input in a fixed block, whole and cut off" {
    const stream = [_]u8{ 0x78, 0x9c, 0x4b, 0x4c, 0x4a, 0x06, 0x00, 0x02, 0x4d, 0x01, 0x27 };
    var out: [16]u8 = undefined;
    const len = try deflate(std.testing.allocator, "abc", &out);
    try std.testing.expectEqualSlices(u8, &stream, out[0..len]);
    try std.testing.expectEqual(@as(usize, 4), try deflate(std.testing.allocator, "abc", out[0..4]));
}
