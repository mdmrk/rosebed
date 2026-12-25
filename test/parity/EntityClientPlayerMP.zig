const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Entity = mc.Entity;
const Player = mc.EntityPlayer;
const PlayerSP = mc.EntityPlayerSP;
const Handler = mc.NetClientHandler;
const Screen = mc.GuiScreen;
const Sleep = mc.GuiSleepMP;
const World = mc.World;
const Block = mc.Block;

const gpa = std.testing.allocator;

var sent: std.Io.Writer.Allocating = undefined;
var shown: []const u8 = "none";
var repeat_events = false;

var net: *mc.NetworkManager = undefined;

fn display(_: *mc.Minecraft, screen: ?*Screen) anyerror!void {
    shown = if (screen == null) "null" else "other";
}

fn repeat(on: bool) void {
    repeat_events = on;
}

fn getBlockId(_: *anyopaque, x: i32, y: i32, z: i32) i32 {
    const h = @mod(x *% 31 +% y *% 17 +% z *% 7 +% x *% z, 12);
    return if (h < 5) 1 else if (h == 5) 20 else if (h == 6) 44 else 0;
}

fn getSpawnPoint(_: *anyopaque) mc.ChunkCoordinates {
    return .init(3, 70, -5);
}

fn expectSent(r: *const fixture.Record, i: usize) !void {
    for (net.data_packets.items) |packet| {
        try mc.NetworkManager.Packet.writePacket(packet, &sent.writer);
        packet.release();
    }
    net.data_packets.clearRetainingCapacity();
    try r.expectHashBytes(i, sent.written());
    sent.clearRetainingCapacity();
}

test "the client's player and the sleeping screen behave as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    mc.Material.clinit();
    const saved_blocks = Block.blocksList;
    defer Block.blocksList = saved_blocks;
    Block.blocksList = @splat(null);
    mc.Blocks.clinit();

    const old_repeat = mc.Minecraft.lwjgl.enableRepeatEvents;
    defer mc.Minecraft.lwjgl.enableRepeatEvents = old_repeat;
    mc.Minecraft.lwjgl.enableRepeatEvents = &repeat;

    sent = .init(gpa);
    defer sent.deinit();
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    const a = arena.allocator();

    var hooks: World.Hooks.VTable = undefined;
    hooks.getBlockId = getBlockId;
    var spawn: World.SpawnHooks.VTable = undefined;
    spawn.getSpawnPoint = getSpawnPoint;
    var anything: u8 = 0;
    var world: World = .{ .rand = .init(0), .gpa = a, .multiplayer_world = true };
    world.hooks = .{ .ptr = &anything, .vtable = &hooks };
    world.spawn_hooks = .{ .ptr = &anything, .vtable = &spawn };

    var game: mc.Minecraft = .{ .gpa = a, .display_gui_screen_override = &display };
    var reader: std.Io.Reader = .fixed("");
    var writer: std.Io.Writer.Discarding = .init(&.{});
    const handler = try Handler.initStreams(gpa, std.testing.io, &game, &reader, &writer.writer);
    defer handler.deinit();
    net = handler.net_manager;

    const session: mc.Session = .init("Tester", "");
    const p = try a.create(mc.EntityClientPlayerMP);
    try p.init(&game, &world, &session, handler);
    const sp: *PlayerSP = &p.base;
    const player: *Player = &sp.base;
    const living = &player.base;
    const e = oop.cast(Entity, p);
    e.entity_id = 42;
    var input: mc.MovementInput = .init();
    sp.movement_input = &input;
    game.the_player = player;
    var boat: Entity = .{};
    var held: mc.ItemStack = .init(1, 1, 0);

    var gui: Sleep = .init();
    defer gui.deinit(a);

    var it = fixture.iter(@embedFile("fixtures/EntityClientPlayerMP.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        shown = "none";
        if (r.is("new")) {
            try r.expect(f64, 0, e.pos_x);
            try r.expect(f64, 1, e.pos_y);
            try r.expect(f64, 2, e.pos_z);
            try std.testing.expectEqualStrings(r.ret([]const u8, 3), player.username);
            try std.testing.expectEqualStrings(r.ret([]const u8, 4), e.skin_url.?);
            try r.expect(i32, 5, player.dimension);
        } else if (r.is("tick")) {
            e.pos_x = r.arg(f64, 0);
            e.pos_y = r.arg(f64, 1);
            e.pos_z = r.arg(f64, 2);
            e.bounding_box.min_y = r.arg(f64, 3);
            e.rotation_yaw = r.arg(f32, 4);
            e.rotation_pitch = r.arg(f32, 5);
            e.motion_x = r.arg(f64, 6);
            e.motion_z = r.arg(f64, 7);
            e.on_ground = r.arg(bool, 8);
            e.riding_entity = if (r.arg(bool, 9)) &boat else null;
            input.sneak = r.arg(bool, 10);
            p.func_4056_N();
            try expectSent(r, 0);
        } else if (r.is("setHealth")) {
            e.riding_entity = null;
            e.hearts_life = r.arg(i32, 1);
            oop.virtual(PlayerSP, "setHealth", sp, .{r.arg(i32, 0)});
            try r.expect(i32, 0, living.health);
            try r.expect(i32, 1, living.prev_health);
            try r.expect(i32, 2, e.hearts_life);
            try r.expect(i32, 3, living.hurt_time);
            try r.expect(i32, 4, living.max_hurt_time);
        } else if (r.is("heal")) {
            living.health = 7;
            oop.virtual(mc.EntityLiving, "heal", living, .{r.arg(i32, 0)});
            try r.expect(i32, 0, living.health);
            try r.expect(bool, 1, oop.virtual(Entity, "attackEntityFrom", e, .{ null, 3 }));
            try r.expect(i32, 2, living.health);
        } else if (r.is("push")) {
            e.motion_x = 3.0;
            e.motion_y = 4.0;
            e.motion_z = 5.0;
            try r.expect(bool, 0, oop.virtual(Entity, "pushOutOfBlocks", e, .{ r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2) }));
            try r.expect(f64, 1, e.motion_x);
            try r.expect(f64, 2, e.motion_y);
            try r.expect(f64, 3, e.motion_z);
        } else if (r.is("action")) {
            input.sneak = r.arg(bool, 0);
            input.jump = r.arg(bool, 1);
            input.move_strafe = r.arg(f32, 2);
            input.move_forward = r.arg(f32, 3);
            player.sleeping = r.arg(bool, 4);
            oop.virtual(Player, "updatePlayerActionState", player, .{});
            try r.expect(f32, 0, living.move_strafing);
            try r.expect(f32, 1, living.move_forward);
            try r.expect(bool, 2, living.is_jumping);
            try r.expect(bool, 3, oop.virtual(Entity, "isSneaking", e, .{}));
        } else if (r.is("nbt")) {
            player.sleeping = false;
            input.sneak = false;
            const tag = try mc.NBTTagCompound.init(a);
            player.score = r.arg(i32, 0);
            oop.virtual(Entity, "writeEntityToNBT", e, .{tag});
            player.score = 5;
            oop.virtual(Entity, "readEntityFromNBT", e, .{tag});
            try r.expect(i32, 0, tag.getInteger("Score"));
            try r.expect(i32, 1, player.score);
        } else if (r.is("respawn")) {
            player.dimension = r.arg(i32, 0);
            oop.virtual(Player, "respawnPlayer", player, .{});
            try expectSent(r, 0);
        } else if (r.is("drop")) {
            oop.virtual(Player, "dropCurrentItem", player, .{});
            try expectSent(r, 0);
        } else if (r.is("swing")) {
            oop.virtual(Player, "swingItem", player, .{});
            try expectSent(r, 0);
        } else if (r.is("chat")) {
            try oop.virtual(PlayerSP, "sendChatMessage", sp, .{r.arg([]const u8, 0)});
            try expectSent(r, 0);
        } else if (r.is("close")) {
            player.crafting_inventory = player.inventory_slots;
            player.crafting_inventory.?.window_id = r.arg(i32, 0);
            player.inventory.setItemStack(&held);
            oop.virtual(Player, "closeScreen", player, .{});
            try expectSent(r, 0);
            try r.expect(bool, 1, player.inventory.getItemStack() == null);
            try std.testing.expectEqualStrings(r.ret([]const u8, 2), shown);
        } else if (r.is("sleepInit")) {
            const screen = oop.cast(Screen, &gui);
            try screen.setWorldAndResolution(&game, r.arg(i32, 0), r.arg(i32, 1));
            try r.expect(i32, 0, @intCast(screen.control_list.items.len));
            const button = screen.control_list.items[0];
            try r.expect(i32, 1, button.id);
            try r.expect(i32, 2, button.x_position);
            try r.expect(i32, 3, button.y_position);
            try std.testing.expectEqualStrings(r.ret([]const u8, 4), button.display_string);
            try r.expect(bool, 5, repeat_events);
        } else if (r.is("sleepKey")) {
            try oop.virtual(Screen, "keyTyped", oop.cast(Screen, &gui), .{ @as(u16, @intCast(r.arg(i32, 0))), r.arg(i32, 1) });
            const message = try std.unicode.wtf16LeToWtf8Alloc(a, gui.base.message.items);
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), message);
            try expectSent(r, 1);
            try std.testing.expectEqualStrings(r.ret([]const u8, 2), shown);
        } else if (r.is("sleepAction")) {
            var button: mc.GuiButton = .init(r.arg(i32, 0), 0, 0, "x");
            try oop.virtual(Screen, "actionPerformed", oop.cast(Screen, &gui), .{&button});
            try expectSent(r, 0);
        } else if (r.is("sleepClose")) {
            try oop.virtual(Screen, "onGuiClosed", oop.cast(Screen, &gui), .{});
            try r.expect(bool, 0, repeat_events);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
