const std = @import("std");

const string = @import("string.zig");

pub const Entry = struct { key: []const u8, value: []const u8 };

/// java.util.Properties.load(InputStream) for resources without escapes or continuation lines:
/// those are rejected at compile time instead of being parsed differently.
pub fn parse(comptime text: []const u8) []const Entry {
    comptime {
        @setEvalBranchQuota(text.len * 64 + 10000);
        var entries: [text.len / 2 + 1]Entry = undefined;
        var n: usize = 0;
        var pos: usize = 0;
        while (pos < text.len) {
            var end = pos;
            while (end < text.len and text[end] != '\n' and text[end] != '\r') end += 1;
            const line = text[pos..end];
            pos = end;
            if (pos < text.len) {
                if (text[pos] == '\r' and pos + 1 < text.len and text[pos + 1] == '\n') pos += 1;
                pos += 1;
            }
            var k: usize = 0;
            while (k < line.len and isWhitespace(line[k])) k += 1;
            if (k == line.len or line[k] == '#' or line[k] == '!') continue;
            if (std.mem.findScalar(u8, line, '\\') != null) @compileError("Properties.parse: escapes are not supported");
            const key_start = k;
            while (k < line.len and line[k] != '=' and line[k] != ':' and !isWhitespace(line[k])) k += 1;
            const key = line[key_start..k];
            while (k < line.len and isWhitespace(line[k])) k += 1;
            if (k < line.len and (line[k] == '=' or line[k] == ':')) k += 1;
            while (k < line.len and isWhitespace(line[k])) k += 1;
            const value = line[k..];
            var replaced = false;
            for (entries[0..n]) |*e| {
                if (std.mem.eql(u8, e.key, key)) {
                    e.value = value;
                    replaced = true;
                }
            }
            if (!replaced) {
                entries[n] = .{ .key = key, .value = value };
                n += 1;
            }
        }
        const result: [n]Entry = entries[0..n].*;
        return &result;
    }
}

fn isWhitespace(c: u8) bool {
    return c == ' ' or c == '\t' or c == '\x0c';
}

/// java.util.Properties at run time: the Hashtable order, `load` and `store`. Text is WTF-8.
pub const Table = struct {
    const Node = struct { hash: i32, key: []u8, value: []u8, next: ?*Node };

    buckets: []?*Node = &.{},
    count: usize = 0,

    pub fn deinit(self: *Table, gpa: std.mem.Allocator) void {
        for (self.buckets) |head| {
            var node = head;
            while (node) |n| {
                node = n.next;
                gpa.free(n.key);
                gpa.free(n.value);
                gpa.destroy(n);
            }
        }
        gpa.free(self.buckets);
        self.* = .{};
    }

    fn index(hash: i32, len: usize) usize {
        return @as(u32, @bitCast(hash & 0x7fffffff)) % len;
    }

    fn find(self: *const Table, key: []const u8) ?*Node {
        if (self.buckets.len == 0) return null;
        var node = self.buckets[index(string.hashCode(key), self.buckets.len)];
        while (node) |n| : (node = n.next) {
            if (std.mem.eql(u8, n.key, key)) return n;
        }
        return null;
    }

    pub fn get(self: *const Table, key: []const u8) ?[]const u8 {
        return if (self.find(key)) |n| n.value else null;
    }

    pub fn containsKey(self: *const Table, key: []const u8) bool {
        return self.find(key) != null;
    }

    pub fn put(self: *Table, gpa: std.mem.Allocator, key: []const u8, value: []const u8) std.mem.Allocator.Error!void {
        const owned = try gpa.dupe(u8, value);
        errdefer gpa.free(owned);
        if (self.find(key)) |n| {
            gpa.free(n.value);
            n.value = owned;
            return;
        }
        if (self.buckets.len == 0) {
            self.buckets = try gpa.alloc(?*Node, 11);
            @memset(self.buckets, null);
        } else if (self.count >= self.buckets.len * 3 / 4) {
            try self.rehash(gpa);
        }
        const node = try gpa.create(Node);
        errdefer gpa.destroy(node);
        const hash = string.hashCode(key);
        const slot = &self.buckets[index(hash, self.buckets.len)];
        node.* = .{ .hash = hash, .key = try gpa.dupe(u8, key), .value = owned, .next = slot.* };
        slot.* = node;
        self.count += 1;
    }

    fn rehash(self: *Table, gpa: std.mem.Allocator) std.mem.Allocator.Error!void {
        const grown = try gpa.alloc(?*Node, self.buckets.len * 2 + 1);
        @memset(grown, null);
        var i = self.buckets.len;
        while (i > 0) {
            i -= 1;
            var node = self.buckets[i];
            while (node) |n| {
                node = n.next;
                const slot = &grown[index(n.hash, grown.len)];
                n.next = slot.*;
                slot.* = n;
            }
        }
        gpa.free(self.buckets);
        self.buckets = grown;
    }

    /// Entries read before a malformed escape stay in the table.
    pub fn load(self: *Table, gpa: std.mem.Allocator, bytes: []const u8) error{ OutOfMemory, MalformedEncoding }!void {
        var reader: LineReader = .{ .bytes = bytes };
        var line: std.ArrayList(u8) = .empty;
        defer line.deinit(gpa);
        var key: std.ArrayList(u8) = .empty;
        defer key.deinit(gpa);
        var value: std.ArrayList(u8) = .empty;
        defer value.deinit(gpa);

        while (try reader.readLine(gpa, &line)) {
            const text = line.items;
            var key_len: usize = 0;
            var value_start = text.len;
            var has_separator = false;
            var backslash = false;
            while (key_len < text.len) : (key_len += 1) {
                const c = text[key_len];
                if ((c == '=' or c == ':') and !backslash) {
                    value_start = key_len + 1;
                    has_separator = true;
                    break;
                } else if (isWhitespace(c) and !backslash) {
                    value_start = key_len + 1;
                    break;
                }
                backslash = c == '\\' and !backslash;
            }
            while (value_start < text.len) : (value_start += 1) {
                const c = text[value_start];
                if (!isWhitespace(c)) {
                    if (!has_separator and (c == '=' or c == ':')) has_separator = true else break;
                }
            }
            try loadConvert(gpa, text[0..key_len], &key);
            try loadConvert(gpa, text[value_start..], &value);
            try self.put(gpa, key.items, value.items);
        }
    }

    /// `comments` must be plain ASCII on one line; `date` is the second comment line.
    pub fn store(self: *const Table, w: *std.Io.Writer, comments: []const u8, date: []const u8) error{ WriteFailed, MalformedEncoding }!void {
        try w.print("#{s}\n#{s}\n", .{ comments, date });
        var i = self.buckets.len;
        while (i > 0) {
            i -= 1;
            var node = self.buckets[i];
            while (node) |n| : (node = n.next) {
                try saveConvert(w, n.key, true);
                try w.writeByte('=');
                try saveConvert(w, n.value, false);
                try w.writeByte('\n');
            }
        }
    }

    fn saveConvert(w: *std.Io.Writer, text: []const u8, escape_space: bool) error{ WriteFailed, MalformedEncoding }!void {
        var chars = (std.unicode.Wtf8View.init(text) catch return error.MalformedEncoding).iterator();
        var first = true;
        while (chars.nextCodepoint()) |c| : (first = false) {
            switch (c) {
                '\\' => try w.writeAll("\\\\"),
                ' ' => try w.writeAll(if (first or escape_space) "\\ " else " "),
                '\t' => try w.writeAll("\\t"),
                '\n' => try w.writeAll("\\n"),
                '\r' => try w.writeAll("\\r"),
                '\x0c' => try w.writeAll("\\f"),
                '=', ':', '#', '!' => try w.print("\\{c}", .{@as(u8, @intCast(c))}),
                else => if (c >= 0x20 and c <= 0x7e) {
                    try w.writeByte(@intCast(c));
                } else if (c <= 0xffff) {
                    try w.print("\\u{X:0>4}", .{c});
                } else {
                    const rest = c - 0x10000;
                    try w.print("\\u{X:0>4}\\u{X:0>4}", .{ 0xd800 + (rest >> 10), 0xdc00 + (rest & 0x3ff) });
                },
            }
        }
    }

    /// Latin-1 with escapes to WTF-8.
    fn loadConvert(gpa: std.mem.Allocator, in: []const u8, out: *std.ArrayList(u8)) error{ OutOfMemory, MalformedEncoding }!void {
        out.clearRetainingCapacity();
        var high: ?u21 = null;
        var i: usize = 0;
        while (i < in.len) {
            var c: u21 = in[i];
            i += 1;
            if (c == '\\') {
                if (i == in.len) break;
                c = in[i];
                i += 1;
                if (c == 'u') {
                    if (in.len - i < 4) return error.MalformedEncoding;
                    c = 0;
                    for (in[i..][0..4]) |digit| {
                        c = c * 16 + (std.fmt.charToDigit(digit, 16) catch return error.MalformedEncoding);
                    }
                    i += 4;
                } else c = switch (c) {
                    't' => '\t',
                    'r' => '\r',
                    'n' => '\n',
                    'f' => '\x0c',
                    else => c,
                };
            }
            if (high) |h| {
                high = null;
                if (c >= 0xdc00 and c <= 0xdfff) {
                    try appendChar(gpa, out, 0x10000 + ((h - 0xd800) << 10) + (c - 0xdc00));
                    continue;
                }
                try appendChar(gpa, out, h);
            }
            if (c >= 0xd800 and c <= 0xdbff) high = c else try appendChar(gpa, out, c);
        }
        if (high) |h| try appendChar(gpa, out, h);
    }

    fn appendChar(gpa: std.mem.Allocator, out: *std.ArrayList(u8), c: u21) std.mem.Allocator.Error!void {
        var buf: [4]u8 = undefined;
        const len = std.unicode.wtf8Encode(c, &buf) catch unreachable;
        try out.appendSlice(gpa, buf[0..len]);
    }

    /// Properties.LineReader: one logical line, without comments, blank lines and continuations.
    const LineReader = struct {
        bytes: []const u8,
        pos: usize = 0,

        fn readLine(self: *LineReader, gpa: std.mem.Allocator, line: *std.ArrayList(u8)) std.mem.Allocator.Error!bool {
            line.clearRetainingCapacity();
            var skip_whitespace = true;
            var comment = false;
            var new_line = true;
            var appended_line_begin = false;
            var backslash = false;
            var skip_lf = false;
            while (self.pos < self.bytes.len) {
                const c = self.bytes[self.pos];
                self.pos += 1;
                if (skip_lf) {
                    skip_lf = false;
                    if (c == '\n') continue;
                }
                if (skip_whitespace) {
                    if (isWhitespace(c)) continue;
                    if (!appended_line_begin and (c == '\r' or c == '\n')) continue;
                    skip_whitespace = false;
                    appended_line_begin = false;
                }
                if (new_line) {
                    new_line = false;
                    if (c == '#' or c == '!') {
                        comment = true;
                        continue;
                    }
                }
                if (c != '\n' and c != '\r') {
                    try line.append(gpa, c);
                    backslash = c == '\\' and !backslash;
                } else {
                    if (comment or line.items.len == 0) {
                        comment = false;
                        new_line = true;
                        skip_whitespace = true;
                        line.clearRetainingCapacity();
                        continue;
                    }
                    if (self.pos >= self.bytes.len) break;
                    if (!backslash) return true;
                    _ = line.pop();
                    skip_whitespace = true;
                    appended_line_begin = true;
                    backslash = false;
                    if (c == '\r') skip_lf = true;
                }
            }
            if (line.items.len == 0 or comment) return false;
            if (backslash) _ = line.pop();
            return true;
        }
    };
};
