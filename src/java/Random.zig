const std = @import("std");
const builtin = @import("builtin");

const Math = @import("Math.zig");
const StrictMath = @import("StrictMath.zig");

const Random = @This();

const multiplier: i64 = 0x5DEECE66D;
const addend: i64 = 0xB;
const mask: i64 = (1 << 48) - 1;

seed: i64,
next_next_gaussian: f64 = 0,
have_next_next_gaussian: bool = false,

pub fn init(seed: i64) Random {
    return .{ .seed = (seed ^ multiplier) & mask };
}

// `new Random()`: a different sequence per instance. Java mixes in the nanosecond clock at each
// call; here the programs do it once, with `seedFromClock`, so that the tests stay repeatable.
pub fn initUnseeded() Random {
    return .init(@bitCast(unseeded_count.fetchAdd(1, .monotonic) *% 1181783497276652981));
}

pub fn seedFromClock(io: std.Io) void {
    const now: u96 = @bitCast(std.Io.Clock.real.now(io).nanoseconds);
    unseeded_count.store(@truncate(now), .monotonic);
    clock_seeded = true;
    Math.random_source = initUnseeded();
}

pub fn initUnseededOrZero() Random {
    return if (clock_seeded) initUnseeded() else .init(0);
}

var clock_seeded = false;

const Count = if (builtin.single_threaded) struct {
    raw: u64,

    fn init(value: u64) @This() {
        return .{ .raw = value };
    }
    pub fn store(self: *@This(), value: u64, comptime _: std.lang.AtomicOrder) void {
        self.raw = value;
    }
    pub fn fetchAdd(self: *@This(), value: u64, comptime _: std.lang.AtomicOrder) u64 {
        defer self.raw +%= value;
        return self.raw;
    }
} else if (@sizeOf(usize) >= 8) std.atomic.Value(u64) else struct {
    base: u64,
    added: std.atomic.Value(u32) = .init(0),

    fn init(value: u64) @This() {
        return .{ .base = value };
    }
    pub fn store(self: *@This(), value: u64, comptime order: std.lang.AtomicOrder) void {
        self.base = value;
        self.added.store(0, order);
    }
    pub fn fetchAdd(self: *@This(), value: u32, comptime order: std.lang.AtomicOrder) u64 {
        return self.base +% self.added.fetchAdd(value, order);
    }
};

pub var unseeded_count: Count = .init(1);

pub fn setSeed(self: *Random, seed: i64) void {
    self.seed = (seed ^ multiplier) & mask;
    self.have_next_next_gaussian = false;
}

pub inline fn next(self: *Random, bits: u6) i32 {
    self.seed = (self.seed *% multiplier +% addend) & mask;
    return @truncate(self.seed >> @intCast(48 - @as(u7, bits)));
}

pub fn nextInt(self: *Random) i32 {
    return self.next(32);
}

pub fn nextIntBound(self: *Random, bound: i32) i32 {
    std.debug.assert(bound > 0);
    if ((bound & -%bound) == bound) {
        return @intCast((@as(i64, bound) *% @as(i64, self.next(31))) >> 31);
    }
    while (true) {
        const bits = self.next(31);
        const val = @rem(bits, bound);
        if (bits -% val +% (bound - 1) >= 0) return val;
    }
}

pub fn nextLong(self: *Random) i64 {
    const hi: i64 = self.next(32);
    const lo: i64 = self.next(32);
    return (hi << 32) +% lo;
}

pub fn nextBoolean(self: *Random) bool {
    return self.next(1) != 0;
}

pub fn nextFloat(self: *Random) f32 {
    return @as(f32, @floatFromInt(self.next(24))) / @as(f32, 1 << 24);
}

pub fn nextDouble(self: *Random) f64 {
    const hi: i64 = self.next(26);
    const lo: i64 = self.next(27);
    return @as(f64, @floatFromInt((hi << 27) +% lo)) * (1.0 / @as(f64, @floatFromInt(@as(i64, 1) << 53)));
}

pub fn nextGaussian(self: *Random) f64 {
    if (self.have_next_next_gaussian) {
        self.have_next_next_gaussian = false;
        return self.next_next_gaussian;
    }
    var v1: f64 = undefined;
    var v2: f64 = undefined;
    var s: f64 = undefined;
    while (true) {
        v1 = 2 * self.nextDouble() - 1;
        v2 = 2 * self.nextDouble() - 1;
        s = v1 * v1 + v2 * v2;
        if (!(s >= 1 or s == 0)) break;
    }
    const mult = StrictMath.sqrt(-2 * StrictMath.log(s) / s);
    self.next_next_gaussian = v2 * mult;
    self.have_next_next_gaussian = true;
    return v1 * mult;
}

pub fn nextBytes(self: *Random, bytes: []i8) void {
    var i: usize = 0;
    while (i < bytes.len) {
        var rnd = self.nextInt();
        var n = @min(bytes.len - i, 4);
        while (n > 0) : (n -= 1) {
            bytes[i] = @truncate(rnd);
            rnd >>= 8;
            i += 1;
        }
    }
}
