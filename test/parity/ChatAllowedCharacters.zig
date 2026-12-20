const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const ChatAllowedCharacters = mc.ChatAllowedCharacters;

fn codes(gpa: std.mem.Allocator, chars: []const u16) ![]i32 {
    const out = try gpa.alloc(i32, chars.len);
    for (chars, out) |c, *o| o.* = c;
    return out;
}

test "allowed characters match b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/ChatAllowedCharacters.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        const actual = if (r.is("allowedCharacters"))
            ChatAllowedCharacters.allowedCharacters
        else if (r.is("allowedCharactersArray"))
            &ChatAllowedCharacters.allowedCharactersArray
        else {
            try cov.skip(gpa, &rec);
            continue;
        };
        var buf: [512]i32 = undefined;
        const expected = fixture.parseArray(i32, r.rets[0], &buf);
        const got = try codes(gpa, actual);
        defer gpa.free(got);
        try std.testing.expectEqualSlices(i32, expected, got);
    }
    try cov.finish();
}
