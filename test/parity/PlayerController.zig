const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Controller = mc.PlayerController;
const ControllerSP = mc.PlayerControllerSP;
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

fn expectState(r: *const fixture.Record, result: bool, minecraft: *const mc.Minecraft, controller: *Controller) !void {
    try r.expect(bool, 0, result);
    var state: [9]i32 = @splat(0);
    if (controller.kind == .sp) {
        const sp = oop.cast(ControllerSP, controller);
        state[0..7].* = .{ sp.field_1074_c, sp.field_1073_d, sp.field_1072_e, bits(sp.cur_block_damage), bits(sp.prev_block_damage), bits(sp.field_1069_h), sp.block_hit_wait };
    }
    state[7] = bits(minecraft.ingame_gui.damage_gui_partial_time);
    state[8] = bits(minecraft.render_global.damage_partial_time);
    var want: [16]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[1], &want), &state);
    const player = minecraft.the_player.?;
    const held: [3]i32 = if (player.inventory.getCurrentItem()) |s| .{ s.item_id, s.stack_size, s.getItemDamage() } else .{ 0, 0, 0 };
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[2], &want), &held);
    var text: [2048]i8 = undefined;
    try std.testing.expectEqualStrings(std.mem.sliceAsBytes(fixture.parseArray(i8, r.rets[3], &text)), log.written());
    log.clearRetainingCapacity();
}

test "the single player controller digs and uses items as in b1.7.3" {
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
    var minecraft: mc.Minecraft = undefined;
    var sp: ControllerSP = undefined;
    var plain: Controller = undefined;
    var controller: *Controller = undefined;
    var held: ItemStack = undefined;
    const y: i32 = 70;

    var it = fixture.iter(@embedFile("fixtures/PlayerController.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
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
            player = .{};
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
            minecraft = .{ .the_world = &world, .the_player = &player, .snd_manager = &sounds };
            if (r.arg(bool, 6)) {
                sp = .init(&minecraft);
                controller = &sp.base;
            } else {
                plain = .init(&minecraft);
                controller = &plain;
            }
            try r.expect(f32, 0, oop.virtual(Controller, "getBlockReachDistance", controller, .{}));
            try r.expect(bool, 1, oop.virtual(Controller, "shouldDrawHUD", controller, .{}));
            try r.expect(bool, 2, controller.field_1064_b);
            log.clearRetainingCapacity();
        } else if (r.is("put")) {
            scene.cell(r.arg(i32, 0), r.arg(i32, 1), 0).?.* = .{ r.arg(i32, 2), r.arg(i32, 3) };
        } else if (r.is("removing")) {
            oop.virtual(Controller, "sendBlockRemoving", controller, .{ r.arg(i32, 0), y, 0, r.arg(i32, 1) });
            try expectState(r, false, &minecraft, controller);
        } else if (r.is("click")) {
            oop.virtual(Controller, "clickBlock", controller, .{ r.arg(i32, 0), y, 0, r.arg(i32, 1) });
            try expectState(r, false, &minecraft, controller);
        } else if (r.is("removed")) {
            const result = oop.virtual(Controller, "sendBlockRemoved", controller, .{ r.arg(i32, 0), y, 0, r.arg(i32, 1) });
            try expectState(r, result, &minecraft, controller);
        } else if (r.is("update")) {
            oop.virtual(Controller, "updateController", controller, .{});
            try expectState(r, false, &minecraft, controller);
        } else if (r.is("partial")) {
            oop.virtual(Controller, "setPartialTime", controller, .{r.arg(f32, 0)});
            try expectState(r, false, &minecraft, controller);
        } else if (r.is("reset")) {
            oop.virtual(Controller, "resetBlockRemoving", controller, .{});
            try expectState(r, false, &minecraft, controller);
        } else if (r.is("place")) {
            const result = oop.virtual(Controller, "sendPlaceBlock", controller, .{ &player, &world, player.inventory.getCurrentItem(), r.arg(i32, 0), y, 0, r.arg(i32, 1) });
            try expectState(r, result, &minecraft, controller);
        } else if (r.is("use")) {
            const result = oop.virtual(Controller, "sendUseItem", controller, .{ &player, &world, player.inventory.getCurrentItem().? });
            try expectState(r, result, &minecraft, controller);
        } else if (r.is("flip")) {
            player.base.base.rotation_yaw = 12.5;
            oop.virtual(Controller, "flipPlayer", controller, .{&player});
            oop.virtual(Controller, "func_717_a", controller, .{&world});
            oop.virtual(Controller, "func_6473_b", controller, .{&player});
            try r.expect(f32, 0, player.base.base.rotation_yaw);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
