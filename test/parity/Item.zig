const std = @import("std");

const mc = @import("mc");
const Item = mc.Item;

const fixture = @import("fixture.zig");

const names = [_][]const u8{ "stone", "wood", "a b", "" };

fn expectState(r: *const fixture.Record, b: *Item) !void {
    var buf: [Item.name_buf_len]u8 = undefined;
    try r.expect(i32, 0, b.getItemStackLimit());
    try r.expect(i32, 1, b.getMaxDamage());
    try r.expect(i32, 2, b.icon_index);
    try r.expect(bool, 3, b.isFull3D());
    try r.expect(bool, 4, b.getHasSubtypes());
    try r.expect(bool, 5, b.isDamagable());
    try r.expect(bool, 6, b.hasContainerItem());
    try r.expect(i32, 7, if (b.getContainerItem()) |c| c.shifted_index else -1);
    try r.expect(bool, 8, b.getItemName() != null);
    try r.expect([]const u8, 9, b.getItemName() orelse "");
    try r.expect([]const u8, 10, b.getStatName(&buf));
}

test "plain items register, configure and answer queries like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var world: mc.World = .{ .rand = .init(0) };
    var player: mc.EntityPlayer = .{};
    var entity: mc.Entity = .{};
    var living: mc.EntityLiving = .{};
    var block: mc.Block = undefined;
    var items: [40]Item = undefined;
    var it = fixture.iter(@embedFile("fixtures/Item.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        const id = r.arg(i32, 0);
        const b: *Item = if (id >= 150 and id < 190) &items[@intCast(id - 150)] else undefined;
        if (r.is("new")) {
            b.init(.plain, id);
        } else if (r.is("iconIndex")) {
            _ = b.setIconIndex(r.arg(i32, 1));
        } else if (r.is("maxStack")) {
            _ = b.setMaxStackSize(r.arg(i32, 1));
        } else if (r.is("iconCoord")) {
            _ = b.setIconCoord(r.arg(i32, 1), r.arg(i32, 2));
        } else if (r.is("subtypes")) {
            _ = b.setHasSubtypes(r.arg(bool, 1));
        } else if (r.is("maxDamage")) {
            _ = b.setMaxDamage(r.arg(i32, 1));
        } else if (r.is("full3d")) {
            _ = b.setFull3D();
        } else if (r.is("name")) {
            const n = r.arg(i32, 1);
            inline for (names, 0..) |name, i| {
                if (n == i) _ = b.setItemName(name);
            }
        } else if (r.is("container")) {
            _ = b.setContainerItem(Item.itemsList[@intCast(r.arg(i32, 1) + 256)]);
        } else if (r.is("state")) {
            try std.testing.expectEqual(id + 256, b.shifted_index);
            try expectState(r, b);
        } else if (r.is("query")) {
            const dmg = r.arg(i32, 1);
            const meta = r.arg(i32, 2);
            var stack: mc.ItemStack = .init(b.shifted_index, 1, dmg);
            try r.expect(i32, 0, b.getIconFromDamage(dmg));
            try r.expect(i32, 1, b.getIconIndex(stack));
            try r.expect(i32, 2, b.getPlacedBlockMetadata(meta));
            try r.expect(i32, 3, b.getColorFromDamage(dmg));
            try r.expect(i32, 4, b.getDamageVsEntity(&entity));
            try r.expect(f32, 5, b.getStrVsBlock(&stack, &block));
            try r.expect(bool, 6, b.canHarvestBlock(&block));
            try r.expect(bool, 7, b.shouldRotateAroundWhenRendering());
            try r.expect(bool, 8, b.onItemUse(&stack, &player, &world, 0, 0, 0, 0));
            try r.expect(bool, 9, b.onItemRightClick(&stack, &world, &player) == &stack);
            try r.expect(bool, 10, b.hitEntity(&stack, &living, &living));
            try r.expect(bool, 11, b.onBlockDestroyed(&stack, 0, 0, 0, 0, &living));
            try r.expect([]const u8, 12, b.getItemNameIS(&stack) orelse "null");
            b.saddleEntity(&stack, &living);
            b.onUpdate(&stack, &world, &entity, 0, false);
            b.onCreated(&stack, &world, &player);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
