const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const gpa = std.testing.allocator;

test "texture pack default reads pack.png from the classpath" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/TexturePackDefault.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("init")) {
            const d: mc.TexturePackDefault = .init();
            try std.testing.expectEqualStrings(r.arg([]const u8, 0), d.base.texture_pack_file_name orelse "<null>");
            try std.testing.expectEqualStrings(r.arg([]const u8, 1), d.base.first_description_line orelse "<null>");
            try std.testing.expectEqual(r.arg(bool, 2), d.base.second_description_line == null);
            const thumb = d.texture_pack_thumbnail;
            try std.testing.expectEqual(r.arg(bool, 3), thumb == null);
            const w: i32 = if (thumb) |t| t.width else 0;
            const h: i32 = if (thumb) |t| t.height else 0;
            try r.expect(i32, 0, w);
            try r.expect(i32, 1, h);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
