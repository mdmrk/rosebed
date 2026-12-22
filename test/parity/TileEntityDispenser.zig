const std = @import("std");

const mc = @import("mc");
const TileEntityDispenser = mc.TileEntityDispenser;

const fixture = @import("fixture.zig");
const inventory = @import("TileEntityChest.zig").inventory;

test "dispenser inventory, random pick and NBT match b1.7.3" {
    const gpa = std.testing.allocator;
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var te: *TileEntityDispenser = undefined;
    var it = fixture.iter(@embedFile("fixtures/TileEntityDispenser.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("random")) {
            te.dispenser_random = .init(r.arg(i32, 0));
            const picked = te.getRandomStackFromInventory();
            var out: [10 * 3]i32 = @splat(0);
            for (0..10) |k| {
                const stack = if (k == 0) picked else te.getStackInSlot(@intCast(k - 1));
                out[k * 3 ..][0..3].* = if (stack) |s| .{ s.item_id, s.stack_size, s.item_damage } else .{ -1, 0, 0 };
            }
            var buf: [30]i32 = undefined;
            try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &buf), &out);
        } else if (!try inventory(TileEntityDispenser, arena.allocator(), &te, r)) try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
