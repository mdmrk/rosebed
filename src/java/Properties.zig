const std = @import("std");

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
