const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Manager = mc.ItemInWorldManager;
const World = mc.World;
const Item = mc.Item;
const ItemStack = mc.ItemStack;
const Block = mc.Block;
const Blocks = mc.Blocks;

var log: std.Io.Writer.Allocating = undefined;

fn print(comptime format: []const u8, args: anytype) void {
    log.writer.print(format, args) catch @panic("OOM");
}

fn onStat(_: *mc.EntityPlayer, stat: ?*mc.StatBase, count: i32) void {
    print("t {d} {d};", .{ if (stat) |s| s.stat_id else -1, count });
}

/// Two rows of six blocks, and the cell at the player's eyes.
const Scene = struct {
    cells: [13][2]i32 = @splat(.{ 0, 0 }),

    fn from(p: *anyopaque) *Scene {
        return @ptrCast(@alignCast(p));
    }

    fn cell(self: *Scene, x: i32, y: i32, z: i32) ?*[2]i32 {
        if (x == 0 and y == 64 and z == 0) return &self.cells[12];
        if (z != 0 or x < 0 or x >= 6 or (y != 70 and y != 71)) return null;
        return &self.cells[@intCast(x + (y - 70) * 6)];
    }

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return if (from(p).cell(x, y, z)) |c| c[0] else 0;
    }
    fn getBlockMetadata(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return if (from(p).cell(x, y, z)) |c| c[1] else 0;
    }
    fn setBlockWithNotify(p: *anyopaque, x: i32, y: i32, z: i32, id: i32) bool {
        print("s {d} {d} {d} {d};", .{ x, y, z, id });
        if (getBlockId(p, x, y, z) == id) return false;
        if (from(p).cell(x, y, z)) |c| c.* = .{ id, 0 };
        return true;
    }
    fn setBlockMetadataWithNotify(p: *anyopaque, x: i32, y: i32, z: i32, meta: i32) void {
        print("m {d} {d} {d} {d};", .{ x, y, z, meta });
        if (from(p).cell(x, y, z)) |c| c[1] = meta;
    }
    fn playAuxSFXFrom(_: *anyopaque, player: ?*mc.EntityPlayer, event: i32, x: i32, y: i32, z: i32, data: i32) void {
        print("x {d} {d} {d} {d} {d} {d};", .{ @intFromBool(player != null), event, x, y, z, data });
    }
    fn playSoundAtEntity(_: *anyopaque, _: *mc.Entity, name: []const u8, _: f32, _: f32) void {
        print("a {s};", .{name});
    }
    fn joined(_: *anyopaque, e: *mc.Entity) bool {
        const item = oop.cast(mc.EntityItem, e);
        print("j {d} {d} {d};", .{ item.item.item_id, item.item.stack_size, item.item.getItemDamage() });
        return true;
    }
};

fn sendPacket(_: *anyopaque, packet: *mc.NetworkManager.Packet) anyerror!void {
    const change: *mc.Packet53BlockChange = @fieldParentPtr("base", packet);
    print("p {d} {d} {d} {d} {d};", .{ change.x_position, change.y_position, change.z_position, change.type, change.metadata });
}

fn expectState(r: *const fixture.Record, result: bool, m: *const Manager, player: *mc.EntityPlayer) !void {
    try r.expect(bool, 0, result);
    const state = [_]i32{
        m.field_22055_d, m.field_22054_g, m.field_22053_h, m.field_22052_i, m.field_22051_j,
        m.field_22049_l, m.field_22048_m, m.field_22047_n, m.field_22046_o, @intFromBool(m.field_22050_k),
    };
    var want: [16]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[1], &want), &state);
    const held: [3]i32 = if (player.inventory.getCurrentItem()) |s| .{ s.item_id, s.stack_size, s.getItemDamage() } else .{ 0, 0, 0 };
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[2], &want), &held);
    var text: [2048]i8 = undefined;
    try std.testing.expectEqualStrings(std.mem.sliceAsBytes(fixture.parseArray(i8, r.rets[3], &text)), log.written());
    log.clearRetainingCapacity();
}

test "digging and using items go as on the b1.7.3 server" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    log = .init(gpa);
    defer log.deinit();

    mc.Material.clinit();
    const saved_blocks = Block.blocksList;
    defer Block.blocksList = saved_blocks;
    Block.blocksList = @splat(null);
    Blocks.clinit();
    const saved_items = Item.itemsList;
    defer Item.itemsList = saved_items;
    Item.itemsList = @splat(null);
    // The items the scenes hold, as Item.<clinit> makes them.
    var items: std.heap.ArenaAllocator = .init(gpa);
    defer items.deinit();
    const spade = try items.allocator().create(mc.ItemSpade);
    spade.init(0, .iron);
    const iron_pickaxe = try items.allocator().create(mc.ItemPickaxe);
    iron_pickaxe.init(1, .iron);
    const axe = try items.allocator().create(mc.ItemAxe);
    axe.init(2, .iron);
    const apple = try items.allocator().create(mc.ItemFood);
    apple.init(4, 4, false);
    const sword = try items.allocator().create(mc.ItemSword);
    sword.init(11, .iron);
    const stick = try items.allocator().create(Item);
    stick.init(.plain, 24);
    const bowl = try items.allocator().create(Item);
    bowl.init(.plain, 25);
    const soup = try items.allocator().create(mc.ItemSoup);
    soup.init(26, 10);
    const gold_pickaxe = try items.allocator().create(mc.ItemPickaxe);
    gold_pickaxe.init(29, .gold);
    const shears = try items.allocator().create(mc.ItemShears);
    shears.init(103);
    mc.StatList.reset();
    defer mc.StatList.reset();
    mc.StatList.func_27360_a();
    mc.StatList.func_25151_b();
    mc.StatList.func_25154_a();

    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = Scene.getBlockId;
    vtable.getBlockMetadata = Scene.getBlockMetadata;
    vtable.setBlockWithNotify = Scene.setBlockWithNotify;
    vtable.setBlockMetadataWithNotify = Scene.setBlockMetadataWithNotify;
    vtable.playAuxSFXFrom = Scene.playAuxSFXFrom;
    vtable.playSoundAtEntity = Scene.playSoundAtEntity;
    vtable.entityJoinedWorld = Scene.joined;

    var scene: Scene = .{};
    var world: World = undefined;
    var player_mp: Manager.EntityPlayerMP = undefined;
    var manager: Manager = undefined;
    var handler_context: u8 = 0;
    var held: ItemStack = undefined;

    var it = fixture.iter(@embedFile("fixtures/ItemInWorldManager.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        const player = &player_mp.base;
        if (r.is("scene")) {
            _ = arena.reset(.retain_capacity);
            scene = .{};
            if (r.arg(bool, 2)) scene.cells[12] = .{ 9, 0 };
            world = .{ .rand = .init(r.arg(i64, 0)), .gpa = arena.allocator() };
            world.hooks = .{ .ptr = &scene, .vtable = &vtable };
            // Only the spawn point is asked for.
            var info: mc.WorldInfo = undefined;
            info.spawn_x = 0;
            info.spawn_y = 64;
            info.spawn_z = 0;
            world.world_info = &info;
            player_mp = .{ .player_net_server_handler = .{ .ptr = &handler_context, .sendPacketFn = sendPacket } };
            player.init(.player, &world);
            player.stat_hook = onStat;
            const entity = &player.base.base;
            entity.pos_x = 0.5;
            entity.pos_y = 64.0;
            entity.pos_z = 0.5;
            entity.y_offset = 0.0;
            entity.on_ground = r.arg(bool, 1);
            // As the unconstructed Java player has it.
            player.base.health = 0;
            if (r.arg(i32, 3) != 0) {
                held = .init(r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5));
                player.inventory.main_inventory[0] = &held;
            }
            manager = .init(&world);
            manager.this_player = player;
            log.clearRetainingCapacity();
        } else if (r.is("put")) {
            scene.cell(r.arg(i32, 0), r.arg(i32, 1), 0).?.* = .{ r.arg(i32, 2), r.arg(i32, 3) };
        } else if (r.is("tick")) {
            try manager.func_328_a();
            try expectState(r, false, &manager, player);
        } else if (r.is("click")) {
            try manager.func_324_a(r.arg(i32, 0), 70, 0, r.arg(i32, 1));
            try expectState(r, false, &manager, player);
        } else if (r.is("finish")) {
            try manager.func_22045_b(r.arg(i32, 0), 70, 0);
            try expectState(r, false, &manager, player);
        } else if (r.is("remove")) {
            try expectState(r, manager.removeBlock(r.arg(i32, 0), 70, 0), &manager, player);
        } else if (r.is("break")) {
            try expectState(r, try manager.func_325_c(r.arg(i32, 0), 70, 0), &manager, player);
        } else if (r.is("activate")) {
            const result = manager.activeBlockOrUseItem(player, &world, player.inventory.getCurrentItem(), r.arg(i32, 0), 70, 0, r.arg(i32, 1));
            try expectState(r, result, &manager, player);
        } else if (r.is("use")) {
            const result = manager.func_6154_a(player, &world, player.inventory.getCurrentItem().?);
            try expectState(r, result, &manager, player);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
