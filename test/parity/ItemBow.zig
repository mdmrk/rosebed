const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

test "a bow is built like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/ItemBow.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            var b: mc.ItemBow = undefined;
            b.init(r.arg(i32, 0));
            defer mc.Item.itemsList[@intCast(b.base.shifted_index)] = null;
            try r.expect(i32, 0, b.base.getItemStackLimit());
            try r.expect(i32, 1, b.base.shifted_index);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
