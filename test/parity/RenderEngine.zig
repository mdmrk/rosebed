const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const gpa = std.testing.allocator;
const Engine = mc.RenderEngine;

var log: std.ArrayList(u8) = .empty;
var names: i32 = 0;
var pack: std.StringHashMapUnmanaged([]u8) = .empty;

fn print(comptime fmt: []const u8, args: anytype) void {
    log.print(gpa, fmt, args) catch @panic("out of memory");
}

fn sha(data: []const u8) [40]u8 {
    var digest: [20]u8 = undefined;
    std.crypto.hash.Sha1.hash(data, &digest, .{});
    return std.fmt.bytesToHex(digest, .lower);
}

fn sink(call: Engine.GL11.Call) void {
    switch (call) {
        .bind_texture => |c| print("bind {d} {d}\n", .{ c.target, c.texture }),
        .tex_parameteri => |c| print("param {d} {d} {d}\n", .{ c.target, c.pname, c.param }),
        .tex_image_2d => |c| print("image {d} {d} {d} {d} {d} {d} {d} {d} {s}\n", .{ c.target, c.level, c.internal_format, c.width, c.height, c.border, c.format, c.type, sha(c.data) }),
        .tex_sub_image_2d => |c| print("sub {d} {d} {d} {d} {d} {d} {d} {d} {s}\n", .{ c.target, c.level, c.x, c.y, c.width, c.height, c.format, c.type, sha(c.data) }),
        .delete_textures => |list| {
            print("delete", .{});
            for (list) |v| print(" {d}", .{v});
            print("\n", .{});
        },
    }
}

fn genTextures(buffer: *java.nio.IntBuffer) void {
    var i = buffer.position;
    while (i < buffer.limit) : (i += 1) {
        names += 1;
        buffer.data[@intCast(i)] = names;
    }
}

fn resource(path: []const u8) ?mc.TexturePackBase.InputStream {
    const bytes = pack.get(path) orelse return null;
    return .{ .bytes = bytes };
}

const hooks: Engine.Hooks = .{ .getResourceAsStream = resource };

fn setResource(path: []const u8, bytes: []const u8) !void {
    if (pack.fetchRemove(path)) |old| {
        gpa.free(old.key);
        gpa.free(old.value);
    }
    if (bytes.len == 0) return;
    try pack.put(gpa, try gpa.dupe(u8, path), try gpa.dupe(u8, bytes));
}

fn hashInts(r: *const fixture.Record, i: usize, values: []const i32) !void {
    try r.expectHashBytes(i, std.mem.sliceAsBytes(values));
}

fn expectLog(r: *const fixture.Record, i: usize) !void {
    try r.expectHashBytes(i, log.items);
    log.clearRetainingCapacity();
}

fn decode(path: []const u8) !java.ImageIO.Image {
    return java.ImageIO.read(gpa, pack.get(path).?);
}

test "textures are loaded, uploaded and refreshed as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    const kept = mc.GLAllocation.texture_names.items.len;
    Engine.GL11.sink = sink;
    mc.GLAllocation.GL11.gen_textures = genTextures;
    defer {
        Engine.GL11.sink = null;
        mc.GLAllocation.GL11.gen_textures = null;
        Engine.use_mipmaps = false;
        mc.GLAllocation.texture_names.shrinkRetainingCapacity(kept);
        if (kept == 0) mc.GLAllocation.texture_names.clearAndFree(gpa);
        log.clearAndFree(gpa);
        var it = pack.iterator();
        while (it.next()) |e| {
            gpa.free(e.key_ptr.*);
            gpa.free(e.value_ptr.*);
        }
        pack.clearAndFree(gpa);
    }

    var settings: mc.GameSettings = .initEmpty();
    var engine: Engine = try .init(gpa, null, &settings);
    defer engine.deinit();
    engine.hooks = &hooks;

    var effects: std.ArrayList(*Engine.TextureFX) = .empty;
    defer {
        for (effects.items) |f| gpa.destroy(f);
        effects.deinit(gpa);
    }
    var downloaded: ?java.ImageIO.Image = null;
    defer if (downloaded) |d| d.deinit(gpa);

    const bytes_buf = try gpa.alloc(i8, 1 << 19);
    defer gpa.free(bytes_buf);
    const ints_buf = try gpa.alloc(i32, 1 << 15);
    defer gpa.free(ints_buf);

    var it = fixture.iter(@embedFile("fixtures/RenderEngine.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("clinit")) {
            Engine.clinit();
            try r.expect(bool, 0, Engine.use_mipmaps);
        } else if (r.is("init")) {
            try hashInts(r, 0, engine.missing_texture_image.rgb);
        } else if (r.is("jar")) {
            const path = r.arg([]const u8, 0);
            try setResource(path, mc.TexturePackBase.resource(path).?);
        } else if (r.is("resource")) {
            const bytes = fixture.parseArray(i8, r.args[1], bytes_buf);
            try setResource(r.arg([]const u8, 0), @ptrCast(bytes));
        } else if (r.is("create")) {
            engine.deinit();
            engine = try .init(gpa, null, &settings);
            engine.hooks = &hooks;
            names = 0;
            log.clearRetainingCapacity();
        } else if (r.is("mode")) {
            Engine.use_mipmaps = r.arg(bool, 0);
            settings.anaglyph = r.arg(bool, 1);
        } else if (r.is("getTexture")) {
            try r.expect(i32, 0, engine.getTexture(r.arg([]const u8, 0)));
            try expectLog(r, 1);
        } else if (r.is("func_28149_a")) {
            const p = engine.func_28149_a(r.arg([]const u8, 0));
            try r.expect(i32, 0, @intCast(p.len));
            try hashInts(r, 1, p);
            log.clearRetainingCapacity();
        } else if (r.is("averageColor")) {
            try r.expect(i32, 0, engine.averageColor(r.arg(i32, 0), r.arg(i32, 1)));
        } else if (r.is("weightedAverageColor")) {
            try r.expect(i32, 0, engine.weightedAverageColor(r.arg(i32, 0), r.arg(i32, 1)));
        } else if (r.is("allocateAndSetupTexture")) {
            const image = try decode(r.arg([]const u8, 0));
            defer image.deinit(gpa);
            try r.expect(i32, 0, try engine.allocateAndSetupTexture(image));
            try expectLog(r, 1);
        } else if (r.is("deleteTexture")) {
            engine.deleteTexture(r.arg(i32, 0));
            try expectLog(r, 0);
        } else if (r.is("func_28150_a")) {
            const p = fixture.parseArray(i32, r.args[0], ints_buf);
            engine.func_28150_a(p, r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3));
            try expectLog(r, 0);
        } else if (r.is("bindTexture")) {
            engine.bindTexture(r.arg(i32, 0));
            try expectLog(r, 0);
        } else if (r.is("download")) {
            const fallback = r.arg([]const u8, 1);
            const id = engine.getTextureForDownloadableImage(r.arg([]const u8, 0), if (std.mem.eql(u8, fallback, "<null>")) null else fallback);
            try r.expect(i32, 0, id);
            try expectLog(r, 1);
        } else if (r.is("release")) {
            engine.releaseImageData(r.arg([]const u8, 0));
            try r.expect(i32, 0, @intCast(engine.url_to_image_data_map.count()));
            try expectLog(r, 1);
        } else if (r.is("put")) {
            try std.testing.expect(engine.obtainImageData(r.arg([]const u8, 0), null) == null);
        } else if (r.is("obtain")) {
            const data = engine.obtainImageData(r.arg([]const u8, 0), null);
            try r.expect(i32, 0, data.?.reference_count);
        } else if (r.is("image")) {
            if (downloaded) |d| d.deinit(gpa);
            downloaded = try decode(r.arg([]const u8, 1));
            const data = engine.url_to_image_data_map.get(r.arg([]const u8, 0)).?;
            data.image = downloaded;
            data.texture_setup_complete = false;
        } else if (r.is("registerTextureFX")) {
            const f = try gpa.create(Engine.TextureFX);
            try effects.append(gpa, f);
            f.* = .{ .icon_index = r.arg(i32, 0), .tile_size = r.arg(i32, 1), .tile_image = r.arg(i32, 2), .texture_id = r.arg(i32, 3) };
            var data: [1024]i8 = undefined;
            f.image_data = @bitCast(fixture.parseArray(i8, r.args[4], &data)[0..1024].*);
            engine.registerTextureFX(f);
        } else if (r.is("updateDynamicTextures")) {
            engine.updateDynamicTextures();
            try r.expect(bool, 0, engine.texture_list.items[0].anaglyph_enabled);
            try expectLog(r, 1);
        } else if (r.is("refreshTextures")) {
            try engine.refreshTextures();
            try expectLog(r, 0);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
