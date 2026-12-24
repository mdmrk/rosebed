const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Block = mc.Block;
const Blocks = mc.Blocks;
const Entity = mc.Entity;
const EntityPlayer = mc.EntityPlayer;
const Item = mc.Item;
const ItemStack = mc.ItemStack;
const Player = mc.EntityPlayerMP;
const Server = mc.MinecraftServer;
const Manager = mc.ServerConfigurationManager;
const Tracker = mc.EntityTracker;
const Packet = mc.NetworkManager.Packet;
const World = mc.World;
const StatBase = mc.StatBase;
const StatList = mc.StatList;

var events: std.Io.Writer.Allocating = undefined;
var chunk_packets: i32 = 0;

fn note(comptime fmt: []const u8, args: anytype) void {
    events.writer.print(fmt ++ ";", args) catch @panic("OOM");
}

fn bits(v: f64) i64 {
    return @bitCast(v);
}

fn floatBits(v: f32) i32 {
    return @bitCast(v);
}

const Handler = struct {
    tag: []const u8,

    fn send(p: *anyopaque, packet: *Packet) anyerror!void {
        const self: *Handler = @ptrCast(@alignCast(p));
        var bytes: std.Io.Writer.Allocating = .init(std.testing.allocator);
        defer bytes.deinit();
        try Packet.writePacket(packet, &bytes.writer);
        const all = bytes.written();
        if (all[0] != 51) return note("{s} {x}", .{ self.tag, all });

        // A chunk's deflate bytes are not Java's: its header and what it inflates to.
        var input: std.Io.Reader = .fixed(all[18..]);
        var window: [std.compress.flate.max_window_len]u8 = undefined;
        var inflate: std.compress.flate.Decompress = .init(&input, .zlib, &window);
        const data = try inflate.reader.allocRemaining(std.testing.allocator, .unlimited);
        defer std.testing.allocator.free(data);
        var digest: [20]u8 = undefined;
        std.crypto.hash.Sha1.hash(data, &digest, .{});
        note("{s} {x} {d} {x}", .{ self.tag, all[0..14], data.len, &digest });
    }

    fn teleport(_: *anyopaque, x: f64, y: f64, z: f64, yaw: f32, pitch: f32) anyerror!void {
        note("tp {d} {d} {d} {d} {d}", .{ bits(x), bits(y), bits(z), floatBits(yaw), floatBits(pitch) });
    }

    fn chunkPackets(_: *anyopaque) i32 {
        return chunk_packets;
    }

    fn handle(self: *Handler) Player.NetServerHandler {
        return .{ .ptr = self, .sendPacketFn = send, .teleportToFn = teleport, .getNumChunkDataPacketsFn = chunkPackets };
    }
};

const Chunks = struct {
    arena: std.mem.Allocator,
    world: *World,
    loaded: std.AutoHashMapUnmanaged([2]i32, *mc.Chunk) = .empty,

    fn exists(_: *anyopaque, _: i32, _: i32) bool {
        return true;
    }

    fn provide(p: *anyopaque, _: std.mem.Allocator, x: i32, z: i32) anyerror!*mc.Chunk {
        const self: *Chunks = @ptrCast(@alignCast(p));
        const slot = try self.loaded.getOrPut(self.arena, .{ x, z });
        if (!slot.found_existing) {
            const blocks = try self.arena.alloc(i8, 32768);
            @memset(blocks, 0);
            slot.value_ptr.* = try mc.Chunk.initBlocks(self.arena, self.world, blocks, x, z);
        }
        return slot.value_ptr.*;
    }
};

const Scene = struct {
    arena: std.mem.Allocator,
    info: mc.WorldInfo = undefined,
    provider: mc.WorldProvider = undefined,
    world: mc.WorldServer = undefined,
    worlds: [2]*mc.WorldServer = undefined,
    chunks: Chunks = undefined,
    chunk_vtable: mc.IChunkProvider.VTable = undefined,
    properties: mc.PropertyManager = undefined,
    manager: Manager = undefined,
    server: Server = undefined,
    tracker: Tracker = undefined,
    own: Handler = .{ .tag = "send" },
    other: Handler = .{ .tag = "track" },
    watcher: Player = undefined,
    player: *Player = undefined,
    item: *mc.EntityItem = undefined,
    arrow: *mc.EntityArrow = undefined,
    mount: Entity = undefined,
    normal: StatBase = .init(.basic, 9001, "normal"),
    independent: StatBase = .init(.basic, 9002, "independent"),

    fn watch(self: *Scene, entity: *Entity) !void {
        const entry = try mc.EntityTrackerEntry.init(self.arena, entity, 64, 2, false);
        _ = try entry.tracked_players.add(self.arena, &self.watcher);
        try self.tracker.tracked_entity_hash_table.addKey(self.arena, entity.entity_id, entry);
    }

    fn place(self: *Scene, entity: *Entity, id: i32) void {
        entity.gpa = self.arena;
        entity.entity_id = id;
        entity.width = 0.6;
        entity.height = 1.8;
        entity.setPosition(0.5, 64.0, 0.5);
    }

    fn start(self: *Scene, path: []const u8) !void {
        const arena = self.arena;
        self.independent.field_27088_g = true;
        self.info = undefined;
        self.info.spawn_x = 10;
        self.info.spawn_y = 64;
        self.info.spawn_z = -3;
        self.info.world_time = 0;
        self.provider = .init(arena, .surface);
        self.provider.has_no_sky = true;
        self.chunks = .{ .arena = arena, .world = &self.world.base };
        self.chunk_vtable.chunkExists = Chunks.exists;
        self.chunk_vtable.provideChunk = Chunks.provide;
        self.world = .{
            .base = .{
                .gpa = arena,
                .rand = .init(1),
                .random_seed = 0,
                .kind = .server,
                .difficulty_setting = 2,
                .world_info = &self.info,
                .provider = &self.provider,
                .chunk_provider = .{ .ptr = &self.chunks, .vtable = &self.chunk_vtable },
            },
            .field_20912_e = try .init(arena),
        };
        self.provider.world_obj = &self.world.base;
        self.worlds = .{ &self.world, &self.world };
        self.properties = try .init(arena, std.testing.io, path);
        self.manager = .{ .gpa = arena, .mc_server = &self.server };
        self.server = .{ .gpa = arena, .io = std.testing.io, .world_mngr = &self.worlds, .config_manager = &self.manager, .property_manager_obj = &self.properties };
        self.world.mc_server = &self.server;
        self.tracker = .{
            .gpa = arena,
            .tracked_entity_hash_table = try .init(arena),
            .mc_server = &self.server,
            .field_28113_e = 0,
            .max_tracking_distance_threshold = 0,
        };
        self.server.entity_tracker = .{ &self.tracker, &self.tracker };

        self.player = try Player.init(arena, &self.server, &self.world.base, "Alice", .init(&self.world.base));
        const e = oop.cast(Entity, &self.player.base);
        e.entity_id = 1;
        e.rand = .init(2);
        self.player.player_net_server_handler = self.own.handle();

        self.watcher = .{ .player_net_server_handler = self.other.handle() };
        oop.cast(Entity, &self.watcher.base).entity_id = 99;

        self.item = mc.EntityItem.initWorld(&self.world.base);
        self.arrow = mc.EntityArrow.initWorld(&self.world.base);
        self.place(&self.item.base, 20);
        self.place(&self.arrow.base, 21);
        self.mount = .{ .rand = .init(0) };
        self.mount.init(.plain, &self.world.base);
        self.place(&self.mount, 22);
        try self.watch(e);
        try self.watch(&self.item.base);
        try self.watch(&self.arrow.base);
        try self.watch(&self.mount);

        const sign = try mc.TileEntitySign.init(arena);
        sign.base.world_obj = &self.world.base;
        sign.base.x_coord = 17;
        sign.base.y_coord = 64;
        sign.base.z_coord = 33;
        sign.sign_text[1] = "hello";
        try self.world.base.loaded_tile_entity_list.append(arena, &sign.base);
    }

    fn stick(self: *Scene, count: i32, damage: i32) *ItemStack {
        const stack = self.arena.create(ItemStack) catch @panic("OOM");
        stack.* = .init(280, count, damage);
        return stack;
    }

    fn op(self: *Scene, name: []const u8, a: i32, b: i32) !void {
        const player = self.player;
        const base = &player.base;
        const e = oop.cast(Entity, base);
        const is = struct {
            fn f(x: []const u8, y: []const u8) bool {
                return std.mem.eql(u8, x, y);
            }
        }.f;
        if (is(name, "workbench") or is(name, "chest") or is(name, "furnace") or is(name, "dispenser")) {
            if (a >= 0) player.current_window_id = a;
            if (is(name, "workbench")) {
                oop.virtual(EntityPlayer, "displayWorkbenchGUI", base, .{ 1, 64, 2 });
            } else if (is(name, "chest")) {
                const chest = try mc.TileEntityChest.init(self.arena);
                chest.setInventorySlotContents(3, self.stick(5, 0));
                oop.virtual(EntityPlayer, "displayGUIChest", base, .{mc.IInventory.from(mc.TileEntityChest, chest)});
            } else if (is(name, "furnace")) {
                const furnace = try mc.TileEntityFurnace.init(self.arena);
                furnace.setInventorySlotContents(1, self.stick(2, 0));
                oop.virtual(EntityPlayer, "displayGUIFurnace", base, .{furnace});
            } else {
                const dispenser = try mc.TileEntityDispenser.init(self.arena);
                dispenser.setInventorySlotContents(8, self.stick(1, 0));
                oop.virtual(EntityPlayer, "displayGUIDispenser", base, .{dispenser});
            }
        } else if (is(name, "slot")) {
            player.updateCraftingInventorySlot(base.crafting_inventory.?, a, if (b > 0) self.stick(b, 0) else null);
        } else if (is(name, "changing")) {
            player.is_changing_quantity_only = a != 0;
        } else if (is(name, "info")) {
            player.updateCraftingInventoryInfo(base.crafting_inventory.?, a, b);
        } else if (is(name, "cursor")) {
            base.inventory.setItemStack(if (a > 0) self.stick(a, 0) else null);
            player.updateHeldItem();
        } else if (is(name, "resend")) {
            try player.func_28017_a(base.crafting_inventory.?);
        } else if (is(name, "listen")) {
            try player.func_20057_k();
        } else if (is(name, "close")) {
            oop.virtual(EntityPlayer, "closeScreen", base, .{});
        } else if (is(name, "closeGui")) {
            player.closeCraftingGui();
        } else if (is(name, "stat")) {
            const stats = [_]?*StatBase{ null, &self.normal, &self.independent };
            oop.virtual(EntityPlayer, "addStat", base, .{ stats[@intCast(a)], b });
        } else if (is(name, "chat")) {
            oop.virtual(EntityPlayer, "addChatMessage", base, .{if (a == 0) "tile.bed.noSleep" else "no.such.key"});
        } else if (is(name, "move")) {
            player.setMovementType(@as(f32, @floatFromInt(a)) * 0.5, -0.25, (a & 1) != 0, (a & 2) != 0, @floatFromInt(b), @floatFromInt(b * 3));
            note("move {d} {d} {} {} {d} {d}", .{ floatBits(base.base.move_strafing), floatBits(base.base.move_forward), base.base.is_jumping, e.isSneaking(), floatBits(e.rotation_pitch), floatBits(e.rotation_yaw) });
        } else if (is(name, "changed")) {
            oop.virtual(EntityPlayer, "onItemStackChanged", base, .{@as(?*ItemStack, null)});
        } else if (is(name, "pickup")) {
            const other = if (a == 1) &self.arrow.base else if (a == 2) &self.mount else &self.item.base;
            self.item.base.is_dead = a == 3;
            oop.virtual(EntityPlayer, "onItemPickup", base, .{ other, b });
        } else if (is(name, "swing")) {
            oop.virtual(EntityPlayer, "swingItem", base, .{});
        } else if (is(name, "nothing")) {
            try player.func_22068_s();
        } else if (is(name, "heal")) {
            oop.virtual(mc.EntityLiving, "heal", &base.base, .{a});
        } else if (is(name, "invuln")) {
            player.ticks_of_invuln = a;
        } else if (is(name, "pvp")) {
            self.server.pvp_on = a != 0;
            note("pvp {}", .{oop.virtual(EntityPlayer, "func_27025_G", base, .{})});
        } else if (is(name, "attack")) {
            self.arrow.owner = if (a == 2) &self.watcher.base.base else null;
            const by: ?*Entity = if (a == 0) null else if (a == 1) oop.cast(Entity, &self.watcher.base) else &self.arrow.base;
            note("hit {}", .{oop.virtual(Entity, "attackEntityFrom", e, .{ by, b })});
        } else if (is(name, "equip")) {
            const stack: ?*ItemStack = if (b < 0) null else self.stick(1, b);
            if (a == 0) {
                base.inventory.main_inventory[0] = stack;
            } else base.inventory.armor_inventory[@intCast(a - 1)] = stack;
        } else if (is(name, "equipment")) {
            if (player.getEquipmentInSlot(a)) |s| note("{d} {d}", .{ s.item_id, s.getItemDamage() }) else note("none", .{});
            for (oop.virtual(Entity, "getInventory", e, .{}).?) |held| {
                if (held) |s| note("{d} {d}", .{ s.item_id, s.getItemDamage() }) else note("-", .{});
            }
        } else if (is(name, "update")) {
            oop.virtual(Entity, "onUpdate", e, .{});
        } else if (is(name, "living")) {
            oop.virtual(mc.EntityLiving, "onLivingUpdate", &base.base, .{});
        } else if (is(name, "chunk")) {
            try player.loaded_chunks.append(self.arena, .init(a, b));
        } else if (is(name, "tick")) {
            chunk_packets = b;
            try player.onUpdateEntity(a != 0);
            note("chunks {d}", .{player.loaded_chunks.items.len});
        } else if (is(name, "death")) {
            oop.virtual(mc.EntityLiving, "onDeath", &base.base, .{@as(?*Entity, null)});
        } else if (is(name, "night")) {
            self.world.base.skylight_subtracted = a;
        } else if (is(name, "sleep")) {
            const x = java.int.d2i(@floor(e.pos_x)) + a * 1000;
            const status = oop.virtual(EntityPlayer, "sleepInBedAt", base, .{ x, java.int.d2i(@floor(e.pos_y)), java.int.d2i(@floor(e.pos_z)) });
            var upper: [32]u8 = undefined;
            note("bed {s}", .{std.ascii.upperString(&upper, @tagName(status))});
        } else if (is(name, "wake")) {
            oop.virtual(EntityPlayer, "wakeUpPlayer", base, .{ (a & 1) != 0, (a & 2) != 0, (a & 4) != 0 });
        } else if (is(name, "mount")) {
            oop.virtual(Entity, "mountEntity", e, .{if (a == 0) null else &self.mount});
        } else if (is(name, "fallState")) {
            oop.virtual(Entity, "updateFallState", e, .{ @as(f64, @floatFromInt(a)) * 0.5, b != 0 });
        } else if (is(name, "handleFalling")) {
            try player.handleFalling(@as(f64, @floatFromInt(a)) * 0.5, b != 0);
        } else if (is(name, "leave")) {
            try player.func_30002_A();
        } else if (is(name, "forget")) {
            try player.func_30001_B();
        } else if (is(name, "portal")) {
            base.in_portal = true;
        } else if (is(name, "eye")) {
            oop.virtual(EntityPlayer, "resetHeight", base, .{});
            note("eye {d} {d}", .{ floatBits(oop.virtual(Entity, "getEyeHeight", e, .{})), floatBits(e.y_offset) });
        } else if (is(name, "world")) {
            player.item_in_world_manager.?.field_22051_j = 1000;
            oop.virtual(Entity, "setWorld", e, .{&self.world.base});
            const manager = player.item_in_world_manager.?;
            note("manager {} {}", .{ manager.field_22051_j == 0, manager.this_player == base });
        } else return error.UnknownOperation;
    }

    fn step(self: *Scene, name: []const u8, a: i32, b: i32) !void {
        events.clearRetainingCapacity();
        try self.op(name, a, b);
        const list = &self.world.base.loaded_entity_list;
        for (list.items) |found| {
            const item = oop.cast(mc.EntityItem, found);
            note("drop {d} {d} {d} {d} {d}", .{ item.item.item_id, item.item.stack_size, bits(found.motion_x), bits(found.motion_y), bits(found.motion_z) });
        }
        list.clearRetainingCapacity();

        const player = self.player;
        const base = &player.base;
        const e = oop.cast(Entity, base);
        try events.writer.print("|{d} {} {d} {d} {d} ", .{ player.current_window_id, base.crafting_inventory == base.inventory_slots, bits(e.pos_x), bits(e.pos_y), bits(e.pos_z) });
        try events.writer.print("{d} {d} {d} {d} {d} {d} ", .{ bits(e.motion_y), base.base.health, player.ticks_of_invuln, player.last_health, floatBits(base.time_in_portal), base.time_until_portal });
        try events.writer.print("{} {d} {d} {}", .{ base.sleeping, floatBits(e.fall_distance), floatBits(e.y_offset), e.ridingEntity() != null });
    }
};

test "a server player sends and keeps what b1.7.3's does" {
    const gpa = std.testing.allocator;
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

    const counted = [_]*?*StatBase{
        &StatList.minutesPlayedStat,
        &StatList.distanceFlownStat,
        &StatList.distanceFallenStat,
        &StatList.damageTakenStat,
        &StatList.dropStat,
        &StatList.distanceWalkedStat,
        &StatList.deathsStat,
    };
    var saved_stats: [counted.len]?*StatBase = undefined;
    for (counted, &saved_stats) |stat, *saved| saved.* = stat.*;
    defer for (counted, saved_stats) |stat, saved| {
        stat.* = saved;
    };
    var stats: [counted.len]StatBase = undefined;
    var n_counted: usize = 0;

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var path_buf: [128]u8 = undefined;
    const path = try std.fmt.bufPrint(&path_buf, ".zig-cache/tmp/{s}/server.properties", .{tmp.sub_path});

    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var scene: Scene = .{ .arena = arena.allocator() };
    var expected: std.Io.Writer.Allocating = .init(gpa);
    defer expected.deinit();

    var it = fixture.iter(@embedFile("fixtures/EntityPlayerMP.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("counted")) {
            stats[n_counted] = .init(.basic, r.ret(i32, 0), "counted");
            stats[n_counted].field_27088_g = r.ret(bool, 1);
            counted[n_counted].* = &stats[n_counted];
            n_counted += 1;
        } else if (r.is("new")) {
            try scene.start(path);
            const base = &scene.player.base;
            const e = oop.cast(Entity, base);
            events.clearRetainingCapacity();
            try events.writer.print("s:{s} {d} {d} {d} {d} {d} {d} {}", .{ base.username, bits(e.pos_x), bits(e.pos_y), bits(e.pos_z), floatBits(e.y_offset), floatBits(e.step_height), base.base.health, scene.player.item_in_world_manager.?.this_player == base });
            try std.testing.expectEqualStrings(r.rets[0], events.written());
        } else {
            try scene.step(r.method, r.arg(i32, 0), r.arg(i32, 1));
            expected.clearRetainingCapacity();
            try expected.writer.print("s:{s}", .{events.written()});
            std.testing.expectEqualStrings(r.rets[0], expected.written()) catch |err| {
                std.debug.print("operation {s} {d} {d}\n", .{ r.method, r.arg(i32, 0), r.arg(i32, 1) });
                return err;
            };
        }
    }
    try cov.finish();
}
