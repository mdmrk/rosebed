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
        .handleEntityMetadata = record("handleEntityMetadata", mc.Packet40EntityMetadata),
        .handlePreChunk = record("handlePreChunk", mc.Packet50PreChunk),
        .handleMapChunk = record("handleMapChunk", mc.Packet51MapChunk),
        .handleMultiBlockChange = record("handleMultiBlockChange", mc.Packet52MultiBlockChange),
        .handleBlockChange = record("handleBlockChange", mc.Packet53BlockChange),
        .handleNotePlay = record("handleNotePlay", mc.Packet54PlayNoteBlock),
        .handleExplosion = record("handleExplosion", mc.Packet60Explosion),
        .handleDoorChange = record("handleDoorChange", mc.Packet61DoorChange),
        .handleBed = record("handleBed", mc.Packet70Bed),
        .handleWeather = record("handleWeather", mc.Packet71Weather),
    };
};

const classes = .{
    mc.Packet40EntityMetadata,   mc.Packet50PreChunk,    mc.Packet51MapChunk,
    mc.Packet52MultiBlockChange, mc.Packet53BlockChange, mc.Packet54PlayNoteBlock,
    mc.Packet60Explosion,        mc.Packet61DoorChange,  mc.Packet70Bed,
    mc.Packet71Weather,
};

fn digest(w: *std.Io.Writer, values: anytype) !void {
    var h: i32 = 0;
    for (values) |v| h = h *% 31 +% v;
    try w.print("{d}:{d}", .{ values.len, h });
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
                .string => |v| {
                    var it: java.string.Utf16Iterator = .{ .bytes = v };
                    while (it.next()) |unit| try w.print("{d},", .{unit});
                },
                .item_stack => |s| try w.print("{d},{d},{d}", .{ s.item_id, s.stack_size, s.getItemDamage() }),
                .chunk_coordinates => |c| try w.print("{d},{d},{d}", .{ c.x, c.y, c.z }),
            }
        } else try w.writeAll("null");
        try w.writeByte('|');
    }
}

fn dumpField(w: *std.Io.Writer, comptime name: []const u8, value: anytype) !void {
    const F = @TypeOf(value.*);
    if (F == f32) {
        const v: f32 = if (std.math.isNan(value.*)) @bitCast(@as(u32, 0x7fc00000)) else value.*;
        try w.print("{d}", .{@as(i32, @bitCast(v))});
    } else if (F == f64) {
        const v: f64 = if (std.math.isNan(value.*)) @bitCast(@as(u64, 0x7ff8000000000000)) else value.*;
        try w.print("{d}", .{@as(i64, @bitCast(v))});
    } else if (F == bool) {
        try w.print("{d}", .{@intFromBool(value.*)});
    } else if (F == i32) {
        try w.print("{d}", .{value.*});
    } else if (comptime std.mem.eql(u8, name, "field_21048_b")) {
        if (value.*) |list| try dumpList(w, list.items) else try w.writeAll("null");
    } else if (comptime std.mem.eql(u8, name, "destroyed_block_positions")) {
        if (value.*) |*set| {
            var copy = set.*;
            var it = copy.iterator();
            while (it.next()) |node| try w.print("{d},{d},{d}|", .{ node.key.x, node.key.y, node.key.z });
        } else try w.writeAll("null");
    } else {
        if (value.*) |array| try digest(w, array) else try w.writeAll("null");
    }
    try w.writeByte(';');
}

fn dumpPacket(w: *std.Io.Writer, p: *Packet) !void {
    try w.print("{d};", .{@intFromBool(p.is_chunk_data_packet)});
    inline for (classes) |T| {
        if (T.packet_id == p.getPacketId()) {
            const value = oop.cast(T, p);
            inline for (@typeInfo(T).@"struct".field_names) |name| {
                if (comptime !std.mem.eql(u8, name, "base")) try dumpField(w, name, &@field(value, name));
            }
            return;
        }
    }
    unreachable;
}

fn expectState(r: *const fixture.Record, at: usize, p: *Packet) !void {
    var fields: [8192]u8 = undefined;
    var fw: std.Io.Writer = .fixed(&fields);
    try dumpPacket(&fw, p);
    try std.testing.expectEqualStrings(r.ret([]const u8, at), fw.buffered());
    var bytes: [32768]u8 = undefined;
    var w: std.Io.Writer = .fixed(&bytes);
    var written: []const u8 = "";
    if (Packet.writePacket(p, &w)) {
        written = w.buffered();
    } else |e| try std.testing.expect(e == error.NullPointer or e == error.IndexOutOfBounds);
    try r.expectHashBytes(at + 1, written);
    try r.expect(i32, at + 2, p.getPacketSize());
    var handler: Handler = .{};
    p.processPacket(.{ .ptr = &handler, .vtable = &Handler.vtable });
    try std.testing.expectEqualStrings(r.ret([]const u8, at + 3), handler.called);
}

fn newPacket(gpa: std.mem.Allocator, id: i32) !*Packet {
    return (try Packet.getNewPacket(gpa, id)).?;
}

test "packets 40 to 71 read, write and dispatch as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/Packets2.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            const p = try newPacket(gpa, r.arg(i32, 0));
            defer p.release();
            try expectState(r, 0, p);
        } else if (r.is("read")) {
            const p = try newPacket(gpa, r.arg(i32, 0));
            defer p.release();
            var buf: [32768]i8 = undefined;
            var in: std.Io.Reader = .fixed(@ptrCast(fixture.parseArray(i8, r.args[1], &buf)));
            var status: i32 = 0;
            p.vtable.readPacketData(p, &in) catch |e| {
                status = switch (e) {
                    error.EndOfStream => 1,
                    error.NegativeArraySize => 3,
                    else => 2,
                };
            };
            try r.expect(i32, 0, status);
            if (status != 0) continue;
            try r.expect(i32, 1, @intCast(in.bufferedLen()));
            try expectState(r, 2, p);
        } else if (r.is("weather")) {
            var entity: mc.Entity = .{ .kind = if (r.arg(bool, 0)) .lightning_bolt else .pig };
            entity.entity_id = r.arg(i32, 1);
            entity.pos_x = r.arg(f64, 2);
            entity.pos_y = r.arg(f64, 3);
            entity.pos_z = r.arg(f64, 4);
            const p = try mc.Packet71Weather.initEntity(gpa, &entity);
            defer p.base.release();
            try expectState(r, 0, &p.base);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}

fn expectPacket(r: *const fixture.Record, p: *Packet) !void {
    defer p.release();
    var bytes: [32768]u8 = undefined;
    var w: std.Io.Writer = .fixed(&bytes);
    try Packet.writePacket(p, &w);
    try r.expectHashBytes(0, w.buffered());
    try r.expect(i32, 1, p.getPacketSize());
    try r.expect(bool, 2, p.is_chunk_data_packet);
}

const Chunks = struct {
    var one: *mc.Chunk = undefined;

    fn get(_: *anyopaque, _: i32, _: i32) *mc.Chunk {
        return one;
    }
};

test "the server's packet constructors" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var light: mc.World.LightHooks.VTable = undefined;
    light.getChunkFromChunkCoords = Chunks.get;
    var world: mc.World = .{ .rand = .init(0), .gpa = gpa };
    world.light_hooks = .{ .ptr = &world, .vtable = &light };
    var chunk: ?*mc.Chunk = null;
    defer if (chunk) |c| c.deinit();
    var watcher: mc.DataWatcher = .empty;
    defer watcher.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/Packets2.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("preChunk")) {
            try expectPacket(r, &(try mc.Packet50PreChunk.initPreChunk(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(bool, 2))).base);
        } else if (r.is("note")) {
            try expectPacket(r, &(try mc.Packet54PlayNoteBlock.initNote(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4))).base);
        } else if (r.is("door")) {
            try expectPacket(r, &(try mc.Packet61DoorChange.initEvent(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4))).base);
        } else if (r.is("bed")) {
            try expectPacket(r, &(try mc.Packet70Bed.initReason(gpa, r.arg(i32, 0))).base);
        } else if (r.is("watcher")) {
            const kind = r.arg(i32, 0);
            const b = r.arg(i32, 2);
            watcher.deinit(gpa);
            watcher = .empty;
            try watcher.addObject(gpa, 0, .{ .byte = @truncate(r.arg(i32, 1)) });
            try watcher.addObject(gpa, 16, .{ .int = b });
            try watcher.addObject(gpa, 17, .{ .string = "ab" });
            if (kind != 0) try watcher.updateObject(gpa, 16, .{ .int = if (kind == 1) b else r.arg(i32, 3) });
            if (kind == 3) {
                var text: [8]u8 = undefined;
                try watcher.updateObject(gpa, 17, .{ .string = try std.fmt.bufPrint(&text, "cd{d}", .{r.arg(i32, 5)}) });
                try watcher.updateObject(gpa, 0, .{ .byte = @truncate(r.arg(i32, 4)) });
            }
        } else if (r.is("metadata")) {
            try expectPacket(r, &(try mc.Packet40EntityMetadata.initWatcher(gpa, r.arg(i32, 0), &watcher)).base);
        } else if (r.is("explosion")) {
            var set: mc.Packet60Explosion.Positions = .empty;
            defer set.deinit(gpa);
            var xyz: [1024]i32 = undefined;
            const all = fixture.parseArray(i32, r.args[5], &xyz);
            const n: usize = @intCast(r.arg(i32, 4));
            for (0..all.len / 3) |i| _ = try set.add(gpa, .init(all[i * 3], all[i * 3 + 1], all[i * 3 + 2]));
            for (n..all.len / 3) |i| _ = set.remove(gpa, .init(all[i * 3], all[i * 3 + 1], all[i * 3 + 2]));
            try expectPacket(r, &(try mc.Packet60Explosion.initExplosion(gpa, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f32, 3), &set)).base);
        } else if (r.is("chunk")) {
            if (chunk) |c| c.deinit();
            chunk = null;
            const blocks = try gpa.alloc(i8, 32768);
            _ = fixture.parseArray(i8, r.args[0], blocks);
            chunk = try mc.Chunk.initBlocks(gpa, &world, blocks, 0, 0);
            var data: [16384]i8 = undefined;
            _ = fixture.parseArray(i8, r.args[1], &data);
            @memcpy(std.mem.sliceAsBytes(chunk.?.data.data), std.mem.sliceAsBytes(&data));
            Chunks.one = chunk.?;
        } else if (r.is("multi")) {
            var ci: [16]i32 = undefined;
            var coords: [16]i16 = undefined;
            const all = fixture.parseArray(i32, r.args[2], &ci);
            for (all, coords[0..all.len]) |v, *c| c.* = @intCast(v);
            try expectPacket(r, &(try mc.Packet52MultiBlockChange.initChanges(gpa, r.arg(i32, 0), r.arg(i32, 1), &coords, r.arg(i32, 3), &world)).base);
        } else if (r.is("block")) {
            try expectPacket(r, &(try mc.Packet53BlockChange.initBlock(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), &world)).base);
        } else if (r.is("map")) {
            const p = try mc.Packet51MapChunk.initRegion(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5), &world);
            defer p.base.release();
            // Read it back: the compressed bytes themselves differ from Java's.
            var bytes: [65536]u8 = undefined;
            var w: std.Io.Writer = .fixed(&bytes);
            try p.writePacketData(&w);
            const back = try mc.Packet51MapChunk.init(gpa);
            defer back.base.release();
            var in: std.Io.Reader = .fixed(w.buffered());
            try back.readPacketData(&in);
            try r.expect(i32, 0, @intCast(back.chunk.?.len));
            try r.expectHashBytes(1, @ptrCast(back.chunk.?));
            try r.expect(bool, 2, p.base.is_chunk_data_packet);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
