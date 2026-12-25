const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Controller = mc.PlayerController;
const ControllerMP = mc.PlayerControllerMP;
const Handler = mc.NetClientHandler;
const SoundManager = mc.SoundManager;
const World = mc.World;
const Item = mc.Item;
const ItemStack = mc.ItemStack;
const Block = mc.Block;
const Blocks = mc.Blocks;

var log: std.Io.Writer.Allocating = undefined;

fn print(comptime format: []const u8, args: anytype) void {
    log.writer.print(format, args) catch @panic("OOM");
}

fn bits(value: f32) i32 {
    return @bitCast(value);
}

fn onStat(_: *mc.EntityPlayer, stat: ?*mc.StatBase, count: i32) void {
    print("t {d} {d};", .{ if (stat) |s| s.stat_id else -1, count });
}

fn onAttack(_: *mc.Entity, _: ?*mc.Entity, damage: i32) bool {
    print("h {d};", .{damage});
    return false;
}

const Net = struct {
    fn read(_: *Handler) anyerror!void {}
    fn refused(_: *Handler, packet: *mc.NetworkManager.Packet) void {
        packet.release();
    }
    fn add(_: *Handler, packet: *mc.NetworkManager.Packet) void {
        var buf: [64]u8 = undefined;
        var w: std.Io.Writer = .fixed(&buf);
        packet.writePacketData(&w) catch @panic("write");
        print("p {d} {x};", .{ packet.getPacketId(), w.buffered() });
        packet.release();
    }
    const overrides: Handler.Overrides = .{ .processReadPackets = read, .func_28117_a = refused, .addToSendQueue = add };
};

/// Records what reaches the sound system: a source with its pitch and volume, or the music check.
const Speaker = struct {
    var source: SoundManager.SoundSystem.Source = undefined;
    var pitch: f32 = 0;

    fn newSource(_: *anyopaque, s: SoundManager.SoundSystem.Source) void {
        source = s;
    }
    fn setPitch(_: *anyopaque, _: []const u8, value: f32) void {
        pitch = value;
    }
    fn setVolume(_: *anyopaque, _: []const u8, value: f32) void {
        // "step/stone.ogg" was asked for as "step.stone".
        const id = source.identifier;
        print("o step.{s} {d} {d} {d} {d} {d};", .{ id[5 .. id.len - 4], bits(source.x), bits(source.y), bits(source.z), bits(value), bits(pitch) });
    }
    fn play(_: *anyopaque, _: []const u8) void {}
    fn playing(_: *anyopaque, _: []const u8) bool {
        print("u;", .{});
        return true;
    }
};

/// A row of six blocks, and the cell at the player's eyes.
const Scene = struct {
    cells: [7][2]i32 = @splat(.{ 0, 0 }),

    fn from(p: *anyopaque) *Scene {
        return @ptrCast(@alignCast(p));
    }

    fn cell(self: *Scene, x: i32, y: i32, z: i32) ?*[2]i32 {
        if (x == 0 and y == 64 and z == 0) return &self.cells[6];
        if (z != 0 or x < 0 or x >= 6 or y != 70) return null;
        return &self.cells[@intCast(x)];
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
    fn playAuxSFX(_: *anyopaque, event: i32, x: i32, y: i32, z: i32, data: i32) void {
        print("y {d} {d} {d} {d} {d};", .{ event, x, y, z, data });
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

fn expectState(r: *const fixture.Record, result: bool, minecraft: *const mc.Minecraft, mp: *const ControllerMP) !void {
    try r.expect(bool, 0, result);
    const state = [11]i32{ mp.current_block_x, mp.current_block_y, mp.current_block_z, bits(mp.cur_block_damage), bits(mp.prev_block_damage), bits(mp.field_9441_h), mp.block_hit_delay, @intFromBool(mp.is_hitting_block), mp.current_player_item, bits(minecraft.ingame_gui.damage_gui_partial_time), bits(minecraft.render_global.damage_partial_time) };
    var want: [16]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[1], &want), &state);
    var hotbar: [12]i32 = @splat(0);
    for (0..4) |i| {
        if (minecraft.the_player.?.inventory.main_inventory[i]) |s| hotbar[i * 3 ..][0..3].* = .{ s.item_id, s.stack_size, s.getItemDamage() };
    }
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[2], &want), &hotbar);
    var text: [4096]i8 = undefined;
    try std.testing.expectEqualStrings(std.mem.sliceAsBytes(fixture.parseArray(i8, r.rets[3], &text)), log.written());
    log.clearRetainingCapacity();
}

fn printStack(name: u8, stack: ?ItemStack) void {
    if (stack) |s| print("{c} {d} {d};", .{ name, s.item_id, s.stack_size }) else print("{c} -;", .{name});
}

test "the multiplayer controller digs, uses and reports as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var net_arena: std.heap.ArenaAllocator = .init(gpa);
    defer net_arena.deinit();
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

    var options: mc.GameSettings = undefined;
    options.sound_volume = 1.0;
    options.music_volume = 1.0;
    var sounds: SoundManager = .init(gpa);
    defer sounds.deinit();
    sounds.options = &options;
    for ([_][]const u8{ "stone", "wood", "gravel", "grass", "cloth", "sand" }) |name| {
        var buf: [32]u8 = undefined;
        const file = try std.fmt.bufPrint(&buf, "step/{s}.ogg", .{name});
        try sounds.addSound(file, file);
    }
    var sound_vtable = SoundManager.SoundSystem.silent.vtable.*;
    sound_vtable.newSource = Speaker.newSource;
    sound_vtable.setPitch = Speaker.setPitch;
    sound_vtable.setVolume = Speaker.setVolume;
    sound_vtable.play = Speaker.play;
    sound_vtable.playing = Speaker.playing;
    var context: u8 = 0;
    const saved_loaded = SoundManager.loaded;
    const saved_system = SoundManager.snd_system;
    defer SoundManager.loaded = saved_loaded;
    defer SoundManager.snd_system = saved_system;
    SoundManager.loaded = true;
    SoundManager.snd_system = .{ .ptr = &context, .vtable = &sound_vtable };

    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = Scene.getBlockId;
    vtable.getBlockMetadata = Scene.getBlockMetadata;
    vtable.setBlockWithNotify = Scene.setBlockWithNotify;
    vtable.setBlockMetadataWithNotify = Scene.setBlockMetadataWithNotify;
    vtable.playAuxSFX = Scene.playAuxSFX;
    vtable.playAuxSFXFrom = Scene.playAuxSFXFrom;
    vtable.playSoundAtEntity = Scene.playSoundAtEntity;
    vtable.entityJoinedWorld = Scene.joined;

    var scene: Scene = .{};
    var world: World = undefined;
    var player: mc.EntityPlayer = undefined;
    var minecraft: mc.Minecraft = .{};
    var box: mc.Container = undefined;
    var mp: ControllerMP = undefined;
    const controller: *Controller = &mp.base;
    var held: [4]ItemStack = undefined;
    const y: i32 = 70;

    var reader: std.Io.Reader = .fixed("");
    var writer: std.Io.Writer.Discarding = .init(&.{});
    const handler = try Handler.initStreams(net_arena.allocator(), std.testing.io, &minecraft, &reader, &writer.writer);
    handler.overrides = &Net.overrides;

    var it = fixture.iter(@embedFile("fixtures/PlayerControllerMP.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("scene")) {
            _ = arena.reset(.retain_capacity);
            scene = .{};
            if (r.arg(bool, 2)) scene.cells[6] = .{ 9, 0 };
            world = .{ .rand = .init(r.arg(i64, 0)), .gpa = arena.allocator() };
            world.hooks = .{ .ptr = &scene, .vtable = &vtable };
            // Only the spawn point is asked for.
            var info: mc.WorldInfo = undefined;
            info.spawn_x = 0;
            info.spawn_y = 64;
            info.spawn_z = 0;
            world.world_info = &info;
            player = .{};
            player.init(.player, &world);
            player.stat_hook = onStat;
            const entity = &player.base.base;
            entity.entity_id = 7;
            entity.pos_x = 0.5;
            entity.pos_y = 64.0;
            entity.pos_z = 0.5;
            entity.y_offset = 0.0;
            entity.on_ground = r.arg(bool, 1);
            // As the unconstructed Java player has it.
            player.base.health = 0;
            var buf: [12]i32 = undefined;
            const hotbar = fixture.parseArray(i32, r.args[3], &buf);
            for (0..4) |i| {
                if (hotbar[i * 3] == 0) continue;
                held[i] = .init(hotbar[i * 3], hotbar[i * 3 + 1], hotbar[i * 3 + 2]);
                player.inventory.main_inventory[i] = &held[i];
            }
            box = .init(arena.allocator());
            for (0..4) |i| box.addNewSlot(mc.Slot.init(.from(mc.InventoryPlayer, &player.inventory), @intCast(i), 0, 0));
            player.inventory_slots = &box;
            player.crafting_inventory = &box;
            minecraft = .{ .the_world = &world, .the_player = &player, .snd_manager = &sounds };
            mp = .init(&minecraft, handler);
            try r.expect(f32, 0, oop.virtual(Controller, "getBlockReachDistance", controller, .{}));
            try r.expect(bool, 1, oop.virtual(Controller, "shouldDrawHUD", controller, .{}));
            try r.expect(bool, 2, controller.field_1064_b);
            log.clearRetainingCapacity();
        } else if (r.is("put")) {
            scene.cell(r.arg(i32, 0), y, 0).?.* = .{ r.arg(i32, 1), r.arg(i32, 2) };
        } else if (r.is("removing")) {
            oop.virtual(Controller, "sendBlockRemoving", controller, .{ r.arg(i32, 0), y, 0, r.arg(i32, 1) });
            try expectState(r, false, &minecraft, &mp);
        } else if (r.is("click")) {
            oop.virtual(Controller, "clickBlock", controller, .{ r.arg(i32, 0), y, 0, r.arg(i32, 1) });
            try expectState(r, false, &minecraft, &mp);
        } else if (r.is("removed")) {
            const result = oop.virtual(Controller, "sendBlockRemoved", controller, .{ r.arg(i32, 0), y, 0, r.arg(i32, 1) });
            try expectState(r, result, &minecraft, &mp);
        } else if (r.is("update")) {
            oop.virtual(Controller, "updateController", controller, .{});
            try expectState(r, false, &minecraft, &mp);
        } else if (r.is("partial")) {
            oop.virtual(Controller, "setPartialTime", controller, .{r.arg(f32, 0)});
            try expectState(r, false, &minecraft, &mp);
        } else if (r.is("reset")) {
            oop.virtual(Controller, "resetBlockRemoving", controller, .{});
            try expectState(r, false, &minecraft, &mp);
        } else if (r.is("place")) {
            const result = oop.virtual(Controller, "sendPlaceBlock", controller, .{ &player, &world, player.inventory.getCurrentItem(), r.arg(i32, 0), y, 0, r.arg(i32, 1) });
            try expectState(r, result, &minecraft, &mp);
        } else if (r.is("use")) {
            const result = oop.virtual(Controller, "sendUseItem", controller, .{ &player, &world, player.inventory.getCurrentItem().? });
            try expectState(r, result, &minecraft, &mp);
        } else if (r.is("item")) {
            player.inventory.current_item = r.arg(i32, 0);
        } else if (r.is("attack") or r.is("interact")) {
            var target: mc.Entity = .{};
            target.init(.plain, &world);
            target.entity_id = r.arg(i32, 0);
            target.attack_hook = onAttack;
            if (r.is("attack")) {
                oop.virtual(Controller, "attackEntity", controller, .{ &player, &target });
            } else {
                oop.virtual(Controller, "interactWithEntity", controller, .{ &player, &target });
            }
            try expectState(r, false, &minecraft, &mp);
        } else if (r.is("window")) {
            const got = oop.virtual(Controller, "func_27174_a", controller, .{ r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(bool, 3), &player });
            printStack('g', got);
            printStack('c', if (player.inventory.getItemStack()) |s| s.* else null);
            try expectState(r, false, &minecraft, &mp);
        } else if (r.is("closeWindow")) {
            oop.virtual(Controller, "func_20086_a", controller, .{ r.arg(i32, 0), &player });
            try expectState(r, player.crafting_inventory == &box, &minecraft, &mp);
        } else if (r.is("flip")) {
            player.base.base.rotation_yaw = 12.5;
            oop.virtual(Controller, "flipPlayer", controller, .{&player});
            oop.virtual(Controller, "func_717_a", controller, .{&world});
            try r.expect(f32, 0, player.base.base.rotation_yaw);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
