const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Packet = mc.NetworkManager.Packet;
const NetHandler = mc.NetworkManager.NetHandler;

const Handler = struct {
    called: []const u8 = "-",

    fn isServerHandler(_: *anyopaque) bool {
        return false;
    }

    fn record(comptime name: []const u8, comptime T: type) *const fn (*anyopaque, *T) void {
        return &struct {
            fn handle(ptr: *anyopaque, _: *T) void {
                const self: *Handler = @ptrCast(@alignCast(ptr));
                self.called = name;
            }
        }.handle;
    }

    const vtable: NetHandler.VTable = .{
        .isServerHandler = isServerHandler,
        .handleNamedEntitySpawn = record("handleNamedEntitySpawn", mc.Packet20NamedEntitySpawn),
        .handlePickupSpawn = record("handlePickupSpawn", mc.Packet21PickupSpawn),
        .handleCollect = record("handleCollect", mc.Packet22Collect),
        .handleVehicleSpawn = record("handleVehicleSpawn", mc.Packet23VehicleSpawn),
        .handleMobSpawn = record("handleMobSpawn", mc.Packet24MobSpawn),
        .handlePainting = record("handlePainting", mc.Packet25EntityPainting),
        .handlePosition = record("handlePosition", mc.Packet27Position),
        .handleEntityVelocity = record("handleEntityVelocity", mc.Packet28EntityVelocity),
        .handleDestroyEntity = record("handleDestroyEntity", mc.Packet29DestroyEntity),
        .handleEntity = record("handleEntity", mc.Packet30Entity),
        .handleEntityTeleport = record("handleEntityTeleport", mc.Packet34EntityTeleport),
        .handleEntityStatus = record("handleEntityStatus", mc.Packet38EntityStatus),
        .handleAttachEntity = record("handleAttachEntity", mc.Packet39AttachEntity),
    };
};

const classes = .{
    mc.Packet20NamedEntitySpawn,  mc.Packet21PickupSpawn,    mc.Packet22Collect,
    mc.Packet23VehicleSpawn,      mc.Packet24MobSpawn,       mc.Packet25EntityPainting,
    mc.Packet27Position,          mc.Packet28EntityVelocity, mc.Packet29DestroyEntity,
    mc.Packet30Entity,            mc.Packet31RelEntityMove,  mc.Packet32EntityLook,
    mc.Packet33RelEntityMoveLook, mc.Packet34EntityTeleport, mc.Packet38EntityStatus,
    mc.Packet39AttachEntity,
};

fn newPacket(gpa: std.mem.Allocator, id: i32) !*Packet {
    inline for (classes) |T| {
        if (T.packet_id == id) return oop.cast(Packet, try T.init(gpa));
    }
    unreachable;
}

fn units(w: *std.Io.Writer, string: []const u8) !void {
    var it: java.string.Utf16Iterator = .{ .bytes = string };
    while (it.next()) |unit| try w.print("{d},", .{unit});
}

fn dumpList(w: *std.Io.Writer, list: []const ?mc.WatchableObject) !void {
    for (list) |maybe| {
        if (maybe) |watchable| {
            try w.print("{d},{d},", .{ watchable.getObjectType(), watchable.getDataValueId() });
            switch (watchable.watched_object) {
                .byte => |v| try w.print("{d}", .{v}),
                .short => |v| try w.print("{d}", .{v}),
                .int => |v| try w.print("{d}", .{v}),
                .float => |v| try w.print("{d}", .{@as(i32, @bitCast(v))}),
                .string => |v| try units(w, v),
                .item_stack => |s| try w.print("{d},{d},{d}", .{ s.item_id, s.stack_size, s.getItemDamage() }),
                .chunk_coordinates => |c| try w.print("{d},{d},{d}", .{ c.x, c.y, c.z }),
            }
        } else try w.writeAll("null");
        try w.writeByte('|');
    }
}

/// The fields below the Packet part, formatted like the Java side does.
fn dump(w: *std.Io.Writer, value: anytype) !void {
    const info = @typeInfo(@TypeOf(value.*)).@"struct";
    inline for (info.field_names, info.field_types) |name, F| {
        if (comptime std.mem.eql(u8, name, "base")) {
            if (F != Packet) try dump(w, &value.base);
        } else if (comptime !std.mem.eql(u8, name, "meta_data")) {
            const v = @field(value, name);
            if (F == f32) {
                try w.print("{d}", .{@as(i32, @bitCast(v))});
            } else if (F == bool) {
                try w.print("{d}", .{@intFromBool(v)});
            } else if (F == ?[]const u8) {
                if (v) |string| try units(w, string) else try w.writeAll("null");
            } else if (comptime std.mem.eql(u8, name, "received_metadata")) {
                if (value.getMetadata()) |list| try dumpList(w, list) else try w.writeAll("null");
            } else try w.print("{d}", .{v});
            try w.writeByte(';');
        }
    }
}

fn dumpPacket(w: *std.Io.Writer, p: *Packet) !void {
    const id = p.getPacketId();
    inline for (classes) |T| {
        if (T.packet_id == id) return dump(w, oop.cast(T, p));
    }
    unreachable;
}

fn expectBytes(r: *const fixture.Record, i: usize, actual: []const u8) !void {
    var buf: [1024]i8 = undefined;
    try std.testing.expectEqualSlices(i8, fixture.parseArray(i8, r.rets[i], &buf), @ptrCast(actual));
}

fn expectState(r: *const fixture.Record, at: usize, p: *Packet) !void {
    var fields: [4096]u8 = undefined;
    var fw: std.Io.Writer = .fixed(&fields);
    try dumpPacket(&fw, p);
    try std.testing.expectEqualStrings(r.ret([]const u8, at), fw.buffered());
    var bytes: [1024]u8 = undefined;
    var w: std.Io.Writer = .fixed(&bytes);
    var written: []const u8 = "";
    if (Packet.writePacket(p, &w)) {
        written = w.buffered();
    } else |e| try std.testing.expectEqual(error.NullPointer, e);
    try expectBytes(r, at + 1, written);
    try r.expect(i32, at + 2, p.getPacketSize());
    var handler: Handler = .{};
    p.processPacket(.{ .ptr = &handler, .vtable = &Handler.vtable });
    try std.testing.expectEqualStrings(r.ret([]const u8, at + 3), handler.called);
}

/// The WTF-8 form of the UTF-16 units of argument `i`.
fn text(gpa: std.mem.Allocator, r: *const fixture.Record, i: usize) ![]u8 {
    var buf: [64]i32 = undefined;
    const u = fixture.parseArray(i32, r.args[i], &buf);
    var bytes: [200]u8 = undefined;
    var w: std.Io.Writer = .fixed(&bytes);
    try w.writeInt(i16, @intCast(u.len), .big);
    for (u) |unit| try w.writeInt(u16, @intCast(unit), .big);
    var in: std.Io.Reader = .fixed(w.buffered());
    return Packet.readString(gpa, &in, std.math.maxInt(i16));
}

/// The arguments the Java side writes for an entity, from argument `at`.
fn place(e: *mc.Entity, r: *const fixture.Record, at: usize) void {
    e.entity_id = r.arg(i32, at);
    e.pos_x = r.arg(f64, at + 1);
    e.pos_y = r.arg(f64, at + 2);
    e.pos_z = r.arg(f64, at + 3);
    e.motion_x = r.arg(f64, at + 4);
    e.motion_y = r.arg(f64, at + 5);
    e.motion_z = r.arg(f64, at + 6);
    e.rotation_yaw = r.arg(f32, at + 7);
    e.rotation_pitch = r.arg(f32, at + 8);
}

fn construct(gpa: std.mem.Allocator, r: *const fixture.Record) !?*Packet {
    if (r.is("new")) return try newPacket(gpa, r.arg(i32, 0));
    if (r.is("player")) {
        var player: mc.EntityPlayer = .{};
        place(&player.base.base, r, 0);
        const name = try text(gpa, r, 9);
        defer gpa.free(name);
        player.username = name;
        const held = r.arg(i32, 10);
        var stack: mc.ItemStack = .init(held, 1, 0);
        if (held >= 0) player.inventory.main_inventory[0] = &stack;
        return &(try mc.Packet20NamedEntitySpawn.initPlayer(gpa, &player)).base;
    }
    if (r.is("item")) {
        var item: mc.EntityItem = .{ .base = .{ .kind = .item } };
        place(&item.base, r, 0);
        item.item = .init(r.arg(i32, 9), r.arg(i32, 10), r.arg(i32, 11));
        return &(try mc.Packet21PickupSpawn.initItem(gpa, &item)).base;
    }
    if (r.is("mob")) {
        const kinds = [_]mc.Entity.Kind{ .pig, .zombie, .ghast, .wolf };
        var mob: mc.EntityLiving = .{};
        mob.base.kind = kinds[@intCast(r.arg(i32, 0))];
        place(&mob.base, r, 1);
        defer mob.base.data_watcher.deinit(gpa);
        const name = try text(gpa, r, 12);
        defer gpa.free(name);
        try mob.base.data_watcher.addObject(gpa, 0, .{ .byte = @intCast(r.arg(i32, 10)) });
        try mob.base.data_watcher.addObject(gpa, 16, .{ .int = r.arg(i32, 11) });
        try mob.base.data_watcher.addObject(gpa, 4, .{ .string = name });
        return &(try mc.Packet24MobSpawn.initMob(gpa, &mob)).base;
    }
    if (r.is("painting")) {
        var painting: mc.EntityPainting = .{ .base = .{ .kind = .painting } };
        place(&painting.base, r, 0);
        painting.x_position = r.arg(i32, 9);
        painting.y_position = r.arg(i32, 10);
        painting.z_position = r.arg(i32, 11);
        painting.direction = r.arg(i32, 12);
        painting.art = mc.EnumArt.values()[@intCast(r.arg(i32, 13))];
        return &(try mc.Packet25EntityPainting.initPainting(gpa, &painting)).base;
    }
    if (r.is("velocity") or r.is("teleport")) {
        var entity: mc.Entity = .{};
        place(&entity, r, 0);
        if (r.is("velocity")) return &(try mc.Packet28EntityVelocity.initEntity(gpa, &entity)).base;
        return &(try mc.Packet34EntityTeleport.initEntity(gpa, &entity)).base;
    }
    if (r.is("velocityAt")) return &(try mc.Packet28EntityVelocity.initVelocity(gpa, r.arg(i32, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f64, 3))).base;
    return null;
}

test "packets 20 to 39 read, write and dispatch as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/Packets1.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("read")) {
            const p = try newPacket(gpa, r.arg(i32, 0));
            defer p.release();
            var buf: [1024]i8 = undefined;
            var in: std.Io.Reader = .fixed(@ptrCast(fixture.parseArray(i8, r.args[1], &buf)));
            var status: i32 = 0;
            p.vtable.readPacketData(p, &in) catch |e| {
                status = if (e == error.EndOfStream) 1 else 2;
            };
            try r.expect(i32, 0, status);
            if (status != 0) continue;
            try r.expect(i32, 1, @intCast(in.bufferedLen()));
            try expectState(r, 2, p);
        } else if (try construct(gpa, r)) |p| {
            defer p.release();
            try expectState(r, 0, p);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}

fn byte(r: *const fixture.Record, i: usize) i8 {
    return @intCast(r.arg(i32, i));
}

test "the server's packet constructors and getters" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var entity: mc.Entity = .{};
    var vehicle: mc.Entity = .{};

    var it = fixture.iter(@embedFile("fixtures/Packets1.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("getters")) {
            const p = try mc.Packet27Position.init(gpa);
            defer p.base.release();
            var buf: [32]i8 = undefined;
            var in: std.Io.Reader = .fixed(@ptrCast(fixture.parseArray(i8, r.args[0], &buf)));
            try p.readPacketData(&in);
            try r.expect(f32, 0, p.func_22031_c());
            try r.expect(f32, 1, p.func_22029_d());
            try r.expect(f32, 2, p.func_22028_e());
            try r.expect(f32, 3, p.func_22033_f());
            try r.expect(bool, 4, p.func_22032_g());
            try r.expect(bool, 5, p.func_22030_h());
            continue;
        }
        const p: *Packet = if (r.is("collect"))
            &(try mc.Packet22Collect.initCollect(gpa, r.arg(i32, 0), r.arg(i32, 1))).base
        else if (r.is("vehicle") or r.is("thrown")) blk: {
            entity.entity_id = r.arg(i32, 0);
            entity.pos_x = r.arg(f64, 1);
            entity.pos_y = r.arg(f64, 2);
            entity.pos_z = r.arg(f64, 3);
            if (r.is("vehicle")) break :blk &(try mc.Packet23VehicleSpawn.initVehicle(gpa, &entity, r.arg(i32, 4))).base;
            entity.motion_x = r.arg(f64, 4);
            entity.motion_y = r.arg(f64, 5);
            entity.motion_z = r.arg(f64, 6);
            break :blk &(try mc.Packet23VehicleSpawn.initThrown(gpa, &entity, r.arg(i32, 7), r.arg(i32, 8))).base;
        } else if (r.is("destroy"))
            &(try mc.Packet29DestroyEntity.initId(gpa, r.arg(i32, 0))).base
        else if (r.is("entity"))
            &(try mc.Packet30Entity.initId(gpa, r.arg(i32, 0))).base
        else if (r.is("move"))
            &(try mc.Packet31RelEntityMove.initMove(gpa, r.arg(i32, 0), byte(r, 1), byte(r, 2), byte(r, 3))).base.base
        else if (r.is("look"))
            &(try mc.Packet32EntityLook.initLook(gpa, r.arg(i32, 0), byte(r, 1), byte(r, 2))).base.base
        else if (r.is("moveLook"))
            &(try mc.Packet33RelEntityMoveLook.initMoveLook(gpa, r.arg(i32, 0), byte(r, 1), byte(r, 2), byte(r, 3), byte(r, 4), byte(r, 5))).base.base
        else if (r.is("teleport"))
            &(try mc.Packet34EntityTeleport.initPosition(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), byte(r, 4), byte(r, 5))).base
        else if (r.is("status"))
            &(try mc.Packet38EntityStatus.initStatus(gpa, r.arg(i32, 0), byte(r, 1))).base
        else if (r.is("attach")) blk: {
            entity.entity_id = r.arg(i32, 0);
            vehicle.entity_id = r.arg(i32, 2);
            break :blk &(try mc.Packet39AttachEntity.initAttach(gpa, &entity, if (r.arg(bool, 1)) &vehicle else null)).base;
        } else {
            try cov.skip(gpa, &rec);
            continue;
        };
        defer p.release();
        var bytes: [256]u8 = undefined;
        var w: std.Io.Writer = .fixed(&bytes);
        try Packet.writePacket(p, &w);
        try expectBytes(r, 0, w.buffered());
        try r.expect(i32, 1, p.getPacketSize());
    }
    try cov.finish();
}
