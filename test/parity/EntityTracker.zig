const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const Tracker = mc.EntityTracker;
const Entry = mc.EntityTrackerEntry;
const Entity = mc.Entity;
const EntityPlayerMP = mc.ItemInWorldManager.EntityPlayerMP;
const Manager = mc.ServerConfigurationManager;
const Packet = mc.Packet3Chat.Base;
const WorldServer = mc.WorldServer;
const oop = java.oop;

const gpa = std.testing.allocator;

var events: std.Io.Writer.Allocating = undefined;

fn note(comptime fmt: []const u8, args: anytype) void {
    events.writer.print(fmt ++ "\n", args) catch @panic("OOM");
}

fn send(p: *anyopaque, packet: *Packet) anyerror!void {
    const who: *EntityPlayerMP = @ptrCast(@alignCast(p));
    var bytes: std.Io.Writer.Allocating = .init(gpa);
    defer bytes.deinit();
    try Packet.writePacket(packet, &bytes.writer);
    note("send|{d}|{x}", .{ oop.cast(Entity, &who.base).entity_id, bytes.written() });
}

const Spawned = struct {
    entity: *Entity,
    kind: i32,
};

var held: [4096]mc.ItemStack = undefined;
var held_len: usize = 0;
var worn: [4096]mc.ItemStack = undefined;
var worn_len: usize = 0;

fn create(comptime T: type, value: *T) *Entity {
    return oop.cast(Entity, value);
}

fn build(world: *mc.World, kind: i32, id: i32) !*Entity {
    const e: *Entity = switch (kind) {
        0 => blk: {
            const p = try gpa.create(EntityPlayerMP);
            p.* = .{ .player_net_server_handler = .{ .ptr = p, .sendPacketFn = send } };
            p.base.username = try std.fmt.allocPrint(gpa, "p{d}", .{id});
            const e = oop.cast(Entity, &p.base);
            e.gpa = gpa;
            try e.data_watcher.addObject(gpa, 0, .{ .byte = 0 });
            break :blk e;
        },
        1 => blk: {
            const i = mc.EntityItem.initWorld(world);
            i.item = .init(3 + @rem(id, 5), 1 + @rem(id, 60), @rem(id, 3));
            break :blk create(mc.EntityItem, i);
        },
        2, 3, 4, 24 => blk: {
            const c = mc.EntityMinecart.initWorld(world);
            c.minecart_type = if (kind == 24) 3 else kind - 2;
            break :blk create(mc.EntityMinecart, c);
        },
        5 => create(mc.EntityBoat, mc.EntityBoat.initWorld(world)),
        6 => create(mc.EntityPig, mc.EntityPig.init(world)),
        7 => create(mc.EntityCow, mc.EntityCow.init(world)),
        8 => create(mc.EntityWolf, mc.EntityWolf.init(world)),
        9 => create(mc.EntitySquid, mc.EntitySquid.init(world)),
        10 => create(mc.EntityZombie, mc.EntityZombie.init(world)),
        11 => create(mc.EntityCreeper, mc.EntityCreeper.init(world)),
        12 => create(mc.EntityGhast, mc.EntityGhast.init(world)),
        13 => blk: {
            const e = create(mc.EntitySlime, mc.EntitySlime.init(world));
            e.data_watcher.deinit(e.gpa);
            e.data_watcher = .empty;
            try e.data_watcher.addObject(e.gpa, 0, .{ .byte = 0 });
            try e.data_watcher.addObject(e.gpa, 16, .{ .byte = 2 });
            break :blk e;
        },
        14 => create(mc.EntityFish, mc.EntityFish.initWorld(world)),
        15 => create(mc.EntityArrow, mc.EntityArrow.initWorld(world)),
        16 => blk: {
            const a = mc.EntityArrow.initWorld(world);
            a.owner = oop.cast(mc.EntityLiving, try build(world, 10, 9001));
            break :blk create(mc.EntityArrow, a);
        },
        17 => create(mc.EntitySnowball, mc.EntitySnowball.initWorld(world)),
        18, 25 => blk: {
            const f = mc.EntityFireball.initWorld(world);
            if (kind == 18) f.field_9397_j = oop.cast(mc.EntityLiving, try build(world, 10, 9002));
            f.field_9405_b = 0.1;
            f.field_9404_c = -0.037;
            f.field_9403_d = 5.0;
            break :blk create(mc.EntityFireball, f);
        },
        19 => create(mc.EntityEgg, mc.EntityEgg.initWorld(world)),
        20 => create(mc.EntityTNTPrimed, mc.EntityTNTPrimed.initWorld(world)),
        21, 22, 26 => blk: {
            const s = mc.EntityFallingSand.initWorld(world);
            s.block_id = if (kind == 21) 12 else if (kind == 22) 13 else 1;
            break :blk create(mc.EntityFallingSand, s);
        },
        else => blk: {
            const p = mc.EntityPainting.initWorld(world);
            p.art = .kebab;
            p.direction = @rem(id, 4);
            p.x_position = id;
            p.y_position = -id;
            p.z_position = 7 * id;
            break :blk create(mc.EntityPainting, p);
        },
    };
    e.entity_id = id;
    e.pos_x = 0;
    e.pos_y = 0;
    e.pos_z = 0;
    e.motion_x = 0;
    e.motion_y = 0;
    e.motion_z = 0;
    e.rotation_yaw = 0;
    e.rotation_pitch = 0;
    return e;
}

fn destroy(e: *Entity, kind: i32) void {
    switch (kind) {
        0 => {
            const p = Tracker.playerMP(oop.cast(mc.EntityPlayer, e));
            gpa.free(p.base.username);
            e.data_watcher.deinit(gpa);
            gpa.destroy(p);
        },
        1 => oop.cast(mc.EntityItem, e).destroy(),
        2, 3, 4, 24 => oop.cast(mc.EntityMinecart, e).destroy(),
        5 => oop.cast(mc.EntityBoat, e).destroy(),
        6 => oop.cast(mc.EntityPig, e).destroy(),
        7 => oop.cast(mc.EntityCow, e).destroy(),
        8 => oop.cast(mc.EntityWolf, e).destroy(),
        9 => oop.cast(mc.EntitySquid, e).destroy(),
        10 => oop.cast(mc.EntityZombie, e).destroy(),
        11 => oop.cast(mc.EntityCreeper, e).destroy(),
        12 => oop.cast(mc.EntityGhast, e).destroy(),
        13 => oop.cast(mc.EntitySlime, e).destroy(),
        14 => oop.cast(mc.EntityFish, e).destroy(),
        15, 16 => {
            const a = oop.cast(mc.EntityArrow, e);
            if (a.owner) |owner| destroy(oop.cast(Entity, owner), 10);
            a.destroy();
        },
        17 => oop.cast(mc.EntitySnowball, e).destroy(),
        18, 25 => {
            const f = oop.cast(mc.EntityFireball, e);
            if (f.field_9397_j) |owner| destroy(oop.cast(Entity, owner), 10);
            f.destroy();
        },
        19 => oop.cast(mc.EntityEgg, e).destroy(),
        20 => oop.cast(mc.EntityTNTPrimed, e).destroy(),
        21, 22, 26 => oop.cast(mc.EntityFallingSand, e).destroy(),
        else => oop.cast(mc.EntityPainting, e).destroy(),
    }
}

const Run = struct {
    world_server: WorldServer = .{ .base = .{ .rand = .init(0), .gpa = gpa } },
    worlds: [2]*WorldServer = undefined,
    player_manager: mc.PlayerManager = undefined,
    manager: Manager = undefined,
    server: Manager.MinecraftServer = undefined,
    tracker: ?*Tracker = null,
    all: std.ArrayList(Spawned) = .empty,

    fn clear(self: *Run) void {
        if (self.tracker) |t| t.deinit();
        self.tracker = null;
        for (self.all.items) |s| destroy(s.entity, s.kind);
        self.all.clearRetainingCapacity();
        self.world_server.base.player_entities.clearRetainingCapacity();
    }

    fn deinit(self: *Run) void {
        self.clear();
        self.all.deinit(gpa);
        self.world_server.base.player_entities.deinit(gpa);
    }

    fn reset(self: *Run, radius: i32) !void {
        self.clear();
        self.worlds = .{ &self.world_server, &self.world_server };
        self.player_manager.player_view_radius = radius;
        self.server = .{ .world_mngr = &self.worlds };
        self.manager = .{ .gpa = gpa, .mc_server = &self.server };
        self.manager.player_manager_obj[0] = &self.player_manager;
        self.server.config_manager = &self.manager;
        self.tracker = try Tracker.init(gpa, &self.server, 0);
    }

    fn state(self: *Run) void {
        var it = self.tracker.?.tracked_entity_set.iterator();
        while (it.next()) |node| {
            const t: *Entry = node.key;
            const e = t.tracked_entity;
            events.writer.print("e|{d}|{d}|{d}|{d}|{d}|{d}|{d}|{d}|{x}|{x}|{x}|{d}|{d}|{x}|{x}|{x}|{d}|", .{
                e.entity_id,                             t.tracking_distance_threshold,        t.field_9234_e,
                t.encoded_pos_x,                         t.encoded_pos_y,                      t.encoded_pos_z,
                t.encoded_rotation_yaw,                  t.encoded_rotation_pitch,             bits(t.last_tracked_entity_motion_x),
                bits(t.last_tracked_entity_motion_y),    bits(t.last_tracked_entity_motion_z), t.update_counter,
                @intFromBool(t.player_entities_updated), bits(e.pos_x),                        bits(e.pos_y),
                bits(e.pos_z),                           @intFromBool(e.been_attacked),
            }) catch @panic("OOM");
            var players = t.tracked_players.iterator();
            while (players.next()) |p| events.writer.print("{d},", .{oop.cast(Entity, &p.key.base).entity_id}) catch @panic("OOM");
            events.writer.writeByte('\n') catch @panic("OOM");
        }
    }

    fn bits(v: f64) u64 {
        return @bitCast(v);
    }

    fn op(self: *Run, r: *const fixture.Record) !bool {
        const i = r.arg(i32, 0);
        const a = r.arg(i32, 1);
        const b = r.arg(i32, 2);
        const c = r.arg(i32, 3);
        const t = self.tracker.?;
        const e: *Entity = if (i < 0) undefined else self.all.items[@intCast(i)].entity;
        if (r.is("join")) {
            try self.world_server.base.player_entities.append(gpa, oop.cast(mc.EntityPlayer, e));
        } else if (r.is("leave")) {
            const list = &self.world_server.base.player_entities;
            _ = list.orderedRemove(std.mem.findScalar(*mc.EntityPlayer, list.items, oop.cast(mc.EntityPlayer, e)).?);
        } else if (r.is("track")) {
            try t.trackEntity(e);
        } else if (r.is("trackII")) {
            try t.trackEntityRange(e, a, b);
        } else if (r.is("trackIIZ")) {
            try t.trackEntityMotion(e, a, b, c != 0);
        } else if (r.is("untrack")) {
            try t.untrackEntity(e);
        } else if (r.is("update")) {
            try t.updateTrackedEntities();
        } else if (r.is("send") or r.is("sendSelf")) {
            var buf: [16]u8 = undefined;
            const self_too = r.is("sendSelf");
            const packet = try mc.Packet3Chat.initMessage(gpa, try std.fmt.bufPrint(&buf, "{s}{d}", .{ if (self_too) "s" else "m", a }));
            defer packet.base.release();
            if (self_too) try t.sendPacketToTrackedPlayersAndTrackedEntity(e, &packet.base) else try t.sendPacketToTrackedPlayers(e, &packet.base);
        } else if (r.is("symm")) {
            try t.removeTrackedPlayerSymmetric(Tracker.playerMP(oop.cast(mc.EntityPlayer, e)));
        } else if (r.is("sneak")) {
            e.setSneaking(a != 0);
        } else if (r.is("attacked")) {
            e.been_attacked = true;
        } else if (r.is("sleep")) {
            oop.cast(mc.EntityPlayer, e).sleeping = a != 0;
        } else if (r.is("inv")) {
            const p = Tracker.playerMP(oop.cast(mc.EntityPlayer, e));
            p.player_inventory[@intCast(a)] = if (b < 0) null else blk: {
                const stack = &worn[worn_len % worn.len];
                worn_len += 1;
                stack.* = .init(b, 1, c);
                break :blk stack;
            };
        } else if (r.is("hold")) {
            held[held_len] = .init(a, 1, 0);
            oop.cast(mc.EntityPlayer, e).inventory.main_inventory[0] = &held[held_len];
            held_len += 1;
        } else return false;
        return true;
    }
};

fn errorName(e: anyerror) []const u8 {
    return switch (e) {
        error.EntityAlreadyTracked => "IllegalStateException",
        error.DontKnowHowToAddEntity => "IllegalArgumentException",
        error.NullPointerException => "NullPointerException",
        else => @errorName(e),
    };
}

test "who is told what about which entity is as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    events = .init(gpa);
    defer events.deinit();
    held_len = 0;

    var run: Run = .{};
    defer run.deinit();

    var line: usize = 0;
    var it = fixture.iter(@embedFile("fixtures/EntityTracker.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        errdefer std.debug.print("record {d}\n{s}", .{ line, events.written() });
        line += 1;
        if (r.is("reset")) {
            try run.reset(r.arg(i32, 0));
            events.clearRetainingCapacity();
        } else if (r.is("spawn")) {
            const kind = r.arg(i32, 0);
            try run.all.append(gpa, .{ .entity = try build(&run.world_server.base, kind, r.arg(i32, 1)), .kind = kind });
        } else if (r.is("move")) {
            const e = run.all.items[@intCast(r.arg(i32, 0))].entity;
            e.pos_x = r.arg(f64, 1);
            e.pos_y = r.arg(f64, 2);
            e.pos_z = r.arg(f64, 3);
            e.rotation_yaw = r.arg(f32, 4);
            e.rotation_pitch = r.arg(f32, 5);
            e.motion_x = r.arg(f64, 6);
            e.motion_y = r.arg(f64, 7);
            e.motion_z = r.arg(f64, 8);
        } else if (r.is("entry")) {
            const a = try build(&run.world_server.base, 5, r.arg(i32, 0));
            defer destroy(a, 5);
            const b = try build(&run.world_server.base, 6, r.arg(i32, 1));
            defer destroy(b, 6);
            a.pos_x = r.arg(f64, 2);
            a.pos_y = r.arg(f64, 3);
            a.pos_z = r.arg(f64, 4);
            a.rotation_yaw = r.arg(f32, 5);
            a.rotation_pitch = r.arg(f32, 6);
            const t = try Entry.init(gpa, a, 64, 3, true);
            defer t.destroy();
            const u = try Entry.init(gpa, b, 1, 1, false);
            defer u.destroy();
            try r.expect(bool, 0, t.equals(u));
            try r.expect(i32, 1, t.hashCode());
            try r.expect(i32, 2, t.encoded_pos_x);
            try r.expect(i32, 3, t.encoded_pos_y);
            try r.expect(i32, 4, t.encoded_pos_z);
            try r.expect(i32, 5, t.encoded_rotation_yaw);
            try r.expect(i32, 6, t.encoded_rotation_pitch);
        } else {
            const known = run.op(r) catch |e| blk: {
                note("err|{s}", .{errorName(e)});
                break :blk true;
            };
            if (known) {
                run.state();
                try r.expectHashBytes(0, events.written());
                events.clearRetainingCapacity();
            } else try cov.skip(gpa, &rec);
        }
    }
    try cov.finish();
}
