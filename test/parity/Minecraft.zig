const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Minecraft = mc.Minecraft;

fn text(tok: []const u8) []const u8 {
    return tok["s:".len..];
}

fn getBlockId(ptr: *anyopaque, _: i32, _: i32, _: i32) i32 {
    const cell: *const i32 = @ptrCast(@alignCast(ptr));
    return cell.*;
}

var block_hit_effects: i32 = 0;

fn countBlockHit(_: *Minecraft.EffectRenderer, _: i32, _: i32, _: i32, _: i32) void {
    block_hit_effects += 1;
}

const effect_hooks: Minecraft.EffectRenderer.Hooks = .{ .addBlockHitEffects = countBlockHit };

test "the game class answers as b1.7.3 does without a window" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const home = try std.fmt.allocPrint(gpa, ".zig-cache/tmp/{s}", .{&tmp.sub_path});
    defer gpa.free(home);

    const saved_name = Minecraft.os_name;
    const saved_home = Minecraft.user_home;
    const saved_instance = Minecraft.the_minecraft;
    defer {
        Minecraft.os_name = saved_name;
        Minecraft.user_home = saved_home;
        Minecraft.the_minecraft = saved_instance;
    }
    Minecraft.user_home = home;

    var settings: mc.GameSettings = undefined;
    var sounds: mc.SoundManager = .init(gpa);
    defer sounds.deinit();
    var world: mc.World = .{ .rand = .init(0) };
    var cell: i32 = 0;
    var vtable: mc.World.Hooks.VTable = undefined;
    vtable.getBlockId = getBlockId;
    world.hooks = .{ .ptr = &cell, .vtable = &vtable };
    var player: mc.EntityPlayer = .{};
    var stacks: [9]mc.ItemStack = undefined;
    for (&stacks, [9]i32{ 1, 3, 2, 44, 43, 7, 35, 4, 5 }, 0..) |*stack, id, i| {
        stack.* = .init(id, 1, 0);
        player.inventory.main_inventory[i] = stack;
    }
    var game: Minecraft = .{ .snd_manager = &sounds };
    var controller: mc.PlayerController = .init(&game);
    var hit: mc.MovingObjectPosition = .{ .type_of_hit = .tile, .hit_vec = .createVectorHelper(0, 0, 0) };

    var it = fixture.iter(@embedFile("fixtures/Minecraft.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("getOs")) {
            Minecraft.os_name = text(r.args[0]);
            try r.expect(i32, 0, @backingInt(Minecraft.getOs()));
        } else if (r.is("getAppDir")) {
            Minecraft.os_name = text(r.args[0]);
            const dir = try Minecraft.getAppDir(gpa, io, "game");
            defer gpa.free(dir);
            try std.testing.expectEqualStrings(text(r.rets[0]), dir[home.len + 1 ..]);
            try std.Io.Dir.cwd().access(io, dir, .{});
        } else if (r.is("lineIsCommand")) {
            try r.expect(bool, 0, game.lineIsCommand(text(r.args[0])));
        } else if (r.is("flags")) {
            const bits = r.arg(i32, 0);
            if (bits < 0) {
                Minecraft.the_minecraft = null;
            } else {
                settings = .initEmpty();
                settings.hide_gui = (bits & 1) != 0;
                settings.fancy_graphics = (bits & 2) != 0;
                settings.ambient_occlusion = (bits & 4) != 0;
                settings.show_debug_info = (bits & 8) != 0;
                game.game_settings = &settings;
                Minecraft.the_minecraft = &game;
            }
            try r.expect(bool, 0, Minecraft.isGuiEnabled());
            try r.expect(bool, 1, Minecraft.isFancyGraphicsEnabled());
            try r.expect(bool, 2, Minecraft.isAmbientOcclusionEnabled());
            try r.expect(bool, 3, Minecraft.isDebugInfoEnabled());
        } else if (r.is("multiplayer")) {
            const stage = r.arg(i32, 0);
            game.the_world = if (stage == 0) null else &world;
            world.multiplayer_world = stage == 2;
            try r.expect(bool, 0, game.isMultiplayerWorld());
        } else if (r.is("installResource")) {
            try game.installResource(text(r.args[0]), "x");
            const counts = [3]i32{ sounds.sound_pool_sounds.number_of_sound_pool_entries, sounds.sound_pool_streaming.number_of_sound_pool_entries, sounds.sound_pool_music.number_of_sound_pool_entries };
            var expected: [3]i32 = undefined;
            try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &expected), &counts);
        } else if (r.is("middle")) {
            game.the_world = &world;
            game.the_player = &player;
            game.player_controller = &controller;
            cell = r.arg(i32, 0);
            game.object_mouse_over = if (cell < 0) null else hit;
            player.inventory.current_item = r.arg(i32, 1);
            game.clickMiddleMouseButton();
            try r.expect(i32, 0, player.inventory.current_item);
        } else if (r.is("dig")) {
            game.player_controller = &controller;
            game.left_click_counter = r.arg(i32, 0);
            const over = r.arg(i32, 3);
            hit.type_of_hit = if (over == 1) .entity else .tile;
            game.object_mouse_over = if (over == 0) null else hit;
            controller.field_1064_b = r.arg(bool, 4);
            game.effect_renderer.hooks = &effect_hooks;
            block_hit_effects = 0;
            game.func_6254_a(r.arg(i32, 1), r.arg(bool, 2));
            try r.expect(i32, 0, game.left_click_counter);
            try r.expect(i32, 1, block_hit_effects);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
