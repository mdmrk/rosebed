const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Entity = mc.Entity;
const Handler = mc.NetClientHandler;

const player_id = 7;

fn text(tok: []const u8) []const u8 {
    return tok["s:".len..];
}

const Harness = struct {
    gpa: std.mem.Allocator,
    game: mc.Minecraft,
    session: mc.Session = .init("Tester", ""),
    handler: *Handler = undefined,
    world: *mc.WorldClient = undefined,
    player: *mc.EntityPlayer = undefined,
    reader: std.Io.Reader = .fixed(""),
    writer: std.Io.Writer.Discarding = .init(&.{}),

    fn create(gpa: std.mem.Allocator, seed: i64) !*Harness {
        const io = std.testing.io;
        const self = try gpa.create(Harness);
        self.* = .{ .gpa = gpa, .game = .{ .gpa = gpa, .io = io } };
        self.game.session = &self.session;
        self.handler = try Handler.initStreams(gpa, io, &self.game, &self.reader, &self.writer.writer);
        self.handler.field_1210_g = true;
        self.world = try mc.WorldClient.init(gpa, io, self.handler, seed, 0);
        self.world.base.multiplayer_world = true;
        self.handler.world_client = self.world;
        self.game.the_world = &self.world.base;
        const own = try gpa.create(mc.EntityClientPlayerMP);
        try own.init(&self.game, &self.world.base, &self.session, self.handler);
        self.player = &own.base.base;
        oop.cast(Entity, self.player).entity_id = player_id;
        self.game.the_player = self.player;
        // Java's constructor of the player has had its first health.
        return self;
    }

    fn make(self: *Harness, comptime P: type) !*P {
        return P.init(self.gpa);
    }

    fn send(self: *Harness, packet: anytype) !void {
        packet.base.processPacket(self.handler.netHandler());
        if (self.handler.handler_error) |e| return e;
    }

    fn sent(self: *Harness) []const *mc.NetworkManager.Packet {
        return self.handler.net_manager.data_packets.items;
    }

    fn find(self: *Harness, id: i32) ?*Entity {
        return if (id == player_id) oop.cast(Entity, self.player) else self.world.func_709_b(id);
    }
};

fn expectDoubles(r: *const fixture.Record, from: usize, values: []const f64) !void {
    for (values, from..) |v, i| try r.expect(f64, i, v);
}

fn checkDump(h: *Harness, r: *const fixture.Record) !void {
    const e = h.find(r.arg(i32, 0)).?;
    const item = e.kind == .item;
    const tnt = e.kind == .tnt_primed;
    try expectDoubles(r, 0, &.{ e.pos_x, e.pos_y, e.pos_z, if (tnt) 0 else e.motion_x, if (tnt) 0 else e.motion_y, if (tnt) 0 else e.motion_z });
    try r.expect(f32, 6, if (item) 0 else e.rotation_yaw);
    try r.expect(f32, 7, e.rotation_pitch);
    try r.expect(i32, 8, e.server_pos_x);
    try r.expect(i32, 9, e.server_pos_y);
    try r.expect(i32, 10, e.server_pos_z);
    try r.expect(f64, 11, e.bounding_box.min_y);
    try r.expect(f64, 12, e.bounding_box.max_x);
    try r.expect(bool, 13, e.is_dead);
    try r.expect(i32, 14, if (e.riding_entity) |v| v.entity_id else -1);
    try r.expect(i32, 15, e.getDataWatcher().getWatchableObjectByte(0));
}

fn checkSelf(h: *Harness, r: *const fixture.Record) !void {
    const living = &h.player.base;
    const world = &h.world.base;
    const spawn: mc.ChunkCoordinates = h.player.getPlayerSpawnCoordinate() orelse .zero;
    const got = [_]i32{ living.health, living.hurt_time, living.max_hurt_time, living.base.hearts_life, living.prev_health, spawn.x, spawn.y, spawn.z };
    for (got, 0..) |v, i| try r.expect(i32, i, v);
    try r.expect(i64, 8, world.getWorldTime());
    try r.expect(bool, 9, world.worldInfo().getRaining());
    try r.expect(f32, 10, world.func_27162_g(1.0));
    try r.expect(i32, 11, world.worldInfo().getSpawnX());
    try r.expect(i32, 12, world.worldInfo().getSpawnZ());
}

fn writeStack(w: *std.Io.Writer, stack: ?*mc.ItemStack) !void {
    if (stack) |v| {
        try w.print("{d} {d} {d} {d};", .{ v.item_id, v.stack_size, v.getItemDamage(), v.animations_to_go });
    } else try w.writeAll("-;");
}

test "the client handler applies packets as b1.7.3 does" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const gpa = arena.allocator();
    var cov: fixture.Coverage = .{};
    defer cov.deinit(std.testing.allocator);

    mc.Material.clinit();
    // Other tests leave their own blocks in the tables.
    mc.Block.blocksList = @splat(null);
    mc.Block.tickOnLoad = @splat(false);
    mc.Block.opaqueCubeLookup = @splat(false);
    mc.Block.isBlockContainer = @splat(false);
    mc.Block.lightOpacity = @splat(0);
    mc.Block.canBlockGrass = @splat(false);
    mc.Block.lightValue = @splat(0);
    mc.Block.requiresSelfNotify = @splat(false);
    mc.Blocks.clinit();
    mc.BiomeGenBase.clinit();

    const stacks = [_]i32{ -1, 1, 3, 20, 50 };
    // Java's Block makes an ItemBlock for every block.
    const saved_items = mc.Item.itemsList;
    defer mc.Item.itemsList = saved_items;
    mc.Item.itemsList = @splat(null);
    var item_blocks: [stacks.len - 1]mc.ItemBlock = undefined;
    for (&item_blocks, stacks[1..]) |*item, id| item.init(id - 256);
    var harness: ?*Harness = null;

    var it = fixture.iter(@embedFile("fixtures/NetClientHandler.tsv"));
    while (it.next()) |rec| {
        try cov.handled(std.testing.allocator, &rec);
        const r = &rec;
        if (r.is("new")) {
            harness = try Harness.create(gpa, r.arg(i64, 0));
            try r.expect(bool, 0, harness.?.handler.isServerHandler());
            continue;
        }
        const h = harness.?;
        const world = &h.world.base;
        if (r.is("preChunk")) {
            const p = try h.make(mc.Packet50PreChunk);
            p.x_position = r.arg(i32, 0);
            p.y_position = r.arg(i32, 1);
            p.mode = r.arg(bool, 2);
            try h.send(p);
        } else if (r.is("mapChunk")) {
            const p = try h.make(mc.Packet51MapChunk);
            p.x_position = r.arg(i32, 0);
            p.z_position = r.arg(i32, 1);
            p.x_size = 16;
            p.y_size = 128;
            p.z_size = 16;
            const data = try gpa.alloc(i8, 16 * 128 * 16 * 5 / 2);
            @memset(data, 0);
            for (data[0 .. 16 * 128 * 16], 0..) |*b, i| {
                if (i % 128 < 60) b.* = 1;
            }
            p.chunk = data;
            try h.send(p);
        } else if (r.is("block")) {
            const x = r.arg(i32, 0);
            const y = r.arg(i32, 1);
            const z = r.arg(i32, 2);
            try r.expect(i32, 0, world.getBlockId(x, y, z));
            try r.expect(i32, 1, world.getBlockMetadata(x, y, z));
        } else if (r.is("pickup")) {
            const p = try h.make(mc.Packet21PickupSpawn);
            p.entity_id = r.arg(i32, 0);
            p.x_position = r.arg(i32, 1);
            p.y_position = r.arg(i32, 2);
            p.z_position = r.arg(i32, 3);
            p.rotation = r.arg(i8, 4);
            p.pitch = r.arg(i8, 5);
            p.roll = r.arg(i8, 6);
            p.item_id = r.arg(i32, 7);
            p.count = r.arg(i32, 8);
            p.item_damage = r.arg(i32, 9);
            try h.send(p);
        } else if (r.is("vehicle")) {
            const p = try h.make(mc.Packet23VehicleSpawn);
            p.entity_id = r.arg(i32, 0);
            p.x_position = r.arg(i32, 1);
            p.y_position = r.arg(i32, 2);
            p.z_position = r.arg(i32, 3);
            p.type = r.arg(i32, 4);
            p.field_28047_e = r.arg(i32, 5);
            p.field_28046_f = r.arg(i32, 6);
            p.field_28045_g = r.arg(i32, 7);
            p.field_28044_i = r.arg(i32, 8);
            try h.send(p);
            try r.expect(i32, 0, p.field_28044_i);
        } else if (r.is("owner")) {
            const arrow = oop.cast(mc.EntityArrow, h.find(r.arg(i32, 0)).?);
            try r.expect(i32, 0, if (arrow.owner) |o| oop.cast(Entity, o).entity_id else -1);
        } else if (r.is("mob")) {
            const p = try h.make(mc.Packet24MobSpawn);
            p.entity_id = r.arg(i32, 0);
            p.type = r.arg(i8, 1);
            p.x_position = r.arg(i32, 2);
            p.y_position = r.arg(i32, 3);
            p.z_position = r.arg(i32, 4);
            p.yaw = r.arg(i8, 5);
            p.pitch = r.arg(i8, 6);
            var list: mc.DataWatcher.List = .empty;
            try list.append(gpa, .init(0, 0, .{ .byte = r.arg(i8, 7) }));
            p.received_metadata = list;
            try h.send(p);
        } else if (r.is("painting")) {
            const p = try h.make(mc.Packet25EntityPainting);
            p.entity_id = r.arg(i32, 0);
            p.x_position = r.arg(i32, 1);
            p.y_position = r.arg(i32, 2);
            p.z_position = r.arg(i32, 3);
            p.direction = r.arg(i32, 4);
            p.title = text(r.args[5]);
            try h.send(p);
        } else if (r.is("weather")) {
            const p = try h.make(mc.Packet71Weather);
            p.field_27054_a = r.arg(i32, 0);
            p.field_27053_b = r.arg(i32, 1);
            p.field_27057_c = r.arg(i32, 2);
            p.field_27056_d = r.arg(i32, 3);
            p.field_27055_e = r.arg(i32, 4);
            try h.send(p);
            const effects = world.weather_effects.items;
            const last: ?*Entity = if (effects.len == 0) null else effects[effects.len - 1];
            try r.expect(i32, 0, @intCast(effects.len));
            try r.expect(i32, 1, if (last) |e| e.entity_id else 0);
            try r.expect(f64, 2, if (last) |e| e.pos_x else 0);
            try r.expect(i32, 3, if (last) |e| e.server_pos_y else 0);
        } else if (r.is("velocity")) {
            const p = try h.make(mc.Packet28EntityVelocity);
            p.entity_id = r.arg(i32, 0);
            p.motion_x = r.arg(i32, 1);
            p.motion_y = r.arg(i32, 2);
            p.motion_z = r.arg(i32, 3);
            try h.send(p);
        } else if (r.is("teleport")) {
            const p = try h.make(mc.Packet34EntityTeleport);
            p.entity_id = r.arg(i32, 0);
            p.x_position = r.arg(i32, 1);
            p.y_position = r.arg(i32, 2);
            p.z_position = r.arg(i32, 3);
            p.yaw = r.arg(i8, 4);
            p.pitch = r.arg(i8, 5);
            try h.send(p);
        } else if (r.is("entity")) {
            const p = try h.make(mc.Packet30Entity);
            p.entity_id = r.arg(i32, 0);
            p.x_position = r.arg(i8, 1);
            p.y_position = r.arg(i8, 2);
            p.z_position = r.arg(i8, 3);
            p.yaw = r.arg(i8, 4);
            p.pitch = r.arg(i8, 5);
            p.rotating = r.arg(bool, 6);
            try h.send(p);
        } else if (r.is("destroy")) {
            const p = try h.make(mc.Packet29DestroyEntity);
            p.entity_id = r.arg(i32, 0);
            try h.send(p);
        } else if (r.is("flying")) {
            const p = try h.make(mc.Packet10Flying);
            p.moving = r.arg(bool, 0);
            p.rotating = r.arg(bool, 1);
            p.x_position = r.arg(f64, 2);
            p.y_position = r.arg(f64, 3);
            p.z_position = r.arg(f64, 4);
            p.yaw = r.arg(f32, 5);
            p.pitch = r.arg(f32, 6);
            h.handler.net_manager.data_packets.clearRetainingCapacity();
            try h.send(p);
            try expectDoubles(r, 0, &.{ p.x_position, p.y_position, p.z_position, p.stance });
            try r.expect(i32, 4, @intCast(h.sent().len));
        } else if (r.is("multi")) {
            const p = try h.make(mc.Packet52MultiBlockChange);
            p.x_position = r.arg(i32, 0);
            p.z_position = r.arg(i32, 1);
            var buf: [64]i32 = undefined;
            const data = fixture.parseArray(i32, r.args[2], &buf);
            const size = data.len / 3;
            const coordinates = try gpa.alloc(i16, size);
            const types = try gpa.alloc(i8, size);
            const metas = try gpa.alloc(i8, size);
            for (0..size) |i| {
                coordinates[i] = @intCast(data[i * 3]);
                types[i] = @intCast(data[i * 3 + 1]);
                metas[i] = @intCast(data[i * 3 + 2]);
            }
            p.coordinate_array = coordinates;
            p.type_array = types;
            p.metadata_array = metas;
            p.size = @intCast(size);
            try h.send(p);
        } else if (r.is("blockChange")) {
            const p = try h.make(mc.Packet53BlockChange);
            p.x_position = r.arg(i32, 0);
            p.y_position = r.arg(i32, 1);
            p.z_position = r.arg(i32, 2);
            p.type = r.arg(i32, 3);
            p.metadata = r.arg(i32, 4);
            try h.send(p);
        } else if (r.is("attach")) {
            const p = try h.make(mc.Packet39AttachEntity);
            p.entity_id = r.arg(i32, 0);
            p.vehicle_entity_id = r.arg(i32, 1);
            try h.send(p);
        } else if (r.is("status")) {
            const p = try h.make(mc.Packet38EntityStatus);
            p.entity_id = r.arg(i32, 0);
            p.entity_status = r.arg(i8, 1);
            try h.send(p);
        } else if (r.is("metadata")) {
            const p = try h.make(mc.Packet40EntityMetadata);
            p.entity_id = r.arg(i32, 0);
            var list: mc.DataWatcher.List = .empty;
            try list.append(gpa, .init(0, 0, .{ .byte = r.arg(i8, 1) }));
            p.field_21048_b = list;
            try h.send(p);
        } else if (r.is("time")) {
            const p = try h.make(mc.Packet4UpdateTime);
            p.time = r.arg(i64, 0);
            try h.send(p);
        } else if (r.is("spawn")) {
            const p = try h.make(mc.Packet6SpawnPosition);
            p.x_position = r.arg(i32, 0);
            p.y_position = r.arg(i32, 1);
            p.z_position = r.arg(i32, 2);
            try h.send(p);
        } else if (r.is("health")) {
            const p = try h.make(mc.Packet8UpdateHealth);
            p.health_mp = r.arg(i32, 0);
            try h.send(p);
        } else if (r.is("bed")) {
            const p = try h.make(mc.Packet70Bed);
            p.field_25019_b = r.arg(i32, 0);
            try h.send(p);
        } else if (r.is("setSlot")) {
            const p = try h.make(mc.Packet103SetSlot);
            p.window_id = r.arg(i32, 0);
            p.item_slot = r.arg(i32, 1);
            const id = r.arg(i32, 2);
            p.my_item_stack = if (id < 0) null else .init(id, r.arg(i32, 3), 0);
            try h.send(p);
        } else if (r.is("windowItems")) {
            const p = try h.make(mc.Packet104WindowItems);
            p.window_id = r.arg(i32, 0);
            const seed = r.arg(i32, 1);
            const items = try gpa.alloc(?mc.ItemStack, 45);
            for (items, 0..) |*item, i| {
                const n: i32 = @intCast(i);
                const id = stacks[@intCast(@mod(seed + n * 7, @as(i32, stacks.len)))];
                item.* = if (id < 0 or n < 5) null else .init(id, 1 + @rem(n, 3), @rem(n, 2));
            }
            p.item_stack = items;
            try h.send(p);
        } else if (r.is("inventory")) {
            var out: std.Io.Writer.Allocating = .init(gpa);
            for (0..45) |i| try writeStack(&out.writer, h.player.inventory_slots.?.getSlot(@intCast(i)).getStack());
            try writeStack(&out.writer, h.player.inventory.getItemStack());
            try r.expectHashBytes(0, out.written());
        } else if (r.is("transaction")) {
            const p = try h.make(mc.Packet106Transaction);
            p.window_id = r.arg(i32, 0);
            p.field_20028_b = r.arg(i16, 1);
            p.field_20030_c = r.arg(bool, 2);
            h.handler.net_manager.data_packets.clearRetainingCapacity();
            try h.send(p);
            try r.expect(i32, 0, @intCast(h.sent().len));
            if (h.sent().len > 0) {
                const answer = oop.cast(mc.Packet106Transaction, h.sent()[0]);
                try r.expect(i32, 1, answer.field_20028_b);
                try r.expect(bool, 2, answer.field_20030_c);
            }
        } else if (r.is("progress")) {
            const p = try h.make(mc.Packet105UpdateProgressbar);
            p.window_id = r.arg(i32, 0);
            try h.send(p);
        } else if (r.is("sign")) {
            const x = r.arg(i32, 0);
            const z = r.arg(i32, 2);
            const p = try h.make(mc.Packet130UpdateSign);
            p.x_position = x;
            p.y_position = r.arg(i32, 1);
            p.z_position = z;
            p.sign_lines = .{
                try std.fmt.allocPrint(gpa, "a{d}", .{r.arg(i32, 3)}),
                "",
                "c",
                try std.fmt.allocPrint(gpa, "d{d}", .{x}),
            };
            try h.send(p);
            var out: std.Io.Writer.Allocating = .init(gpa);
            if (world.getBlockTileEntity(x, 70, z)) |tile| {
                if (oop.instanceOf(mc.TileEntitySign, tile)) {
                    for (oop.cast(mc.TileEntitySign, tile).sign_text) |line| try out.writer.print("{s};", .{line});
                }
            }
            try r.expectHashBytes(0, out.written());
        } else if (r.is("explosion")) {
            const p = try h.make(mc.Packet60Explosion);
            p.explosion_x = @floatFromInt(r.arg(i32, 0));
            p.explosion_y = 59;
            p.explosion_z = @floatFromInt(r.arg(i32, 1));
            p.explosion_size = 3.0;
            var buf: [64]i32 = undefined;
            const data = fixture.parseArray(i32, r.args[2], &buf);
            var positions: mc.Packet60Explosion.Positions = .empty;
            for (0..data.len / 3) |i| {
                _ = try positions.add(gpa, .init(data[i * 3], data[i * 3 + 1], data[i * 3 + 2]));
            }
            p.destroyed_block_positions = positions;
            try h.send(p);
        } else if (r.is("named")) {
            const p = try h.make(mc.Packet20NamedEntitySpawn);
            p.entity_id = r.arg(i32, 0);
            p.name = try std.fmt.allocPrint(gpa, "Other{d}", .{p.entity_id});
            p.x_position = r.arg(i32, 1);
            p.y_position = r.arg(i32, 2);
            p.z_position = r.arg(i32, 3);
            p.rotation = r.arg(i8, 4);
            p.pitch = r.arg(i8, 5);
            p.current_item = r.arg(i32, 6);
            try h.send(p);
            const other = oop.cast(mc.EntityPlayer, h.find(p.entity_id).?);
            const e = oop.cast(Entity, other);
            const held = other.inventory.getCurrentItem();
            try r.expect(i32, 0, if (held) |v| v.item_id else 0);
            try std.testing.expectEqualStrings(text(r.rets[1]), other.username);
            try expectDoubles(r, 2, &.{ e.pos_x, e.pos_y, e.pos_z });
            try r.expect(f32, 5, e.rotation_yaw);
            try r.expect(f32, 6, e.rotation_pitch);
            try r.expect(f64, 7, e.prev_pos_x);
            try r.expect(f64, 8, e.last_tick_pos_y);
            try r.expect(i32, 9, e.server_pos_z);
        } else if (r.is("dump")) {
            try checkDump(h, r);
        } else if (r.is("prev")) {
            const e = h.find(r.arg(i32, 0)).?;
            try expectDoubles(r, 0, &.{ e.prev_pos_x, e.prev_pos_y, e.prev_pos_z, e.last_tick_pos_x, e.last_tick_pos_y, e.last_tick_pos_z });
        } else if (r.is("living")) {
            const l = oop.cast(mc.EntityLiving, h.find(r.arg(i32, 0)).?);
            try r.expect(i32, 0, l.health);
            try r.expect(i32, 1, l.hurt_time);
            try expectDoubles(r, 2, &.{ l.new_pos_x, l.new_pos_y, l.new_pos_z, l.new_rotation_yaw, l.new_rotation_pitch });
            try r.expect(i32, 7, l.new_pos_rotation_increments);
            try r.expect(bool, 8, l.is_multiplayer_entity);
        } else if (r.is("gone")) {
            try std.testing.expect(h.find(r.arg(i32, 0)) == null);
        } else if (r.is("self")) {
            try checkSelf(h, r);
        } else if (r.is("handshake")) {
            h.handler.net_manager.data_packets.clearRetainingCapacity();
            const p = try h.make(mc.Packet2Handshake);
            p.username = "-";
            try h.send(p);
            const login = oop.cast(mc.Packet1Login, h.sent()[0]);
            try std.testing.expectEqualStrings(text(r.rets[0]), login.username.?);
            try r.expect(i32, 1, login.protocol_version);
        } else if (r.is("disconnect")) {
            h.handler.net_manager.data_packets.clearRetainingCapacity();
            h.handler.disconnect();
            h.handler.addToSendQueue(&(try h.make(mc.Packet0KeepAlive)).base);
            try std.testing.expectEqualStrings(text(r.rets[0]), h.handler.net_manager.termination_reason);
            try r.expect(i32, 1, @intCast(h.sent().len));
        } else try cov.skip(std.testing.allocator, &rec);
    }
    try cov.finish();
}
