const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const StringTranslate = mc.StringTranslate;

fn unescape(gpa: std.mem.Allocator, s: []const u8) ![]u8 {
    var out: std.ArrayList(u8) = .empty;
    var i: usize = 0;
    while (i < s.len) : (i += 1) {
        if (s[i] == '\\') {
            i += 1;
            try out.append(gpa, switch (s[i]) {
                't' => '\t',
                'n' => '\n',
                else => s[i],
            });
        } else try out.append(gpa, s[i]);
    }
    return out.toOwnedSlice(gpa);
}

fn escape(gpa: std.mem.Allocator, s: []const u8) ![]u8 {
    var out: std.ArrayList(u8) = .empty;
    for (s) |ch| switch (ch) {
        '\t' => try out.appendSlice(gpa, "\\t"),
        '\n' => try out.appendSlice(gpa, "\\n"),
        '\\' => try out.appendSlice(gpa, "\\\\"),
        else => try out.append(gpa, ch),
    };
    return out.toOwnedSlice(gpa);
}

test "translations match b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    const t = StringTranslate.getInstance();

    var it = fixture.iter(@embedFile("fixtures/StringTranslate.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("translateKey")) {
            const key = try unescape(gpa, r.arg([]const u8, 0));
            defer gpa.free(key);
            const s = try escape(gpa, t.translateKey(key));
            defer gpa.free(s);
            try r.expect([]const u8, 0, s);
        } else if (r.is("translateNamedKey")) {
            const key = try unescape(gpa, r.arg([]const u8, 0));
            defer gpa.free(key);
            const s = try escape(gpa, try t.translateNamedKey(gpa, key));
            defer gpa.free(s);
            try r.expect([]const u8, 0, s);
        } else if (r.is("translateKeyFormat")) {
            const key = try unescape(gpa, r.arg([]const u8, 0));
            defer gpa.free(key);
            var raw: [4][]u8 = undefined;
            var args: [4]java.Format.Arg = undefined;
            const n = r.n_args - 1;
            for (0..n) |k| {
                raw[k] = try unescape(gpa, r.arg([]const u8, k + 1));
                args[k] = .{ .string = raw[k] };
            }
            defer for (raw[0..n]) |a| gpa.free(a);
            const formatted = try t.translateKeyFormat(gpa, key, args[0..n]);
            defer gpa.free(formatted);
            const s = try escape(gpa, formatted);
            defer gpa.free(s);
            try r.expect([]const u8, 0, s);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
