const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

test "an empty map has a stack size of one" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/ItemMap.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const id = rec.arg(i32, 0);
        var item: mc.ItemMap = undefined;
        defer mc.Item.itemsList[@intCast(id)] = null;
        item.init(id);
        try rec.expect(i32, 0, item.base.base.max_stack_size);
        try rec.expect(i32, 1, if (item.base.base.has_subtypes) 1 else 0);
    }
    try cov.finish();
}
