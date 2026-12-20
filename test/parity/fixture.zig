//! Reader for parity fixtures produced by ../oracle/fixture.sh (format: oracle/src/oracle/Out.java).
//!
//!   var cov: fixture.Coverage = .{};
//!   defer cov.deinit(gpa);
//!   var it = fixture.iter(@embedFile("fixtures/MathHelper.tsv"));
//!   while (it.next()) |r| {
//!       try cov.handled(gpa, &r);
//!       if (r.is("sin")) try r.expect(f32, 0, MathHelper.sin(r.arg(f32, 0)))
//!       else ... else try cov.skip(gpa, &r);
//!   }
//!   try cov.finish(); // every method in the fixture must be checked
//!
//! Comparisons are bitwise (0.0 != -0.0); any NaN equals any NaN.
const std = @import("std");

pub const max_tokens = 24;

pub const Record = struct {
    line: u32,
    method: []const u8,
    args: [max_tokens][]const u8 = undefined,
    n_args: usize = 0,
    rets: [max_tokens][]const u8 = undefined,
    n_rets: usize = 0,

    pub fn is(r: *const Record, method: []const u8) bool {
        return std.mem.eql(u8, r.method, method);
    }

    pub fn arg(r: *const Record, comptime T: type, i: usize) T {
        std.debug.assert(i < r.n_args);
        return parse(T, r.args[i]);
    }

    pub fn ret(r: *const Record, comptime T: type, i: usize) T {
        std.debug.assert(i < r.n_rets);
        return parse(T, r.rets[i]);
    }

    /// Checks result `i` against `actual`; on mismatch prints the fixture line.
    pub fn expect(r: *const Record, comptime T: type, i: usize, actual: T) !void {
        const expected = r.ret(T, i);
        if (same(T, expected, actual)) return;
        std.debug.print("parity mismatch at fixture line {d}: {s}(", .{ r.line, r.method });
        for (r.args[0..r.n_args], 0..) |a, k| std.debug.print("{s}{s}", .{ if (k > 0) ", " else "", a });
        std.debug.print(") result {d}: java={any} zig={any}\n", .{ i, expected, actual });
        return error.ParityMismatch;
    }

    /// For results written with Out.hd (SHA-1 of little-endian f64 bits).
    pub fn expectHashDoubles(r: *const Record, i: usize, actual: []const f64) !void {
        var h = std.crypto.hash.Sha1.init(.{});
        for (actual) |x| h.update(std.mem.asBytes(&std.mem.nativeToLittle(u64, @bitCast(x))));
        try r.expectDigest(i, &h);
    }

    /// For results written with Out.hb (SHA-1 of bytes).
    pub fn expectHashBytes(r: *const Record, i: usize, actual: []const u8) !void {
        var h = std.crypto.hash.Sha1.init(.{});
        h.update(actual);
        try r.expectDigest(i, &h);
    }

    fn expectDigest(r: *const Record, i: usize, h: *std.crypto.hash.Sha1) !void {
        var digest: [20]u8 = undefined;
        h.final(&digest);
        var hex: [40]u8 = undefined;
        _ = std.fmt.bufPrint(&hex, "{x}", .{digest}) catch unreachable;
        const tok = r.rets[i];
        std.debug.assert(std.mem.startsWith(u8, tok, "h:"));
        if (std.mem.eql(u8, tok[2..], &hex)) return;
        std.debug.print("parity mismatch at fixture line {d}: {s} result {d}: hash java={s} zig={s}\n", .{ r.line, r.method, i, tok[2..], &hex });
        return error.ParityMismatch;
    }
};

fn same(comptime T: type, a: T, b: T) bool {
    switch (@typeInfo(T)) {
        .float => {
            if (std.math.isNan(a) and std.math.isNan(b)) return true;
            const U = @Int(.unsigned, @bitSizeOf(T));
            return @as(U, @bitCast(a)) == @as(U, @bitCast(b));
        },
        .pointer => return std.mem.eql(std.meta.Child(T), a, b),
        else => return a == b,
    }
}

pub fn parse(comptime T: type, tok: []const u8) T {
    std.debug.assert(tok.len >= 2 and tok[1] == ':');
    const v = tok[2..];
    return switch (T) {
        i32 => std.fmt.parseInt(i32, v, 10) catch unreachable,
        i64 => std.fmt.parseInt(i64, v, 10) catch unreachable,
        u16 => std.fmt.parseInt(u16, v, 10) catch unreachable,
        bool => v[0] == '1',
        f32 => @bitCast(std.fmt.parseInt(u32, v, 16) catch unreachable),
        f64 => @bitCast(std.fmt.parseInt(u64, v, 16) catch unreachable),
        []const u8 => v, // escapes (\t \n \\) are left as written
        else => @compileError("fixture.parse: unsupported type " ++ @typeName(T)),
    };
}

/// Parses an array token (ai:/al:/af:/ad:/ab:) into `buf`; returns the filled slice.
pub fn parseArray(comptime T: type, tok: []const u8, buf: []T) []T {
    var n: usize = 0;
    var it = std.mem.splitScalar(u8, tok[3..], ',');
    while (it.next()) |x| : (n += 1) {
        if (x.len == 0) break;
        buf[n] = switch (T) {
            i32 => std.fmt.parseInt(i32, x, 10) catch unreachable,
            i64 => std.fmt.parseInt(i64, x, 10) catch unreachable,
            i8 => std.fmt.parseInt(i8, x, 10) catch unreachable,
            f32 => @bitCast(std.fmt.parseInt(u32, x, 16) catch unreachable),
            f64 => @bitCast(std.fmt.parseInt(u64, x, 16) catch unreachable),
            else => @compileError("fixture.parseArray: unsupported type"),
        };
    }
    return buf[0..n];
}

pub const Iterator = struct {
    lines: std.mem.SplitIterator(u8, .scalar),
    line_no: u32 = 0,

    pub fn next(it: *Iterator) ?Record {
        while (it.lines.next()) |raw| {
            it.line_no += 1;
            if (raw.len == 0 or raw[0] == '#') continue;
            var toks = std.mem.splitScalar(u8, raw, '\t');
            var r: Record = .{ .line = it.line_no, .method = toks.next().? };
            var in_rets = false;
            while (toks.next()) |t| {
                if (std.mem.eql(u8, t, "=>")) {
                    in_rets = true;
                } else if (in_rets) {
                    r.rets[r.n_rets] = t;
                    r.n_rets += 1;
                } else {
                    r.args[r.n_args] = t;
                    r.n_args += 1;
                }
            }
            return r;
        }
        return null;
    }
};

pub fn iter(text: []const u8) Iterator {
    return .{ .lines = std.mem.splitScalar(u8, text, '\n') };
}

/// Fails the test if a fixture method was never handled (catches typos and new generator output).
pub const Coverage = struct {
    seen: std.StringHashMapUnmanaged(void) = .empty,
    unhandled: std.StringHashMapUnmanaged(u32) = .empty,

    pub fn handled(c: *Coverage, gpa: std.mem.Allocator, r: *const Record) !void {
        try c.seen.put(gpa, r.method, {});
    }
    pub fn skip(c: *Coverage, gpa: std.mem.Allocator, r: *const Record) !void {
        const gop = try c.unhandled.getOrPut(gpa, r.method);
        if (!gop.found_existing) gop.value_ptr.* = r.line;
    }
    pub fn deinit(c: *Coverage, gpa: std.mem.Allocator) void {
        c.seen.deinit(gpa);
        c.unhandled.deinit(gpa);
    }
    pub fn finish(c: *Coverage) !void {
        var it = c.unhandled.iterator();
        var bad = false;
        while (it.next()) |e| {
            if (c.seen.contains(e.key_ptr.*)) continue;
            std.debug.print("fixture method {s} (first at line {d}) is not checked by the parity test\n", .{ e.key_ptr.*, e.value_ptr.* });
            bad = true;
        }
        if (bad) return error.UncheckedFixtureMethod;
    }
};
