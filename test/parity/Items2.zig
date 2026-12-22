const std = @import("std");

const oop = @import("java").oop;
const mc = @import("mc");
const Item = mc.Item;
const World = mc.World;
const Block = mc.Block;

const fixture = @import("fixture.zig");

const Fake = struct {
    salt: i32 = 0,
    target: i32 = 0,
    placeable: bool = false,
    set_ok: bool = false,
    cx: i32 = 0,
    cy: i32 = 0,
    cz: i32 = 0,
    jukebox: ?*mc.TileEntity = null,
    log: [1024]u8 = undefined,
    length: usize = 0,

    fn of(p: *anyopaque) *Fake {
        return @ptrCast(@alignCast(p));
    }

    fn print(p: *anyopaque, comptime fmt: []const u8, args: anytype) void {
        const self = of(p);
        const s = std.fmt.bufPrint(self.log[self.length..], fmt, args) catch unreachable;
        self.length += s.len;
    }

    fn noise(self: *Fake, x: i32, y: i32, z: i32, n: i32) i32 {
        return @mod(x *% 7 +% y *% 3 +% z *% 5 +% self.salt *% (x +% 2 *% z +% y +% 1), n);
    }

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const self = of(p);
        if (x == self.cx and y == self.cy and z == self.cz) return self.target;
        const ids = [_]i32{ 0, 0, 0, 1, 2, 3, 18, 30, 35, 60, 66, 78, 84 };
        return ids[@intCast(self.noise(x, y, z, ids.len))];
    }

    fn getBlockMetadata(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return if (of(p).noise(x, y + 1, z, 3) == 0) 1 else 0;
    }

    fn getBlockTileEntity(p: *anyopaque, _: i32, _: i32, _: i32) ?*mc.TileEntity {
        return of(p).jukebox;
    }

    fn set(p: *anyopaque, x: i32, y: i32, z: i32, id: i32) bool {
        print(p, "set({d},{d},{d},{d});", .{ x, y, z, id });
        return of(p).set_ok;
    }

    fn setBoth(p: *anyopaque, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
        print(p, "setm({d},{d},{d},{d},{d});", .{ x, y, z, id, meta });
        return true;
    }

    fn setMeta(p: *anyopaque, x: i32, y: i32, z: i32, meta: i32) void {
        print(p, "meta({d},{d},{d},{d});", .{ x, y, z, meta });
    }

    fn schedule(p: *anyopaque, x: i32, y: i32, z: i32, id: i32, delay: i32) void {
        print(p, "tick({d},{d},{d},{d},{d});", .{ x, y, z, id, delay });
    }

    fn canPlace(p: *anyopaque, id: i32, x: i32, y: i32, z: i32, ignore_box: bool, face: i32) bool {
        print(p, "can({d},{d},{d},{d},{},{d});", .{ id, x, y, z, ignore_box, face });
        return of(p).placeable;
    }

    fn sound(p: *anyopaque, x: f64, y: f64, z: f64, name: []const u8, volume: f32, pitch: f32) void {
        const v: i32 = @bitCast(volume);
        const q: i32 = @bitCast(pitch);
        print(p, "sound({x:0>16},{x:0>16},{x:0>16},{s},{d},{d});", .{ @as(u64, @bitCast(x)), @as(u64, @bitCast(y)), @as(u64, @bitCast(z)), name, v, q });
    }

    fn soundAt(p: *anyopaque, _: *mc.Entity, name: []const u8, volume: f32, pitch: f32) void {
        const v: i32 = @bitCast(volume);
        const q: i32 = @bitCast(pitch);
        print(p, "at({s},{d},{d});", .{ name, v, q });
    }

    fn aux(p: *anyopaque, _: ?*mc.EntityPlayer, event: i32, x: i32, y: i32, z: i32, data: i32) void {
        print(p, "aux({d},{d},{d},{d},{d});", .{ event, x, y, z, data });
    }
};

test "the items of items-2 act like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    mc.Material.clinit();
    mc.Blocks.clinit();

    const block = struct {
        fn at(id: i32) *Block {
            return Block.blocksList[@intCast(id)].?;
        }
    }.at;

    var egg: mc.ItemEgg = undefined;
    var rod: mc.ItemFishingRod = undefined;
    var flint: mc.ItemFlintAndSteel = undefined;
    var food: mc.ItemFood = undefined;
    var hoe: mc.ItemHoe = undefined;
    var cart: mc.ItemMinecart = undefined;
    var painting: mc.ItemPainting = undefined;
    var record: mc.ItemRecord = undefined;
    var redstone: mc.ItemRedstone = undefined;
    var reed: mc.ItemReed = undefined;
    var cake: mc.ItemReed = undefined;
    var repeater: mc.ItemReed = undefined;
    var saddle: mc.ItemSaddle = undefined;
    var seeds: mc.ItemSeeds = undefined;
    var shears: mc.ItemShears = undefined;
    var sign: mc.ItemSign = undefined;
    defer @memset(Item.itemsList[1356..1372], null);
    egg.init(1100);
    rod.init(1101);
    flint.init(1102);
    food.init(1103, 4, true);
    hoe.init(1104, .iron);
    cart.init(1105, 2);
    painting.init(1106);
    record.init(1107, "13");
    redstone.init(1108);
    reed.init(1109, block(mc.Blocks.id.reed));
    cake.init(1110, block(mc.Blocks.id.cake));
    repeater.init(1111, block(mc.Blocks.id.redstoneRepeaterIdle));
    saddle.init(1112);
    seeds.init(1113, 59);
    shears.init(1114);
    sign.init(1115);
    const items = [_]*Item{ &egg.base, &rod.base, &flint.base, &food.base, &hoe.base, &cart.base, &painting.base, &record.base, &redstone.base, &reed.base, &cake.base, &repeater.base, &saddle.base, &seeds.base, &shears.base, &sign.base };

    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = Fake.getBlockId;
    vtable.getBlockMetadata = Fake.getBlockMetadata;
    vtable.getBlockTileEntity = Fake.getBlockTileEntity;
    vtable.setBlockWithNotify = Fake.set;
    vtable.setBlockAndMetadataWithNotify = Fake.setBoth;
    vtable.setBlockMetadataWithNotify = Fake.setMeta;
    vtable.scheduleBlockUpdate = Fake.schedule;
    vtable.canBlockBePlacedAt = Fake.canPlace;
    vtable.playSoundEffect = Fake.sound;
    vtable.playSoundAtEntity = Fake.soundAt;
    vtable.playAuxSFXFrom = Fake.aux;

    var it = fixture.iter(@embedFile("fixtures/Items2.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            const item = items[@intCast(r.arg(i32, 0))];
            try r.expect(i32, 0, item.getItemStackLimit());
            try r.expect(i32, 1, item.getMaxDamage());
            try r.expect(bool, 2, oop.virtual(Item, "isFull3D", item, .{}));
            try r.expect(bool, 3, oop.virtual(Item, "shouldRotateAroundWhenRendering", item, .{}));
        } else if (r.is("food")) {
            try r.expect(i32, 0, food.getHealAmount());
            try r.expect(bool, 1, food.getIsWolfsFavoriteMeat());
        } else if (r.is("shears")) {
            var stack: mc.ItemStack = .init(shears.base.shifted_index, 1, 0);
            const target = block(r.arg(i32, 0));
            try r.expect(bool, 0, stack.canHarvestBlock(target));
            try r.expect(f32, 1, stack.getStrVsBlock(target));
        } else if (r.is("destroy")) {
            var player: mc.EntityPlayer = .{};
            var stack: mc.ItemStack = .init(shears.base.shifted_index, 1, 5);
            try r.expect(bool, 0, oop.virtual(Item, "onBlockDestroyed", &shears.base, .{ &stack, r.arg(i32, 0), 0, 0, 0, &player.base }));
            try r.expect(i32, 1, stack.getItemDamage());
        } else if (r.is("egg")) {
            var fake: Fake = .{};
            var world: World = .{ .rand = .init(0), .hooks = .{ .ptr = &fake, .vtable = &vtable } };
            world.multiplayer_world = true;
            world.singleplayer_world = true;
            var player: mc.EntityPlayer = .{};
            var stack: mc.ItemStack = .init(egg.base.shifted_index, r.arg(i32, 0), 0);
            Item.itemRand.setSeed(r.arg(i64, 1));
            _ = stack.useItemRightClick(&world, &player);
            try r.expect(i32, 0, stack.stack_size);
            try r.expect([]const u8, 1, fake.log[0..fake.length]);
        } else if (r.is("use")) {
            const item = items[@intCast(r.arg(i32, 0))];
            const jukebox = try mc.TileEntityRecordPlayer.init(gpa);
            defer gpa.destroy(jukebox);
            var fake: Fake = .{ .cx = r.arg(i32, 1), .cy = r.arg(i32, 2), .cz = r.arg(i32, 3), .salt = r.arg(i32, 5), .target = r.arg(i32, 6), .placeable = r.arg(bool, 8), .set_ok = r.arg(bool, 9) };
            // A sign with a tile entity opens the GUI, which needs EntityPlayer.
            if (item != &sign.base) fake.jukebox = &jukebox.base;
            var world: World = .{ .rand = .init(0), .hooks = .{ .ptr = &fake, .vtable = &vtable } };
            world.multiplayer_world = r.arg(bool, 7);
            world.singleplayer_world = r.arg(bool, 7);
            var player: mc.EntityPlayer = .{};
            player.base.base.rotation_yaw = r.arg(f32, 10);
            var stack: mc.ItemStack = .init(item.shifted_index, r.arg(i32, 11), 0);
            Item.itemRand.setSeed(r.arg(i64, 12));
            const result = oop.virtual(Item, "onItemUse", item, .{ &stack, &player, &world, fake.cx, fake.cy, fake.cz, r.arg(i32, 4) });
            try r.expect(bool, 0, result);
            try r.expect(i32, 1, stack.stack_size);
            try r.expect(i32, 2, stack.getItemDamage());
            try r.expect(i32, 3, jukebox.record);
            try r.expect([]const u8, 4, if (fake.length == 0) "-" else fake.log[0..fake.length]);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
