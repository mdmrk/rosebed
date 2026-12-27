const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const gpa = std.testing.allocator;
const io = std.testing.io;

const ZipEnt = struct { name: []const u8, data: []const u8 };

fn put16(buf: *std.ArrayList(u8), v: u16) !void {
    try buf.append(gpa, @intCast(v));
    try buf.append(gpa, @intCast(v >> 8));
}

fn put32(buf: *std.ArrayList(u8), v: u32) !void {
    try buf.append(gpa, @intCast(v));
    try buf.append(gpa, @intCast(v >> 8));
    try buf.append(gpa, @intCast(v >> 16));
    try buf.append(gpa, @intCast(v >> 24));
}

// A STORED (method 0) zip with one pack.txt entry, mirroring the Java fixture's zips.
fn writeStoredZip(path: []const u8, ents: []const ZipEnt) !void {
    var buf: std.ArrayList(u8) = .empty;
    defer buf.deinit(gpa);
    var offs: [4]u32 = undefined;
    var n: usize = 0;
    for (ents) |e| {
        offs[n] = @intCast(buf.items.len);
        n += 1;
        try buf.appendSlice(gpa, "PK\x03\x04");
        try put16(&buf, 20);
        try put16(&buf, 0);
        try put16(&buf, 0);
        try put16(&buf, 0);
        try put16(&buf, 0);
        try put32(&buf, 0);
        try put32(&buf, @intCast(e.data.len));
        try put32(&buf, @intCast(e.data.len));
        try put16(&buf, @intCast(e.name.len));
        try put16(&buf, 0);
        try buf.appendSlice(gpa, e.name);
        try buf.appendSlice(gpa, e.data);
    }
    const cd = buf.items.len;
    for (ents, offs[0..n]) |e, off| {
        try buf.appendSlice(gpa, "PK\x01\x02");
        try put16(&buf, 20);
        try put16(&buf, 20);
        try put16(&buf, 0);
        try put16(&buf, 0);
        try put16(&buf, 0);
        try put16(&buf, 0);
        try put32(&buf, 0);
        try put32(&buf, @intCast(e.data.len));
        try put32(&buf, @intCast(e.data.len));
        try put16(&buf, @intCast(e.name.len));
        try put16(&buf, 0);
        try put16(&buf, 0);
        try put16(&buf, 0);
        try put16(&buf, 0);
        try put32(&buf, 0);
        try put32(&buf, off);
        try buf.appendSlice(gpa, e.name);
    }
    const cd_size = buf.items.len - cd;
    try buf.appendSlice(gpa, "PK\x05\x06");
    try put16(&buf, 0);
    try put16(&buf, 0);
    try put16(&buf, @intCast(n));
    try put16(&buf, @intCast(n));
    try put32(&buf, @intCast(cd_size));
    try put32(&buf, @intCast(cd));
    try put16(&buf, 0);
    try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = path, .data = buf.items });
}

fn makePackZip(dir: []const u8, name: []const u8, data: []const u8) !void {
    var path_buf: [std.fs.max_path_bytes]u8 = undefined;
    const path = try std.fmt.bufPrint(&path_buf, "{s}/{s}", .{ dir, name });
    var ents: [1]ZipEnt = .{.{ .name = "pack.txt", .data = data }};
    try writeStoredZip(path, ents[0..]);
}

fn collectUnits(s: []const u8, buf: []i32) []i32 {
    var it: java.string.Utf16Iterator = .{ .bytes = s };
    var n: usize = 0;
    while (it.next()) |c| {
        buf[n] = c;
        n += 1;
    }
    return buf[0..n];
}

// Java String.compareTo is UTF-16-unit lexicographic; every fixture name is ASCII,
// so byte-wise comparison gives the same order.
fn strLess(a: []const u8, b: []const u8) bool {
    const n = @min(a.len, b.len);
    var i: usize = 0;
    while (i < n) {
        if (a[i] != b[i]) return a[i] < b[i];
        i += 1;
    }
    return a.len < b.len;
}

fn sortStrings(items: [][]const u8) void {
    var i: usize = 1;
    while (i < items.len) : (i += 1) {
        const v = items[i];
        var j = i;
        while (j > 0 and strLess(v, items[j - 1])) {
            items[j] = items[j - 1];
            j -= 1;
        }
        items[j] = v;
    }
}

fn findPack(packs: []*mc.TexturePackBase, name: []const u8) ?*mc.TexturePackBase {
    for (packs) |p| {
        if (p.texture_pack_file_name) |n| {
            if (std.mem.eql(u8, n, name)) return p;
        }
    }
    return null;
}

fn packName(p: *mc.TexturePackBase) []const u8 {
    return p.texture_pack_file_name.?;
}

test "texture pack list discovers, selects and refreshes packs" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var root_buf: [std.fs.max_path_bytes]u8 = undefined;
    const root = try std.fmt.bufPrint(&root_buf, ".zig-cache/tmp/{s}", .{tmp.sub_path});
    var packs_buf: [std.fs.max_path_bytes]u8 = undefined;
    const packs_dir = try std.fmt.bufPrint(&packs_buf, "{s}/texturepacks", .{root});

    var gs: mc.GameSettings = .{ .skin = "Default" };
    var mcx: mc.Minecraft = .{ .game_settings = &gs };

    var list = try mc.TexturePackList.init(gpa, io, &mcx, root);
    defer list.deinit();

    var await_skin_update: bool = false;

    var it = fixture.iter(@embedFile("fixtures/TexturePackList.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("names")) {
            const packs = try list.availableTexturePacks();
            defer gpa.free(packs);
            var names: std.ArrayList([]const u8) = .empty;
            defer names.deinit(gpa);
            for (packs) |p| {
                try names.append(gpa, packName(p));
            }
            sortStrings(names.items);
            const count = r.arg(i32, 0);
            try std.testing.expectEqual(@as(usize, @intCast(count)), names.items.len);
            for (names.items, 0..) |n, i| {
                try std.testing.expectEqualStrings(n, fixture.parse([]const u8, r.rets[i]));
            }
        } else if (r.is("keys")) {
            var keys: std.ArrayList([]const u8) = .empty;
            defer keys.deinit(gpa);
            var mit = list.field_6538_d.iterator();
            while (mit.next()) |node| {
                const idx = std.mem.indexOfScalar(u8, node.key, ':') orelse node.key.len;
                try keys.append(gpa, node.key[0..idx]);
            }
            sortStrings(keys.items);
            const count = r.arg(i32, 0);
            try std.testing.expectEqual(@as(usize, @intCast(count)), keys.items.len);
            for (keys.items, 0..) |k, i| {
                try std.testing.expectEqualStrings(k, fixture.parse([]const u8, r.rets[i]));
            }
        } else if (r.is("selected")) {
            if (r.arg(bool, 0)) {
                try std.testing.expect(list.selected_texture_pack == null);
            } else {
                try std.testing.expect(list.selected_texture_pack != null);
                try std.testing.expectEqualStrings(packName(list.selected_texture_pack.?), fixture.parse([]const u8, r.rets[0]));
            }
        } else if (r.is("skin")) {
            try std.testing.expectEqualStrings(gs.skin, fixture.parse([]const u8, r.args[0]));
            if (await_skin_update) {
                await_skin_update = false;
                try list.updateAvaliableTexturePacks();
            }
        } else if (r.is("selectedDesc")) {
            if (r.arg(bool, 0)) {
                try std.testing.expect(list.selected_texture_pack == null or list.selected_texture_pack.?.first_description_line == null);
            } else {
                const desc = list.selected_texture_pack.?.first_description_line.?;
                var exp_buf: [64]i32 = undefined;
                var got_buf: [64]i32 = undefined;
                try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &exp_buf), collectUnits(desc, &got_buf));
            }
        } else if (r.is("setTexturePack")) {
            const name = r.arg([]const u8, 0);
            const expected = r.arg(bool, 1);
            const packs = try list.availableTexturePacks();
            defer gpa.free(packs);
            const pack = findPack(packs, name) orelse return error.PackMissing;
            const result = try list.setTexturePack(pack);
            try std.testing.expectEqual(expected, result);
            if (std.mem.eql(u8, name, "Default") and !expected) {
                // Fixture step 2: the real packs appear on disk.
                try makePackZip(packs_dir, "alpha.zip", "A\n");
                try makePackZip(packs_dir, "beta.zip", "B\n");
                try makePackZip(packs_dir, "GAMMA.ZIP", "G\n");
                var notes_buf: [std.fs.max_path_bytes]u8 = undefined;
                const notes = try std.fmt.bufPrint(&notes_buf, "{s}/notes.txt", .{packs_dir});
                try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = notes, .data = "not a pack" });
                try list.updateAvaliableTexturePacks();
            } else if (std.mem.eql(u8, name, "alpha.zip") and !expected) {
                // Fixture step 3: alpha.zip is rewritten with a longer description.
                var a: [31]u8 = undefined;
                @memset(a[0..30], 'A');
                a[30] = '\n';
                try makePackZip(packs_dir, "alpha.zip", a[0..]);
                try list.updateAvaliableTexturePacks();
            } else if (std.mem.eql(u8, name, "Default") and expected) {
                // Fixture step 4: the update that follows the skin record.
                await_skin_update = true;
            }
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
