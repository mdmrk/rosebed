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

// A stored (method 0) zip; the port's reader takes sizes from the central directory and
// never checks the CRC, so zeroed headers are enough.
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

fn blackPng(dir: []const u8, w: i32, h: i32) ![]u8 {
    const path = try std.fs.path.join(gpa, &.{ dir, "pack.png" });
    defer gpa.free(path);
    const rgb = try gpa.alloc(i32, @intCast(w * h));
    defer gpa.free(rgb);
    @memset(rgb, 0);
    try java.ImageIO.writePng(gpa, io, path, w, h, rgb);
    return std.Io.Dir.cwd().readFileAlloc(io, path, gpa, .unlimited);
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

// WTF-8, the inverse of the iterator: a lone surrogate round-trips as its 3-byte form.
fn bytesFromUnits(units: []const i32) ![]u8 {
    var buf: std.ArrayList(u8) = .empty;
    errdefer buf.deinit(gpa);
    for (units) |c| {
        const u: u16 = @truncate(@as(u32, @bitCast(c)));
        if (u < 0x80) {
            try buf.append(gpa, @intCast(u));
        } else if (u < 0x800) {
            try buf.append(gpa, @intCast(0xC0 | (u >> 6)));
            try buf.append(gpa, @intCast(0x80 | (u & 0x3F)));
        } else {
            try buf.append(gpa, @intCast(0xE0 | (u >> 12)));
            try buf.append(gpa, @intCast(0x80 | ((u >> 6) & 0x3F)));
            try buf.append(gpa, @intCast(0x80 | (u & 0x3F)));
        }
    }
    return buf.toOwnedSlice(gpa);
}

test "texture pack custom: zip reading, truncation and fallback resources" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var root_buf: [std.fs.max_path_bytes]u8 = undefined;
    const root = try std.fmt.bufPrint(&root_buf, ".zig-cache/tmp/{s}", .{tmp.sub_path});

    const png = try blackPng(root, 4, 3);
    defer gpa.free(png);

    var mcs: mc.Minecraft = .{};
    var current: *mc.TexturePackCustom = undefined;
    var customs: std.ArrayList(*mc.TexturePackCustom) = .empty;
    defer customs.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/TexturePackCustom.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("customInit")) {
            const name = r.arg([]const u8, 0);
            const path = try std.fs.path.join(gpa, &.{ root, name });
            defer gpa.free(path);
            if (std.mem.eql(u8, name, "garbage.zip")) {
                try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = path, .data = "definitely not a zip" });
            } else {
                var ents: [3]ZipEnt = undefined;
                var n: usize = 0;
                if (std.mem.eql(u8, name, "alpha.zip")) {
                    ents[n] = .{ .name = "pack.txt", .data = "Alpha pack\nSecond line\n" };
                    n += 1;
                    ents[n] = .{ .name = "mod.txt", .data = "mod content\n" };
                    n += 1;
                    ents[n] = .{ .name = "pack.png", .data = png };
                    n += 1;
                } else if (std.mem.eql(u8, name, "beta.zip")) {
                    ents[n] = .{ .name = "pack.txt", .data = "Only one line" };
                    n += 1;
                } else if (std.mem.eql(u8, name, "emptylines.zip")) {
                    ents[n] = .{ .name = "pack.txt", .data = "" };
                    n += 1;
                } else if (std.mem.eql(u8, name, "long.zip")) {
                    // 40 a's, \n, 33 b's, U+1F400 (\uD83D\uDC00), "tail", \n — a stack array
                    // so the bytes outlive the branch that fills them.
                    var txt: [83]u8 = undefined;
                    @memset(txt[0..40], 'a');
                    txt[40] = '\n';
                    @memset(txt[41..74], 'b');
                    txt[74] = 0xF0;
                    txt[75] = 0x9F;
                    txt[76] = 0x90;
                    txt[77] = 0x80;
                    txt[78] = 't';
                    txt[79] = 'a';
                    txt[80] = 'i';
                    txt[81] = 'l';
                    txt[82] = '\n';
                    ents[n] = .{ .name = "pack.txt", .data = &txt };
                    n += 1;
                } else if (std.mem.eql(u8, name, "bare.zip")) {
                    // no entries at all
                } else if (std.mem.eql(u8, name, "crlf.zip")) {
                    ents[n] = .{ .name = "pack.txt", .data = "x\r\ny\r" };
                    n += 1;
                } else if (std.mem.eql(u8, name, "garbagepng.zip")) {
                    ents[n] = .{ .name = "pack.txt", .data = "hi\n" };
                    n += 1;
                    ents[n] = .{ .name = "pack.png", .data = "not an image" };
                    n += 1;
                } else {
                    return error.UnknownScenario;
                }
                try writeStoredZip(path, ents[0..n]);
            }
            current = try mc.TexturePackCustom.init(gpa, io, path);
            try customs.append(gpa, current);
            try std.testing.expectEqualStrings(name, current.base.texture_pack_file_name orelse "<null>");
        } else if (r.is("func_6485_a")) {
            try current.func_6485_a(&mcs);
            try std.testing.expectEqualStrings(r.arg([]const u8, 0), current.base.texture_pack_file_name orelse "<null>");
        } else if (r.is("outOfMemory")) {
            var failing: std.testing.FailingAllocator = .init(gpa, .{ .fail_index = 0 });
            current.gpa = failing.allocator();
            defer current.gpa = gpa;
            const thrown = if (current.func_6485_a(&mcs)) |_| false else |e| e == error.OutOfMemory;
            try r.expect(bool, 0, thrown);
        } else if (r.is("first") or r.is("second")) {
            const line = if (r.is("first")) current.base.first_description_line else current.base.second_description_line;
            const is_null = r.arg(bool, 0);
            if (is_null) {
                try std.testing.expect(line == null);
            } else {
                try std.testing.expect(line != null);
                try std.testing.expect(r.n_rets == 1);
                var exp_buf: [64]i32 = undefined;
                var got_buf: [64]i32 = undefined;
                const exp = fixture.parseArray(i32, r.rets[0], &exp_buf);
                try std.testing.expectEqualSlices(i32, exp, collectUnits(line.?, &got_buf));
            }
        } else if (r.is("thumb")) {
            const is_null = r.arg(bool, 0);
            if (is_null) {
                try std.testing.expect(current.texture_pack_thumbnail == null);
            } else {
                const t = current.texture_pack_thumbnail.?;
                try r.expect(i32, 0, t.width);
                try r.expect(i32, 1, t.height);
            }
        } else if (r.is("func_6482_a")) {
            current.func_6482_a();
            try std.testing.expectEqualStrings(r.arg([]const u8, 0), current.base.texture_pack_file_name orelse "<null>");
        } else if (r.is("zipResource")) {
            const expected_null = r.arg(bool, 1);
            var stream = current.getResourceAsStream(r.arg([]const u8, 0));
            if (stream == null) {
                try std.testing.expect(expected_null);
            } else {
                try std.testing.expect(!expected_null);
                if (stream) |*s| {
                    try r.expectHashBytes(0, s.bytes);
                    s.close();
                }
            }
        } else if (r.is("closeTexturePackFile")) {
            current.closeTexturePackFile();
            try std.testing.expectEqualStrings(r.arg([]const u8, 0), current.base.texture_pack_file_name orelse "<null>");
        } else if (r.is("truncate")) {
            if (r.arg(bool, 0)) {
                const result = try current.truncateString(null);
                try std.testing.expect(result == null);
                try std.testing.expectEqual(@as(usize, 0), r.n_rets);
            } else {
                var in_buf: [64]i32 = undefined;
                const in_units = fixture.parseArray(i32, r.args[1], &in_buf);
                const input_bytes = try bytesFromUnits(in_units);
                const result = try current.truncateString(input_bytes);
                if (result) |res| {
                    var exp_buf: [64]i32 = undefined;
                    var got_buf: [64]i32 = undefined;
                    const exp = fixture.parseArray(i32, r.rets[0], &exp_buf);
                    try std.testing.expectEqualSlices(i32, exp, collectUnits(res, &got_buf));
                    if (in_units.len > 34) {
                        gpa.free(res);
                    } else {
                        gpa.free(input_bytes);
                    }
                } else {
                    try std.testing.expectEqual(@as(usize, 0), r.n_rets);
                    gpa.free(input_bytes);
                }
            }
        } else if (r.is("func_6484_b")) {
            current.func_6484_b(&mcs);
            try std.testing.expectEqualStrings(r.arg([]const u8, 0), current.base.texture_pack_file_name orelse "<null>");
        } else try cov.skip(gpa, &rec);
    }

    for (customs.items) |c| {
        c.deinit();
        gpa.destroy(c);
    }
    try cov.finish();
}
