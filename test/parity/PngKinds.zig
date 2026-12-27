const std = @import("std");

const java = @import("java");

const fixture = @import("fixture.zig");

const gpa = std.testing.allocator;

test "PNGs of every kind and broken ones are read as Java reads them" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    const bytes_buf = try gpa.alloc(i8, 1 << 16);
    defer gpa.free(bytes_buf);
    const rgb_buf = try gpa.alloc(i32, 1 << 12);
    defer gpa.free(rgb_buf);

    var wrong: usize = 0;
    var it = fixture.iter(@embedFile("fixtures/PngKinds.tsv"));
    while (it.next()) |rec| {
        const r = &rec;
        if (r.is("read")) {
            const bytes: []const u8 = @ptrCast(fixture.parseArray(i8, r.args[0], bytes_buf));
            const expected = r.ret(i32, 0);
            if (java.ImageIO.read(gpa, bytes)) |image| {
                defer image.deinit(gpa);
                if (expected == 0 and image.width == r.ret(i32, 1) and image.height == r.ret(i32, 2) and
                    std.mem.eql(i32, image.rgb, fixture.parseArray(i32, r.rets[3], rgb_buf))) continue;
            } else |e| {
                const kind: i32 = switch (e) {
                    error.NoReader => 1,
                    error.IOException => 2,
                    error.IllegalArgument => 3,
                    error.OutOfMemory => return e,
                };
                if (kind == expected) continue;
            }
            std.debug.print("fixture line {d} is not read as in Java\n", .{r.line});
            wrong += 1;
        } else if (r.is("lastModified")) {
            // TexturePackList keeps the milliseconds in its keys.
            try r.expect(i64, 0, r.arg(i64, 0));
        } else try cov.skip(gpa, r);
    }
    try std.testing.expectEqual(0, wrong);
    try cov.finish();
}
