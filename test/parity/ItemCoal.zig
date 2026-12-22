const std = @import("std");

const oop = @import("java").oop;
const mc = @import("mc");
const Item = mc.Item;

const fixture = @import("fixture.zig");

test "coal is named like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var item: mc.ItemCoal = undefined;
    defer Item.itemsList[1256] = null;
    var it = fixture.iter(@embedFile("fixtures/ItemCoal.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            item.init(r.arg(i32, 0));
            try r.expect(i32, 0, item.base.getItemStackLimit());
            try r.expect(i32, 1, item.base.getMaxDamage());
            try r.expect(bool, 2, item.base.getHasSubtypes());
        } else if (r.is("name")) {
            var stack: mc.ItemStack = .init(item.base.shifted_index, 1, r.arg(i32, 0));
            try r.expect([]const u8, 0, oop.virtual(Item, "getItemNameIS", &item.base, .{&stack}).?);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
