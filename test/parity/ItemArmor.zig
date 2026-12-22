const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

test "armor is built like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/ItemArmor.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            var a: mc.ItemArmor = undefined;
            a.init(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3));
            defer mc.Item.itemsList[@intCast(a.base.shifted_index)] = null;
            try r.expect(i32, 0, a.armor_level);
            try r.expect(i32, 1, a.armor_type);
            try r.expect(i32, 2, a.render_index);
            try r.expect(i32, 3, a.damage_reduce_amount);
            try r.expect(i32, 4, a.base.getMaxDamage());
            try r.expect(i32, 5, a.base.getItemStackLimit());
            try r.expect(i32, 6, a.base.shifted_index);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
