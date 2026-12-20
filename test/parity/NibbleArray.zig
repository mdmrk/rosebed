const std = @import("std");

const NibbleArray = @import("mc").NibbleArray;

const fixture = @import("fixture.zig");

test "nibbles written and read back land in the same bytes as b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var nibbles: NibbleArray = try .init(gpa, 32768);
    defer nibbles.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/NibbleArray.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("setNibble")) {
            nibbles.setNibble(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3));
        } else if (r.is("getNibble")) {
            try r.expect(i32, 0, nibbles.getNibble(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2)));
        } else if (r.is("data")) {
            try r.expectHashBytes(0, std.mem.sliceAsBytes(nibbles.data));
        } else if (r.is("isValid")) {
            try r.expect(bool, 0, nibbles.isValid());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
