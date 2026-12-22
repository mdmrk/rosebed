const std = @import("std");

const oop = @import("java").oop;
const mc = @import("mc");
const Item = mc.Item;
const World = mc.World;

const fixture = @import("fixture.zig");

const Place = struct {
    clicked: i32,
    can_place: bool,
    set_ok: bool,
    log: [512]u8 = undefined,
    length: usize = 0,

    fn from(p: *anyopaque) *Place {
        return @ptrCast(@alignCast(p));
    }

    fn print(self: *Place, comptime fmt: []const u8, args: anytype) void {
        const s = std.fmt.bufPrint(self.log[self.length..], fmt, args) catch unreachable;
        self.length += s.len;
    }

    fn getBlockId(p: *anyopaque, _: i32, _: i32, _: i32) i32 {
        return from(p).clicked;
    }

    fn canBlockBePlacedAt(p: *anyopaque, id: i32, x: i32, y: i32, z: i32, ignore_box: bool, face: i32) bool {
        from(p).print("can({d},{d},{d},{d},{},{d}) ", .{ id, x, y, z, ignore_box, face });
        return from(p).can_place;
    }

    fn set(p: *anyopaque, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
        from(p).print("set({d},{d},{d},{d},{d}) ", .{ x, y, z, id, meta });
        return from(p).set_ok;
    }

    fn playSoundEffect(p: *anyopaque, x: f64, y: f64, z: f64, name: []const u8, volume: f32, pitch: f32) void {
        from(p).print("sound({x:0>16},{x:0>16},{x:0>16},{s},{x:0>8},{x:0>8}) ", .{
            @as(u64, @bitCast(x)), @as(u64, @bitCast(y)), @as(u64, @bitCast(z)), name, @as(u32, @bitCast(volume)), @as(u32, @bitCast(pitch)),
        });
    }
};

test "a block item is named and placed like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    const Block = mc.Block;
    const saved_blocks = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved_blocks;
    Block.blocksList = @splat(null);
    mc.Material.clinit();
    mc.Blocks.clinit();
    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = Place.getBlockId;
    vtable.canBlockBePlacedAt = Place.canBlockBePlacedAt;
    vtable.setBlockAndMetadataWithNotify = Place.set;
    vtable.playSoundEffect = Place.playSoundEffect;
    var items: [256]mc.ItemBlock = undefined;
    const saved = Item.itemsList;
    defer Item.itemsList = saved;
    var it = fixture.iter(@embedFile("fixtures/ItemBlock.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        const id: usize = @intCast(r.arg(i32, 0));
        const item = &items[id];
        if (r.is("new")) {
            Item.itemsList[id] = null;
            item.init(@as(i32, @intCast(id)) - 256);
            var stack: mc.ItemStack = .init(item.base.shifted_index, 1, 0);
            try r.expect(i32, 0, item.base.shifted_index);
            try r.expect(i32, 1, item.base.getIconFromDamage(0));
            try r.expect([]const u8, 2, oop.virtual(Item, "getItemName", &item.base, .{}) orelse "null");
            try r.expect([]const u8, 3, stack.getItemName() orelse "null");
        } else if (r.is("use")) {
            var place: Place = .{ .clicked = r.arg(i32, 3), .can_place = r.arg(bool, 8), .set_ok = r.arg(bool, 9) };
            var world: World = .{ .rand = .init(0), .hooks = .{ .ptr = &place, .vtable = &vtable } };
            var player: mc.EntityPlayer = .{};
            var stack: mc.ItemStack = .init(item.base.shifted_index, r.arg(i32, 1), r.arg(i32, 2));
            const used = oop.virtual(Item, "onItemUse", &item.base, .{ &stack, &player, &world, r.arg(i32, 4), r.arg(i32, 5), r.arg(i32, 6), r.arg(i32, 7) });
            try r.expect(bool, 0, used);
            try r.expect(i32, 1, stack.stack_size);
            try r.expect([]const u8, 2, place.log[0..place.length]);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
