const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const Block = mc.Block;
const Item = mc.Item;
const StatList = mc.StatList;
const StatBase = mc.StatBase;
const AchievementList = mc.AchievementList;
const Writer = mc.StatFileWriter;

const io = std.testing.io;

fn idOf(s: ?*StatBase) i32 {
    return if (s) |x| x.stat_id else -1;
}

fn expectInts(r: *const fixture.Record, i: usize, actual: []const i32) !void {
    var buf: [4096]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[i], &buf), actual);
}

fn unescape(text: []const u8, buf: []u8) []u8 {
    var n: usize = 0;
    var i: usize = 0;
    while (i < text.len) : (i += 1) {
        var c = text[i];
        if (c == '\\') {
            i += 1;
            c = switch (text[i]) {
                'n' => '\n',
                't' => '\t',
                else => text[i],
            };
        }
        buf[n] = c;
        n += 1;
    }
    return buf[0..n];
}

fn sorted(gpa: std.mem.Allocator, map: *Writer.Map, out: *[64]i32) ![]i32 {
    var pairs: std.ArrayList([2]i32) = .empty;
    defer pairs.deinit(gpa);
    var it = map.iterator();
    while (it.next()) |node| try pairs.append(gpa, .{ node.key.stat_id, node.value });
    std.mem.sort([2]i32, pairs.items, {}, struct {
        fn less(_: void, a: [2]i32, b: [2]i32) bool {
            return a[0] < b[0];
        }
    }.less);
    for (pairs.items, 0..) |p, i| out[i * 2 ..][0..2].* = p;
    return out[0 .. pairs.items.len * 2];
}

// A LinkedHashMap stand-in: the JSON writer keeps the order of the pairs.
const Ordered = struct {
    const Node = struct { key: *StatBase, value: i32 };
    nodes: [8]Node = undefined,
    len: usize = 0,
    at: usize = 0,

    pub fn iterator(self: *const Ordered) Ordered {
        return self.*;
    }

    pub fn next(self: *Ordered) ?*const Node {
        if (self.at == self.len) return null;
        self.at += 1;
        return &self.nodes[self.at - 1];
    }
};

fn fillMap(gpa: std.mem.Allocator, map: *Writer.Map, pairs: []const i32) !void {
    var i: usize = 0;
    while (i < pairs.len) : (i += 2) _ = try map.put(gpa, StatList.func_27361_a(pairs[i]).?, pairs[i + 1]);
}

test "stats, achievements and the stat file text are those of b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify, Item.itemsList };
    defer {
        StatList.reset();
        Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify, Item.itemsList = saved;
    }
    Block.blocksList = @splat(null);
    Item.itemsList = @splat(null);
    StatList.reset();
    mc.Material.clinit();
    mc.Blocks.clinit();
    Item.itemsList = @splat(null);

    var items: std.heap.ArenaAllocator = .init(gpa);
    defer items.deinit();

    var writer: Writer = .{ .gpa = gpa };
    defer {
        writer.field_25101_b.deinit(gpa);
        writer.field_25102_a.deinit(gpa);
    }
    var minecraft: mc.Minecraft = .{};
    var settings: mc.GameSettings = .{};
    minecraft.game_settings = &settings;
    var formatter: mc.StatStringFormatKeyInv = .init(&minecraft);

    var text_buf: [4096]u8 = undefined;
    var got_buf: [4096]u8 = undefined;

    var it = fixture.iter(@embedFile("fixtures/StatList.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("item")) {
            const id = r.arg(i32, 0);
            const item = try items.allocator().create(Item);
            item.init(.plain, id -% 256);
            const name = r.arg([]const u8, 1);
            item.item_name = if (std.mem.eql(u8, name, "-")) null else name;
            item.max_damage = r.arg(i32, 2);
            item.has_subtypes = r.arg(bool, 3);
            var buf: [Item.name_buf_len]u8 = undefined;
            try r.expect([]const u8, 0, item.getStatName(&buf));
        } else if (r.is("init")) {
            // The order Java runs these in when Block is the first class touched.
            StatList.func_27360_a();
            StatList.func_25151_b();
            StatList.func_25154_a();
        } else if (r.is("stat")) {
            const s = StatList.func_27361_a(r.arg(i32, 0)).?;
            const class = switch (s.kind) {
                .base => "StatBase",
                .basic => "StatBasic",
                .crafting => "StatCrafting",
                .achievement => "Achievement",
            };
            try r.expect([]const u8, 0, class);
            try r.expect([]const u8, 1, s.toString());
            try r.expect([]const u8, 2, s.stat_guid orelse "-");
            try r.expect(bool, 3, s.field_27088_g);
            const t = s.field_26902_a.vtable;
            try r.expect(i32, 4, if (t == StatBase.field_27087_i.vtable) 0 else if (t == StatBase.field_27086_j.vtable) 1 else 2);
            try r.expect(bool, 5, java.oop.virtual(StatBase, "func_25067_a", s, .{}));
        } else if (r.is("list")) {
            const lists = [_][]*StatBase{ StatList.field_25188_a.items, StatList.field_25187_b.items, StatList.field_25186_c.items, StatList.field_25185_d.items };
            var buf: [4096]i32 = undefined;
            const list = lists[@intCast(r.arg(i32, 0))];
            for (list, buf[0..list.len]) |s, *out| out.* = s.stat_id;
            try expectInts(r, 0, buf[0..list.len]);
        } else if (r.is("array")) {
            const arrays = [_][]?*StatBase{ &StatList.mineBlockStatArray, &StatList.field_25172_A, &StatList.field_25170_B, &StatList.field_25158_z };
            var buf: [4096]i32 = undefined;
            var n: usize = 0;
            for (arrays[@intCast(r.arg(i32, 0))], 0..) |maybe, i| {
                const s = maybe orelse continue;
                buf[n] = @intCast(i);
                buf[n + 1] = s.stat_id;
                n += 2;
            }
            try expectInts(r, 0, buf[0..n]);
        } else if (r.is("crafting")) {
            const s = StatList.func_27361_a(r.arg(i32, 0)).?;
            try r.expect(i32, 0, java.oop.cast(mc.StatCrafting, s).func_25072_b());
        } else if (r.is("achievement")) {
            const s = StatList.func_27361_a(r.arg(i32, 0)).?;
            const a = java.oop.cast(mc.Achievement, s);
            try r.expect(i32, 0, a.display_column);
            try r.expect(i32, 1, a.display_row);
            try r.expect(i32, 2, if (a.parent_achievement) |p| p.base.stat_id else -1);
            try r.expect(bool, 3, a.getSpecial());
            const desc = try a.getDescription(gpa);
            defer gpa.free(desc);
            try r.expect([]const u8, 4, desc);
            try r.expect(i32, 5, a.the_item_stack.item_id);
            try r.expect(i32, 6, a.the_item_stack.stack_size);
            try r.expect(i32, 7, a.the_item_stack.item_damage);
        } else if (r.is("bounds")) {
            try r.expect(i32, 0, AchievementList.minDisplayColumn);
            try r.expect(i32, 1, AchievementList.minDisplayRow);
            try r.expect(i32, 2, AchievementList.maxDisplayColumn);
            try r.expect(i32, 3, AchievementList.maxDisplayRow);
        } else if (r.is("lookup")) {
            try r.expect(i32, 0, idOf(StatList.func_27361_a(r.arg(i32, 0))));
        } else if (r.is("format")) {
            const types = [_]mc.IStatType{ StatBase.field_27087_i, StatBase.field_27086_j, StatBase.field_27085_k };
            const s = try types[@intCast(r.arg(i32, 0))].func_27192_a(gpa, r.arg(i32, 1));
            defer gpa.free(s);
            try r.expect([]const u8, 0, s);
        } else if (r.is("decimal")) {
            const s = try StatBase.func_27081_j().format(gpa, r.arg(f64, 0));
            defer gpa.free(s);
            try r.expect([]const u8, 0, s);
        } else if (r.is("writer")) {
            writer.field_25101_b.deinit(gpa);
            writer.field_25102_a.deinit(gpa);
            writer = .{ .gpa = gpa };
        } else if (r.is("op")) {
            var pair_buf: [16]i32 = undefined;
            const pairs = fixture.parseArray(i32, r.args[3], &pair_buf);
            var map: Writer.Map = .empty;
            defer map.deinit(gpa);
            try fillMap(gpa, &map, pairs);
            switch (r.arg(i32, 0)) {
                0 => try writer.readStat(StatList.func_27361_a(r.arg(i32, 1)).?, r.arg(i32, 2)),
                1 => try writer.func_27179_a(&map),
                2 => try writer.func_27180_b(&map),
                3 => try writer.func_27187_c(&map),
                else => {
                    try writer.func_27179_a(null);
                    try writer.func_27180_b(null);
                    try writer.func_27187_c(null);
                },
            }
            try r.expect(bool, 0, writer.field_27189_c);
            var out: [64]i32 = undefined;
            try expectInts(r, 1, try sorted(gpa, &writer.field_25102_a, &out));
            var copy = try writer.func_27176_a();
            defer copy.deinit(gpa);
            try expectInts(r, 2, try sorted(gpa, &copy, &out));
        } else if (r.is("query")) {
            const a = java.oop.cast(mc.Achievement, StatList.func_27361_a(r.arg(i32, 0)).?);
            try r.expect(bool, 0, writer.hasAchievementUnlocked(a));
            try r.expect(bool, 1, writer.func_27181_b(a));
            try r.expect(i32, 2, writer.writeStat(StatList.func_27361_a(r.arg(i32, 1)).?));
        } else if (r.is("json") or r.is("noSession")) {
            var pair_buf: [16]i32 = undefined;
            const pairs = fixture.parseArray(i32, r.args[r.n_args - 1], &pair_buf);
            var map: Ordered = .{};
            var i: usize = 0;
            while (i < pairs.len) : (i += 2) {
                map.nodes[map.len] = .{ .key = StatList.func_27361_a(pairs[i]).?, .value = pairs[i + 1] };
                map.len += 1;
            }
            const user = r.arg([]const u8, 0);
            const json = try Writer.func_27185_a(gpa, if (std.mem.eql(u8, user, "-")) null else user, if (r.is("json")) r.arg([]const u8, 1) else null, &map);
            defer gpa.free(json);
            const n = std.mem.replace(u8, json, "\r", "", &got_buf);
            try std.testing.expectEqualStrings(unescape(r.rets[0][2..], &text_buf), got_buf[0 .. json.len - n]);
        } else if (r.is("parse")) {
            const text = unescape(r.args[0][2..], &text_buf);
            var result: []const u8 = "map";
            var out: [64]i32 = undefined;
            var ints: []i32 = out[0..0];
            if (Writer.func_27177_a(gpa, text)) |maybe| {
                if (maybe) |found| {
                    var map = found;
                    defer map.deinit(gpa);
                    ints = try sorted(gpa, &map, &out);
                } else result = "null";
            } else |e| switch (e) {
                error.BadStats => result = "throws",
                else => return e,
            }
            try r.expect([]const u8, 0, result);
            try expectInts(r, 1, ints);
        } else if (r.is("keyName")) {
            try r.expect([]const u8, 0, mc.StatStringFormatKeyInv.keyName(r.arg(i32, 0)) orelse "null");
        } else if (r.is("describe")) {
            settings.key_bind_inventory.key_code = r.arg(i32, 0);
            const open = AchievementList.openInventory.?.setStatStringFormatter(formatter.statStringFormat());
            const s = try open.getDescription(gpa);
            defer gpa.free(s);
            try r.expect([]const u8, 0, s);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}

test "the stat files are looked for in the order of b1.7.3, and a deep one overflows" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var dir_buf: [128]u8 = undefined;
    const dir = try std.fmt.bufPrint(&dir_buf, ".zig-cache/tmp/{s}", .{tmp.sub_path});

    const saved = Block.blocksList;
    defer {
        StatList.reset();
        Block.blocksList = saved;
    }
    Block.blocksList = @splat(null);
    StatList.reset();
    const stat = StatList.func_27361_a(1000).?;

    var session: mc.Session = .{ .username = "Player" };
    const writer = try Writer.init(gpa, io, &session, dir);
    defer writer.deinit();
    const syncher = writer.stats_syncher.?;
    syncher.join();
    var paths: [3][]u8 = undefined;
    for (&paths, [_][]const u8{ "dat", "tmp", "old" }) |*path, name| path.* = try std.fs.path.join(gpa, &.{ dir, name });
    defer for (paths) |path| gpa.free(path);

    var it = fixture.iter(@embedFile("fixtures/StatsSyncher.tsv"));
    while (it.next()) |rec| {
        const r = &rec;
        if (r.is("read")) {
            for (paths, 0..) |path, k| {
                std.Io.Dir.cwd().deleteFile(io, path) catch {};
                if (r.arg(i32, 0) >> @intCast(k) & 1 == 0) continue;
                var map: Writer.Map = .empty;
                defer map.deinit(gpa);
                _ = try map.put(gpa, stat, @intCast(k + 1));
                const text = try Writer.func_27185_a(gpa, "Player", "local", &map);
                defer gpa.free(text);
                try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = path, .data = text });
            }
            var found = try syncher.func_27415_a(paths[0], paths[1], paths[2]);
            defer if (found) |*m| m.deinit(gpa);
            try r.expect(bool, 0, found == null);
            var out: [64]i32 = undefined;
            try expectInts(r, 1, if (found) |*m| try sorted(gpa, m, &out) else &.{});
        } else if (r.is("deep")) {
            const text = try gpa.alloc(u8, @intCast(r.arg(i32, 0)));
            defer gpa.free(text);
            @memset(text, '[');
            var result: []const u8 = "map";
            if (Writer.func_27177_a(gpa, text)) |maybe| {
                if (maybe) |found| {
                    var map = found;
                    map.deinit(gpa);
                } else result = "null";
            } else |e| switch (e) {
                error.BadStats => result = "throws",
                error.StackOverflow => result = "overflow",
                error.OutOfMemory => return e,
            }
            try r.expect([]const u8, 0, result);
        } else try cov.skip(gpa, r);
    }
    try cov.finish();
}

test "the stat files rotate and the relocated ones are read back" {
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var dir_buf: [128]u8 = undefined;
    const dir = try std.fmt.bufPrint(&dir_buf, ".zig-cache/tmp/{s}", .{tmp.sub_path});

    const saved = Block.blocksList;
    defer {
        StatList.reset();
        Block.blocksList = saved;
    }
    Block.blocksList = @splat(null);
    StatList.reset();
    const stat = StatList.func_27361_a(1000).?;

    var session: mc.Session = .{ .username = "Some" };
    const writer = try Writer.init(gpa, io, &session, dir);
    defer writer.deinit();
    writer.stats_syncher.?.join();
    try writer.readStat(stat, 3);
    try writer.syncStats();
    try writer.syncStats();
    try tmp.dir.access(io, "stats/stats_some_unsent.dat", .{});
    try tmp.dir.access(io, "stats/stats_some_unsent.old", .{});

    const again = try Writer.init(gpa, io, &session, dir);
    defer again.deinit();
    try std.testing.expectEqual(@as(i32, 3), again.writeStat(stat));
}
