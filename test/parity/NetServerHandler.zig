const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Block = mc.Block;
const Blocks = mc.Blocks;
const Entity = mc.Entity;
const Item = mc.Item;
const ItemStack = mc.ItemStack;
const World = mc.World;
const WorldServer = mc.WorldServer;
const Handler = mc.NetServerHandler;
const Server = mc.MinecraftServer;
const Manager = mc.ServerConfigurationManager;
const NetworkManager = mc.NetworkManager;
const Packet = NetworkManager.Packet;
const EntityPlayerMP = mc.ItemInWorldManager.EntityPlayerMP;

const gpa = std.testing.allocator;

var events: std.Io.Writer.Allocating = undefined;
var net: *NetworkManager = undefined;
var shutdown_noted = false;

fn note(comptime fmt: []const u8, args: anytype) void {
    events.writer.print(fmt ++ "\n", args) catch @panic("OOM");
}

// The connection is told to close before anyone else hears of it.
fn noteShutdown() void {
    if (!shutdown_noted and net.is_server_terminating.load(.acquire)) {
        shutdown_noted = true;
        note("shutdown", .{});
    }
}

fn writeHex(w: *std.Io.Writer, packet: *Packet) !void {
    var bytes: std.Io.Writer.Allocating = .init(gpa);
    defer bytes.deinit();
    try Packet.writePacket(packet, &bytes.writer);
    try w.print("{x}", .{bytes.written()});
}

const fake = struct {
    fn blockAt(x: i32, y: i32, z: i32) i32 {
        if (y < 64 and x < 5) return 1;
        if (x == 2 and z == 0 and (y == 64 or y == 65)) return 1;
        if (x == -3 and y == 64) return 1;
        return 0;
    }
    fn getBlockId(_: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return blockAt(x, y, z);
    }
    fn getBlockMetadata(_: *anyopaque, _: i32, _: i32, _: i32) i32 {
        return 0;
    }
    fn getBlockTileEntity(_: *anyopaque, x: i32, y: i32, z: i32) ?*mc.TileEntity {
        return if (x == 1 and y == 64 and z >= 1 and z <= 2) &signs[@intCast(z - 1)].base else null;
    }
    fn markBlockNeedsUpdate(_: *anyopaque, x: i32, y: i32, z: i32) void {
        note("mark {d} {d} {d}", .{ x, y, z });
    }
    fn entityJoinedWorld(_: *anyopaque, e: *Entity) bool {
        const item = oop.cast(mc.EntityItem, e);
        note("joined {d} {d}", .{ item.item.item_id, item.item.stack_size });
        return true;
    }
    fn playSoundAtEntity(_: *anyopaque, _: *Entity, _: []const u8, _: f32, _: f32) void {}
    fn canBlockBeRainedOn(_: *anyopaque, _: i32, _: i32, _: i32) bool {
        return false;
    }
    fn checkChunksExist(_: *anyopaque, _: i32, _: i32, _: i32, _: i32, _: i32, _: i32) bool {
        return false;
    }
    fn rayTraceBlocks(_: *anyopaque, from: mc.Vec3D, _: mc.Vec3D, _: bool) ?mc.MovingObjectPosition {
        return if (blind) .initTile(0, 0, 0, 0, from) else null;
    }
    fn entitiesNear(_: *anyopaque, _: ?*Entity, _: *mc.AxisAlignedBB) []const *Entity {
        return &.{};
    }
    fn chunkExists(_: *anyopaque, x: i32, z: i32) bool {
        return x >= -1 and x <= 1 and z >= -1 and z <= 1;
    }

    fn toAll(_: *anyopaque, packet: *Packet) anyerror!void {
        noteShutdown();
        try events.writer.writeAll("all ");
        try writeHex(&events.writer, packet);
        try events.writer.writeByte('\n');
    }
    fn toPlayer(_: *anyopaque, name: []const u8, packet: *Packet) anyerror!bool {
        try events.writer.print("to {s} ", .{name});
        try writeHex(&events.writer, packet);
        try events.writer.writeByte('\n');
        return std.ascii.eqlIgnoreCase(name, "Bob");
    }
    fn loggedOut(_: *anyopaque, _: *EntityPlayerMP) anyerror!void {
        noteShutdown();
        note("out", .{});
    }
    fn moved(_: *anyopaque, _: *EntityPlayerMP) anyerror!void {
        note("moved", .{});
    }
    fn update(_: *EntityPlayerMP, full: bool) anyerror!void {
        note("update {}", .{full});
    }
    fn fall(_: *EntityPlayerMP, dy: f64, on_ground: bool) anyerror!void {
        note("fall {d} {}", .{ bits(dy), on_ground });
    }
    fn stat(_: *mc.EntityPlayer, _: ?*mc.StatBase, _: i32) void {}
    fn log(level: Server.Level, message: []const u8) void {
        noteShutdown();
        note("log {s} {s}", .{ if (level == .info) "INFO" else "WARNING", message });
    }
    fn print(line: []const u8) void {
        note("print {s}", .{line});
    }
};

var signs: [2]*mc.TileEntitySign = undefined;
var blind = false;

fn bits(d: f64) i64 {
    return if (std.math.isNan(d)) 0x7ff8000000000000 else @bitCast(d);
}

fn floatBits(f: f32) i32 {
    return if (std.math.isNan(f)) 0x7fc00000 else @bitCast(f);
}

const Scene = struct {
    arena: std.heap.ArenaAllocator,
    info: mc.WorldInfo,
    provider: mc.WorldProvider,
    world: WorldServer,
    worlds: [2]*WorldServer,
    server: Server,
    manager: Manager,
    player: EntityPlayerMP,
    target: Entity,
    mount: Entity,
    handler: ?*Handler = null,

    var hooks_context: u8 = 0;
    var world_vtable: World.Hooks.VTable = undefined;
    var chunk_vtable: mc.IChunkProvider.VTable = undefined;
    var manager_vtable: Manager.Hooks.VTable = undefined;
    const player_hooks: EntityPlayerMP.Hooks = .{
        .func_20057_k = undefined,
        .func_22068_s = undefined,
        .func_28017_a = undefined,
        .func_30001_B = undefined,
        .onUpdateEntity = fake.update,
        .handleFalling = fake.fall,
    };

    fn end(self: *Scene) void {
        if (self.handler) |h| {
            h.deinit();
            self.handler = null;
            self.manager.ops.deinit(gpa);
            self.server.commands.deinit(gpa);
            self.arena.deinit();
        }
    }

    fn start(self: *Scene) !void {
        self.end();
        self.arena = .init(gpa);
        const arena = self.arena.allocator();
        blind = false;
        shutdown_noted = false;

        for (&signs, 0..) |*sign, i| {
            sign.* = try .init(arena);
            sign.*.base.x_coord = 1;
            sign.*.base.y_coord = 64;
            sign.*.base.z_coord = @intCast(i + 1);
        }
        signs[1].setEditable(false);

        self.info = undefined;
        self.info.spawn_x = 0;
        self.info.spawn_y = 64;
        self.info.spawn_z = 0;
        self.provider = .init(arena, .surface);
        self.world = .{
            .base = .{
                .gpa = arena,
                .rand = .init(1),
                .random_seed = 0,
                .kind = .server,
                .world_info = &self.info,
                .provider = &self.provider,
                .hooks = .{ .ptr = &hooks_context, .vtable = &world_vtable },
                .chunk_provider = .{ .ptr = &hooks_context, .vtable = &chunk_vtable },
            },
            .field_20912_e = try .init(arena),
        };
        self.worlds = .{ &self.world, &self.world };
        self.manager = .{ .gpa = gpa, .mc_server = &self.server, .hooks = .{ .ptr = &hooks_context, .vtable = &manager_vtable } };
        self.server = .{ .gpa = gpa, .io = std.testing.io, .world_mngr = &self.worlds, .config_manager = &self.manager };
        self.world.mc_server = &self.server;

        self.player = .{ .player_net_server_handler = undefined, .hooks = &player_hooks };
        const player = &self.player.base;
        player.init(.player, &self.world.base);
        player.username = "Alice";
        player.stat_hook = fake.stat;
        const e = oop.cast(Entity, player);
        e.entity_id = 1;
        e.y_offset = 0.0;
        e.step_height = 0.0;
        e.rotation_yaw = 0;
        e.rotation_pitch = 0;
        e.setPosition(0.5, 64.0, 0.5);
        self.player.item_in_world_manager = .init(&self.world.base);
        self.player.item_in_world_manager.?.this_player = player;

        self.target = .{ .rand = .init(0) };
        self.target.init(.plain, &self.world.base);
        self.target.entity_id = 7;
        self.target.setPosition(0.5, 64.0, 3.0);
        try self.world.field_20912_e.addKey(arena, 7, &self.target);

        net = try gpa.create(NetworkManager);
        net.* = .{ .gpa = gpa, .io = std.testing.io, .socket_input_stream = .init(null), .socket_output_stream = .init(null), .net_handler = undefined };
        self.handler = try Handler.init(gpa, &self.server, net, &self.player);
    }

    fn process(self: *Scene, packet: anytype) void {
        const base = oop.cast(Packet, packet);
        defer base.release();
        base.processPacket(self.handler.?.netHandler());
    }

    fn drain(queue: anytype, out: *std.Io.Writer) !void {
        for (queue.items) |packet| {
            try writeHex(out, packet);
            try out.writeByte('\n');
            packet.release();
        }
        queue.clearRetainingCapacity();
    }

    fn state(self: *Scene, w: *std.Io.Writer) !void {
        const handler = self.handler.?;
        const player = &self.player.base;
        const e = oop.cast(Entity, player);
        try w.print("{d} {d} {d} {d} {d} ", .{ bits(e.pos_x), bits(e.pos_y), bits(e.pos_z), bits(e.motion_x), bits(e.motion_z) });
        try w.print("{d} {d} {} {} ", .{ floatBits(e.rotation_yaw), floatBits(e.rotation_pitch), e.on_ground, e.isSneaking() });
        try w.print("{d} {d} {} {d} ", .{ floatBits(player.base.move_strafing), floatBits(player.base.move_forward), player.base.is_jumping, player.base.entity_age });
        try w.print("{d} {d} {d} {} {d} ", .{ bits(handler.last_pos_x), bits(handler.last_pos_y), bits(handler.last_pos_z), handler.has_moved, handler.player_in_air_time });
        try w.print("{} {}\n{d} {}\n", .{ handler.connection_closed, self.world.field_819_z, player.inventory.current_item, self.target.been_attacked });
        for (0..45) |i| {
            if (player.inventory_slots.?.getSlot(@intCast(i)).getStack()) |s| try w.print("{d}:{d}x{d} ", .{ i, s.item_id, s.stack_size });
        }
        if (player.inventory.getItemStack()) |s| try w.print("cursor:{d}x{d}", .{ s.item_id, s.stack_size });
        const m = &self.player.item_in_world_manager.?;
        try w.print("\n{d} {d} {d} {}\n", .{ m.field_22054_g, m.field_22053_h, m.field_22052_i, m.field_22050_k });
        for (signs) |sign| {
            for (sign.sign_text) |line| try w.print("{s}/", .{line});
            try w.print("{}\n", .{sign.getIsEditAble()});
        }
    }

    fn check(self: *Scene, r: *const fixture.Record) !void {
        const handler = self.handler.?;
        if (handler.handler_error) |e| {
            try std.testing.expectEqual(error.StringIndexOutOfBounds, e);
            handler.handler_error = null;
            note("throw", .{});
        }
        noteShutdown();
        if (std.mem.eql(u8, net.termination_reason, "disconnect.quitting")) {
            note("disconnect {s} {d}", .{ net.termination_reason, net.field_20101_t.len });
            net.termination_reason = "";
        }
        if (oop.cast(Entity, &self.player.base).world_obj != null and self.player.base.is_swinging) {
            self.player.base.is_swinging = false;
            note("swing", .{});
        }
        for (self.server.commands.items) |command| {
            note("command {s}", .{command.command});
            gpa.free(command.command);
        }
        self.server.commands.clearRetainingCapacity();

        var sent: std.Io.Writer.Allocating = .init(gpa);
        defer sent.deinit();
        var chunk: std.Io.Writer.Allocating = .init(gpa);
        defer chunk.deinit();
        var after: std.Io.Writer.Allocating = .init(gpa);
        defer after.deinit();
        try drain(&net.data_packets, &sent.writer);
        try drain(&net.chunk_data_packets, &chunk.writer);
        try self.state(&after.writer);

        const actual = [_][]const u8{ events.written(), sent.written(), chunk.written() };
        for (actual, 0..) |got, i| {
            var buf: [8192]i8 = undefined;
            try std.testing.expectEqualStrings(std.mem.sliceAsBytes(fixture.parseArray(i8, r.rets[i], &buf)), got);
        }
        try r.expectHashBytes(3, after.written());
        events.clearRetainingCapacity();
    }
};

fn text(tok: []const u8, buf: []u8) []const u8 {
    return std.mem.sliceAsBytes(fixture.parseArray(i8, tok, @ptrCast(buf)));
}

fn stackOf(id: i32, count: i32) ?ItemStack {
    return if (id == 0) null else .init(id, count, 0);
}

test "a player's packets are handled as on the b1.7.3 server" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    events = .init(gpa);
    defer events.deinit();

    mc.Material.clinit();
    const saved_blocks = Block.blocksList;
    defer Block.blocksList = saved_blocks;
    Block.blocksList = @splat(null);
    Blocks.clinit();
    const saved_items = Item.itemsList;
    defer Item.itemsList = saved_items;
    Item.itemsList = @splat(null);
    var stick: Item = undefined;
    stick.init(.plain, 24);
    var bowl: Item = undefined;
    bowl.init(.plain, 25);

    const saved_logger = Server.logger;
    defer Server.logger = saved_logger;
    Server.logger = fake.log;
    const saved_print = Handler.print_line;
    defer Handler.print_line = saved_print;
    Handler.print_line = fake.print;

    Scene.world_vtable.getBlockId = fake.getBlockId;
    Scene.world_vtable.getBlockMetadata = fake.getBlockMetadata;
    Scene.world_vtable.getBlockTileEntity = fake.getBlockTileEntity;
    Scene.world_vtable.markBlockNeedsUpdate = fake.markBlockNeedsUpdate;
    Scene.world_vtable.entityJoinedWorld = fake.entityJoinedWorld;
    Scene.world_vtable.playSoundAtEntity = fake.playSoundAtEntity;
    Scene.world_vtable.canBlockBeRainedOn = fake.canBlockBeRainedOn;
    Scene.world_vtable.checkChunksExist = fake.checkChunksExist;
    Scene.world_vtable.rayTraceBlocks_do = fake.rayTraceBlocks;
    Scene.world_vtable.getEntitiesWithinAABBExcludingEntity = fake.entitiesNear;
    Scene.chunk_vtable.chunkExists = fake.chunkExists;
    Scene.manager_vtable.sendPacketToAllPlayers = fake.toAll;
    Scene.manager_vtable.sendPacketToPlayer = fake.toPlayer;
    Scene.manager_vtable.playerLoggedOut = fake.loggedOut;
    Scene.manager_vtable.func_613_b = fake.moved;

    const scene = try gpa.create(Scene);
    defer gpa.destroy(scene);
    scene.handler = null;
    defer scene.end();

    var it = fixture.iter(@embedFile("fixtures/NetServerHandler.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("scene")) {
            try scene.start();
            events.clearRetainingCapacity();
            continue;
        }
        const player = &scene.player.base;
        const e = oop.cast(Entity, player);
        const handler = scene.handler.?;
        // The records that only set the stage.
        if (r.is("sleeping")) {
            player.sleeping = true;
        } else if (r.is("ride")) {
            scene.mount = .{ .rand = .init(0) };
            scene.mount.init(.plain, &scene.world.base);
            scene.mount.setPosition(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            scene.mount.ridden_by_entity = e;
            e.riding_entity = &scene.mount;
        } else if (r.is("allowFlight")) {
            scene.server.allow_flight = r.arg(bool, 0);
        } else if (r.is("op")) {
            if (r.arg(bool, 0)) _ = try scene.manager.ops.add(gpa, "alice");
        } else if (r.is("dead")) {
            player.base.health = 0;
            player.base.entity_age = 7;
        } else if (r.is("place_player")) {
            e.setPosition(r.arg(f64, 0), 64.0, r.arg(f64, 1));
        } else if (r.is("give")) {
            const slot: usize = @intCast(r.arg(i32, 0));
            player.inventory.main_inventory[slot] = if (stackOf(r.arg(i32, 1), r.arg(i32, 2))) |s| blk: {
                const stack = try e.gpa.create(ItemStack);
                stack.* = s;
                break :blk stack;
            } else null;
        } else if (r.is("blind")) {
            blind = r.arg(bool, 0);
        } else if (r.is("target")) {
            scene.target.setPosition(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
        } else {
            e.fall_distance = 0.0;
            if (r.is("chat")) {
                var buf: [512]u8 = undefined;
                scene.process(try mc.Packet3Chat.initMessage(gpa, text(r.args[0], &buf)));
            } else if (r.is("fly")) {
                const p = try mc.Packet10Flying.init(gpa);
                p.x_position = r.arg(f64, 0);
                p.y_position = r.arg(f64, 1);
                p.z_position = r.arg(f64, 2);
                p.stance = r.arg(f64, 3);
                p.yaw = r.arg(f32, 4);
                p.pitch = r.arg(f32, 5);
                p.on_ground = r.arg(bool, 6);
                p.moving = r.arg(bool, 7);
                p.rotating = r.arg(bool, 8);
                scene.process(p);
            } else if (r.is("teleport")) {
                try handler.teleportTo(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f32, 3), r.arg(f32, 4));
            } else if (r.is("dig")) {
                scene.process(try mc.Packet14BlockDig.initDig(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4)));
            } else if (r.is("switch")) {
                scene.process(try mc.Packet16BlockItemSwitch.initId(gpa, r.arg(i32, 0)));
            } else if (r.is("place")) {
                scene.process(try mc.Packet15Place.initPlace(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), stackOf(r.arg(i32, 4), r.arg(i32, 5))));
            } else if (r.is("close")) {
                scene.process(try mc.Packet101CloseWindow.init(gpa));
            } else if (r.is("transaction")) {
                scene.process(try mc.Packet106Transaction.initTransaction(gpa, r.arg(i32, 0), @intCast(r.arg(i32, 1)), false));
            } else if (r.is("click")) {
                scene.process(try mc.Packet102WindowClick.initClick(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(bool, 4), stackOf(r.arg(i32, 5), r.arg(i32, 6)), @intCast(r.arg(i32, 3))));
            } else if (r.is("sign")) {
                var bufs: [4][64]u8 = undefined;
                var lines: [4][]const u8 = undefined;
                for (&lines, &bufs, 3..) |*line, *buf, i| line.* = text(r.args[i], buf);
                const p = try mc.Packet130UpdateSign.initSign(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), lines);
                defer p.base.release();
                p.base.processPacket(handler.netHandler());
                const got = p.sign_lines.?;
                note("lines {s}/{s}/{s}/{s}", .{ got[0].?, got[1].?, got[2].?, got[3].? });
            } else if (r.is("use")) {
                const p = try mc.Packet7UseEntity.initUse(gpa, 1, r.arg(i32, 0), r.arg(i32, 1));
                scene.process(p);
            } else if (r.is("action")) {
                const p = try mc.Packet19EntityAction.init(gpa);
                p.state = r.arg(i32, 0);
                scene.process(p);
            } else if (r.is("animation")) {
                const p = try mc.Packet18Animation.init(gpa);
                p.animate = r.arg(i32, 0);
                scene.process(p);
            } else if (r.is("movement")) {
                const p = try mc.Packet27Position.init(gpa);
                p.strafe_movement = r.arg(f32, 0);
                p.foward_movement = r.arg(f32, 1);
                p.field_22043_c = r.arg(bool, 2);
                p.is_in_jump = r.arg(bool, 3);
                p.pitch_rotation = r.arg(f32, 4);
                p.yaw_rotation = r.arg(f32, 5);
                scene.process(p);
            } else if (r.is("respawn")) {
                scene.process(try mc.Packet9Respawn.init(gpa));
            } else if (r.is("packets")) {
                try handler.handlePackets();
            } else if (r.is("log")) {
                handler.log("a message");
            } else if (r.is("username")) {
                note("{s} {d} {}", .{ handler.getUsername(), handler.getNumChunkDataPackets(), handler.isServerHandler() });
            } else if (r.is("quit")) {
                scene.process(try mc.Packet255KickDisconnect.initReason(gpa, "bye"));
            } else if (r.is("error")) {
                handler.netHandler().handleErrorMessage("disconnect.genericReason", &.{});
            } else if (r.is("unexpected")) {
                scene.process(try mc.Packet4UpdateTime.init(gpa));
            } else if (r.is("kick")) {
                try handler.kickPlayer("because");
            } else {
                try cov.skip(gpa, &rec);
                continue;
            }
            try scene.check(r);
        }
    }
    try cov.finish();
}
