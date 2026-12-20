const std = @import("std");

pub const Utf16Iterator = struct {
    bytes: []const u8,
    i: usize = 0,
    pending_low: ?u16 = null,

    pub fn next(it: *Utf16Iterator) ?u16 {
        if (it.pending_low) |low| {
            it.pending_low = null;
            return low;
        }
        if (it.i >= it.bytes.len) return null;
        const len = std.unicode.utf8ByteSequenceLength(it.bytes[it.i]) catch {
            it.i += 1;
            return 0xFFFD;
        };
        if (it.i + len > it.bytes.len) {
            it.i = it.bytes.len;
            return 0xFFFD;
        }
        const cp = std.unicode.utf8Decode(it.bytes[it.i..][0..len]) catch {
            it.i += 1;
            return 0xFFFD;
        };
        it.i += len;
        if (cp < 0x10000) return @intCast(cp);
        const v = cp - 0x10000;
        it.pending_low = @intCast(0xDC00 + (v & 0x3FF));
        return @intCast(0xD800 + (v >> 10));
    }
};

pub fn hashCode(s: []const u8) i32 {
    var h: i32 = 0;
    var it: Utf16Iterator = .{ .bytes = s };
    while (it.next()) |c| h = 31 *% h +% @as(i32, c);
    return h;
}

pub fn length(s: []const u8) i32 {
    var n: i32 = 0;
    var it: Utf16Iterator = .{ .bytes = s };
    while (it.next()) |_| n += 1;
    return n;
}

pub const WriteUtfError = std.Io.Writer.Error || error{UTFDataFormat};
pub const ReadUtfError = std.mem.Allocator.Error || std.Io.Reader.Error || error{UTFDataFormat};

pub fn writeUTF(w: *std.Io.Writer, s: []const u8) WriteUtfError!void {
    var utflen: usize = 0;
    var it: Utf16Iterator = .{ .bytes = s };
    while (it.next()) |c| utflen += if (c >= 1 and c <= 0x7F) 1 else if (c > 0x7FF) 3 else 2;
    if (utflen > 65535) return error.UTFDataFormat;
    try w.writeInt(u16, @intCast(utflen), .big);
    it = .{ .bytes = s };
    while (it.next()) |c| {
        if (c >= 1 and c <= 0x7F) {
            try w.writeByte(@intCast(c));
        } else if (c > 0x7FF) {
            try w.writeByte(@intCast(0xE0 | (c >> 12)));
            try w.writeByte(@intCast(0x80 | ((c >> 6) & 0x3F)));
            try w.writeByte(@intCast(0x80 | (c & 0x3F)));
        } else {
            try w.writeByte(@intCast(0xC0 | (c >> 6)));
            try w.writeByte(@intCast(0x80 | (c & 0x3F)));
        }
    }
}

pub fn readUTF(gpa: std.mem.Allocator, r: *std.Io.Reader) ReadUtfError![]u8 {
    const utflen = try r.takeInt(u16, .big);
    const bytes = try gpa.alloc(u8, utflen);
    defer gpa.free(bytes);
    try r.readSliceAll(bytes);
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(gpa);
    var pending_high: ?u16 = null;
    var count: usize = 0;
    while (count < utflen) {
        const c: u16 = bytes[count];
        var unit: u16 = undefined;
        switch (c >> 4) {
            0...7 => {
                count += 1;
                unit = c;
            },
            12, 13 => {
                count += 2;
                if (count > utflen) return error.UTFDataFormat;
                const c2: u16 = bytes[count - 1];
                if ((c2 & 0xC0) != 0x80) return error.UTFDataFormat;
                unit = ((c & 0x1F) << 6) | (c2 & 0x3F);
            },
            14 => {
                count += 3;
                if (count > utflen) return error.UTFDataFormat;
                const c2: u16 = bytes[count - 2];
                const c3: u16 = bytes[count - 1];
                if ((c2 & 0xC0) != 0x80 or (c3 & 0xC0) != 0x80) return error.UTFDataFormat;
                unit = ((c & 0x0F) << 12) | ((c2 & 0x3F) << 6) | (c3 & 0x3F);
            },
            else => return error.UTFDataFormat,
        }
        if (pending_high) |high| {
            pending_high = null;
            if (std.unicode.utf16IsLowSurrogate(unit)) {
                try appendCodepoint(gpa, &out, 0x10000 + ((@as(u21, high) - 0xD800) << 10) + (unit - 0xDC00));
                continue;
            }
            try appendCodepoint(gpa, &out, high);
        }
        if (std.unicode.utf16IsHighSurrogate(unit)) {
            pending_high = unit;
        } else {
            try appendCodepoint(gpa, &out, unit);
        }
    }
    if (pending_high) |high| try appendCodepoint(gpa, &out, high);
    return out.toOwnedSlice(gpa);
}

// Lone surrogates are kept as WTF-8 so no char is lost on the way in.
fn appendCodepoint(gpa: std.mem.Allocator, text: *std.ArrayList(u8), cp: u21) !void {
    var buf: [4]u8 = undefined;
    const n: usize = if (cp < 0x80) 1 else if (cp < 0x800) 2 else if (cp < 0x10000) 3 else 4;
    switch (n) {
        1 => buf[0] = @intCast(cp),
        2 => {
            buf[0] = @intCast(0xC0 | (cp >> 6));
            buf[1] = @intCast(0x80 | (cp & 0x3F));
        },
        3 => {
            buf[0] = @intCast(0xE0 | (cp >> 12));
            buf[1] = @intCast(0x80 | ((cp >> 6) & 0x3F));
            buf[2] = @intCast(0x80 | (cp & 0x3F));
        },
        else => {
            buf[0] = @intCast(0xF0 | (cp >> 18));
            buf[1] = @intCast(0x80 | ((cp >> 12) & 0x3F));
            buf[2] = @intCast(0x80 | ((cp >> 6) & 0x3F));
            buf[3] = @intCast(0x80 | (cp & 0x3F));
        },
    }
    try text.appendSlice(gpa, buf[0..n]);
}

// Approximates Float.toString/Double.toString: shortest round-trip digits in Java's layout.
// JDK 8's FloatingDecimal is not always the shortest, so the digits can differ in rare cases.
pub fn floatingToString(gpa: std.mem.Allocator, value: anytype) std.mem.Allocator.Error![]u8 {
    if (std.math.isNan(value)) return gpa.dupe(u8, "NaN");
    if (std.math.isInf(value)) return gpa.dupe(u8, if (value < 0) "-Infinity" else "Infinity");
    const negative = std.math.signbit(value);
    if (value == 0) return gpa.dupe(u8, if (negative) "-0.0" else "0.0");
    var buf: [64]u8 = undefined;
    const abs = @abs(value);
    const sci = std.fmt.bufPrint(&buf, "{e}", .{abs}) catch unreachable;
    const e_at = std.mem.indexOfScalar(u8, sci, 'e').?;
    const exp = std.fmt.parseInt(i32, sci[e_at + 1 ..], 10) catch unreachable;
    var digits_buf: [32]u8 = undefined;
    var n: usize = 0;
    for (sci[0..e_at]) |ch| {
        if (ch == '.') continue;
        digits_buf[n] = ch;
        n += 1;
    }
    const digits = digits_buf[0..n];
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(gpa);
    if (negative) try out.append(gpa, '-');
    if (abs >= 1e-3 and abs < 1e7) {
        if (exp >= 0) {
            const int_len: usize = @intCast(exp + 1);
            for (0..int_len) |i| try out.append(gpa, if (i < n) digits[i] else '0');
            try out.append(gpa, '.');
            if (n > int_len) try out.appendSlice(gpa, digits[int_len..]) else try out.append(gpa, '0');
        } else {
            try out.appendSlice(gpa, "0.");
            for (0..@as(usize, @intCast(-exp - 1))) |_| try out.append(gpa, '0');
            try out.appendSlice(gpa, digits);
        }
    } else {
        try out.append(gpa, digits[0]);
        try out.append(gpa, '.');
        if (n > 1) try out.appendSlice(gpa, digits[1..]) else try out.append(gpa, '0');
        try out.print(gpa, "E{d}", .{exp});
    }
    return out.toOwnedSlice(gpa);
}
