const std = @import("std");

const assets = @import("assets");

const ChatAllowedCharacters = @This();

/// java: ChatAllowedCharacters.<clinit>()V
pub const allowedCharacters: []const u16 = getAllowedCharacters();
pub const allowedCharactersArray = [_]u16{ '/', '\n', '\r', '\t', 0, '\x0c', '`', '?', '*', '\\', '<', '>', '|', '"', ':' };

/// java: ChatAllowedCharacters.getAllowedCharacters()Ljava/lang/String;
fn getAllowedCharacters() []const u16 {
    comptime {
        @setEvalBranchQuota(100_000);
        const text = assets.font_txt.bytes;
        var buf: [text.len]u16 = undefined;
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
            if (!std.mem.startsWith(u8, line, "#")) {
                var view = std.unicode.Utf8View.initUnchecked(line);
                var it = view.iterator();
                while (it.nextCodepoint()) |cp| {
                    if (cp >= 0x10000) {
                        buf[n] = @intCast(0xD800 + ((cp - 0x10000) >> 10));
                        buf[n + 1] = @intCast(0xDC00 + ((cp - 0x10000) & 0x3FF));
                        n += 2;
                    } else {
                        buf[n] = @intCast(cp);
                        n += 1;
                    }
                }
            }
        }
        const result: [n]u16 = buf[0..n].*;
        return &result;
    }
}
