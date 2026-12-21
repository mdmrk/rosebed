const std = @import("std");

const mc = @import("mc");
const Item = mc.Item;
const ItemStack = mc.ItemStack;
const NBTTagCompound = mc.NBTTagCompound;

const fixture = @import("fixture.zig");

var items: [40]Item = undefined;

fn stackOf(r: *const fixture.Record, i: usize) ItemStack {
    return .init(r.arg(i32, i), r.arg(i32, i + 1), r.arg(i32, i + 2));
}

test "item stacks answer, damage, split, round-trip and compare like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/ItemStack.tsv"));
    var count: usize = 0;
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("item")) {
            items[count].init(.plain, r.arg(i32, 0));
            _ = items[count].setMaxStackSize(r.arg(i32, 1)).setMaxDamage(r.arg(i32, 2)).setHasSubtypes(r.arg(bool, 3));
            if (count == 0) _ = items[count].setItemName("stone");
            count += 1;
        } else if (r.is("state")) {
            var s = stackOf(r, 0);
            try r.expect(i32, 0, s.getMaxStackSize());
            try r.expect(bool, 1, s.isStackable());
            try r.expect(bool, 2, s.isItemStackDamageable());
            try r.expect(bool, 3, s.getHasSubtypes());
            try r.expect(bool, 4, s.isItemDamaged());
            try r.expect(i32, 5, s.getMaxDamage());
            try r.expect(i32, 6, s.getItemDamageForDisplay());
            const str = try s.toString(gpa);
            defer gpa.free(str);
            try r.expect([]const u8, 7, str);
            try r.expect([]const u8, 8, s.getItemName() orelse "");
        } else if (r.is("damage")) {
            var s = stackOf(r, 0);
            s.damageItem(r.arg(i32, 3), null);
            try r.expect(i32, 0, s.stack_size);
            try r.expect(i32, 1, s.getItemDamage());
        } else if (r.is("split")) {
            var s = stackOf(r, 0);
            const q = s.splitStack(r.arg(i32, 3));
            try r.expect(i32, 0, s.stack_size);
            try r.expect(i32, 1, s.getItemDamage());
            try r.expect(i32, 2, q.item_id);
            try r.expect(i32, 3, q.stack_size);
            try r.expect(i32, 4, q.getItemDamage());
        } else if (r.is("nbt")) {
            const s = stackOf(r, 0);
            const tag = try NBTTagCompound.init(gpa);
            defer tag.destroy();
            _ = try s.writeToNBT(tag);
            const back = ItemStack.initFromNBT(tag);
            try r.expect(i32, 0, back.item_id);
            try r.expect(i32, 1, back.stack_size);
            try r.expect(i32, 2, back.getItemDamage());
        } else if (r.is("equal")) {
            const a = stackOf(r, 0);
            const b = stackOf(r, 3);
            try r.expect(bool, 0, ItemStack.areItemStacksEqual(&a, &b));
            try r.expect(bool, 1, a.isItemEqual(&b));
            try r.expect(bool, 2, a.isStackEqual(&b));
        } else if (r.is("equalNull")) {
            const a: ItemStack = .init(items[0].shifted_index, 1, 0);
            try r.expect(bool, 0, ItemStack.areItemStacksEqual(null, null));
            try r.expect(bool, 1, ItemStack.areItemStacksEqual(&a, null));
            try r.expect(bool, 2, ItemStack.areItemStacksEqual(null, &a));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
