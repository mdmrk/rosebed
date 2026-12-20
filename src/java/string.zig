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
