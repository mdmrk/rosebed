const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const gpa = std.testing.allocator;

test "texture pack base: empty hooks and classpath resources" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var plain: mc.TexturePackBase = .{};
    var mcs: mc.Minecraft = .{};

    var it = fixture.iter(@embedFile("fixtures/TexturePackBase.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("baseInit")) {
            // The implicit constructor of the abstract base: nothing to assert.
        } else if (r.is("emptyMethods")) {
            plain.func_6482_a();
            plain.closeTexturePackFile();
            try plain.func_6485_a(&mcs);
            plain.func_6484_b(&mcs);
            try plain.bindThumbnailTexture(&mcs);
        } else if (r.is("getResourceAsStream")) {
            const path = r.arg([]const u8, 0);
            const expected_null = r.arg(bool, 1);
            const stream = plain.getResourceAsStream(path);
            try std.testing.expectEqual(expected_null, stream == null);
            if (stream) |s| try r.expectHashBytes(0, s.bytes);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
