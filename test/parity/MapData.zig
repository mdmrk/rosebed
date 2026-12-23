const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const MapData = mc.MapData;

fn coords(m: *const MapData, buf: []i32) []i32 {
    for (m.coords.items, 0..) |c, i| {
        buf[i * 4 ..][0..4].* = .{ c.field_28217_a, c.field_28216_b, c.field_28220_c, c.field_28219_d };
    }
    return buf[0 .. m.coords.items.len * 4];
}

fn infos(m: *const MapData, column: usize, buf: []i32) []i32 {
    for (m.infos.items, 0..) |n, i| {
        buf[i * 3 ..][0..3].* = .{ n.player.base.base.entity_id, n.field_28119_b[column], n.field_28124_c[column] };
    }
    return buf[0 .. m.infos.items.len * 3];
}

fn expectInts(r: *const fixture.Record, i: usize, actual: []const i32) !void {
    var buf: [64]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[i], &buf), actual);
}

fn expectNbt(r: *const fixture.Record, i: usize, m: *MapData) !void {
    const gpa = std.testing.allocator;
    const tag = try mc.NBTTagCompound.init(gpa);
    defer tag.base.deinit();
    try m.writeToNBT(tag);
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try mc.CompressedStreamTools.func_1139_a(tag, &out.writer);
    try r.expectHashBytes(i, out.written());
}

test "maps read, write, take packets and follow their viewers as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var held: mc.ItemStack = .init(358, 1, 3);
    var stacks = [_]mc.ItemStack{ .init(358, 1, 3), .init(358, 1, 4), .init(358, 2, 3), .init(357, 1, 3) };
    var players: [4]mc.EntityPlayer = undefined;
    var map = try MapData.init(gpa, "map_2");
    defer map.destroy();

    var it = fixture.iter(@embedFile("fixtures/MapData.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            const m = try MapData.init(gpa, "map_0");
            defer m.destroy();
            try r.expect(i32, 0, m.world_type);
            try r.expect(i32, 1, m.center_x);
            try r.expect(i32, 2, m.center_z);
            try r.expect(i32, 3, m.scale);
            try r.expectHashBytes(4, std.mem.sliceAsBytes(m.colors));
            try expectNbt(r, 5, m);
        } else if (r.is("read")) {
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.base.deinit();
            var pattern: [40000]i8 = undefined;
            for (&pattern, 0..) |*b, i| b.* = @bitCast(@as(u8, @truncate(i *% 7 +% 3)));
            try tag.setByte("dimension", @intCast(r.arg(i32, 0)));
            try tag.setInteger("xCenter", r.arg(i32, 1));
            try tag.setInteger("zCenter", r.arg(i32, 2));
            try tag.setByte("scale", @intCast(r.arg(i32, 3)));
            try tag.setShort("width", @intCast(r.arg(i32, 4)));
            try tag.setShort("height", @intCast(r.arg(i32, 5)));
            try tag.setByteArray("colors", pattern[0..@intCast(r.arg(i32, 6))]);
            const m = try MapData.init(gpa, "map_1");
            defer m.destroy();
            var ok: i32 = 1;
            m.readFromNBT(tag) catch |e| switch (e) {
                error.IndexOutOfBounds => ok = 0,
                else => return e,
            };
            try r.expect(i32, 0, ok);
            try r.expect(i32, 1, m.world_type);
            try r.expect(i32, 2, m.center_x);
            try r.expect(i32, 3, m.center_z);
            try r.expect(i32, 4, m.scale);
            try r.expect(i32, 5, @intCast(m.colors.len));
            try r.expectHashBytes(6, std.mem.sliceAsBytes(m.colors));
            try expectNbt(r, 7, m);
        } else if (r.is("packet")) {
            var signed: [64]i8 = undefined;
            const bytes = fixture.parseArray(i8, r.args[0], &signed);
            var ok: i32 = 1;
            map.base.setDirty(false);
            map.func_28171_a(std.mem.sliceAsBytes(bytes)) catch |e| switch (e) {
                error.IndexOutOfBounds => ok = 0,
                else => return e,
            };
            try r.expect(i32, 0, ok);
            try r.expect(bool, 1, map.base.isDirty());
            try r.expectHashBytes(2, std.mem.sliceAsBytes(map.colors));
            var buf: [64]i32 = undefined;
            try expectInts(r, 3, coords(map, &buf));
        } else if (r.is("map")) {
            map.destroy();
            map = try MapData.init(gpa, "map_3");
            map.center_x = r.arg(i32, 0);
            map.center_z = r.arg(i32, 1);
            map.scale = @intCast(r.arg(i32, 2));
            map.world_type = @intCast(r.arg(i32, 3));
            map.update_count = r.arg(i32, 4);
            for (&players, 0..) |*p, i| {
                p.* = .{};
                p.base.base.entity_id = @intCast(i + 1);
            }
        } else if (r.is("player")) {
            const p = &players[@intCast(r.arg(i32, 0))];
            p.base.base.pos_x = r.arg(f64, 1);
            p.base.base.pos_z = r.arg(f64, 2);
            p.base.base.rotation_yaw = r.arg(f32, 3);
            p.dimension = r.arg(i32, 4);
            p.base.base.is_dead = r.arg(bool, 5);
            const slot: usize = @intCast(r.arg(i32, 6));
            const stack: ?*mc.ItemStack = if (slot < stacks.len) &stacks[slot] else null;
            const armor = r.arg(bool, 7);
            p.inventory.main_inventory[7] = if (armor) null else stack;
            p.inventory.armor_inventory[1] = if (armor) stack else null;
        } else if (r.is("tick")) {
            map.func_28169_a(&players[@intCast(r.arg(i32, 0))], &held);
            var buf: [64]i32 = undefined;
            try expectInts(r, 0, coords(map, &buf));
            try expectInts(r, 1, infos(map, @intCast(r.arg(i32, 1)), &buf));
        } else if (r.is("column")) {
            map.base.setDirty(false);
            map.func_28170_a(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
            var buf: [64]i32 = undefined;
            try expectInts(r, 0, infos(map, @intCast(r.arg(i32, 0)), &buf));
            try r.expect(bool, 1, map.base.isDirty());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
