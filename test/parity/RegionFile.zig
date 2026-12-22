const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const Cache = mc.RegionFileCache;
const Chunk = mc.Chunk;
const Loader = mc.McRegionChunkLoader;
const NBTTagCompound = mc.NBTTagCompound;
const RegionFile = mc.RegionFile;
const World = mc.World;

const gpa = std.testing.allocator;
const io = std.testing.io;

const Harness = struct {
    world: World = .{ .rand = .init(0) },
    vtable: World.Hooks.VTable = undefined,
    info: mc.WorldInfo = undefined,

    fn attach(h: *Harness) void {
        h.vtable.getWorldTime = getWorldTime;
        h.world.hooks = .{ .ptr = h, .vtable = &h.vtable };
        h.world.world_info = &h.info;
        h.world.session_lock = lock;
    }

    fn getWorldTime(_: *anyopaque) i64 {
        return 4242;
    }

    fn lock(_: *World) anyerror!void {}
};

// java.util.Arrays.hashCode(byte[]) after the length, as the generator prints a stream.
fn summary(buf: []u8, data: []const u8) []const u8 {
    var hash: i32 = 1;
    for (data) |b| hash = hash *% 31 +% @as(i8, @bitCast(b));
    return std.fmt.bufPrint(buf, "{d}:{d}", .{ data.len, hash }) catch unreachable;
}

fn drain(buf: []u8, stream: ?*RegionFile.DataInput) ![]const u8 {
    const in = stream orelse return "null";
    defer in.destroy();
    const data = in.reader().allocRemaining(gpa, .unlimited) catch |e| switch (e) {
        error.ReadFailed => return "broken",
        else => return e,
    };
    defer gpa.free(data);
    return summary(buf, data);
}

fn expectFile(r: *const fixture.Record, i: usize, path: []const u8) !void {
    const data = try std.Io.Dir.cwd().readFileAlloc(io, path, gpa, .unlimited);
    defer gpa.free(data);
    if (data.len > 4096) @memset(data[4096..@min(8192, data.len)], 0);
    try r.expectHashBytes(i, data);
}

fn stored(chunk: *Chunk, world: *World) ![]u8 {
    const tag = try NBTTagCompound.init(gpa);
    defer tag.destroy();
    try mc.ChunkLoader.storeChunkInCompound(chunk, world, tag);
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try mc.CompressedStreamTools.func_1139_a(tag, &out.writer);
    return out.toOwnedSlice();
}

fn expectChunk(r: *const fixture.Record, i: usize, chunk: *Chunk, world: *World) !void {
    const bytes = try stored(chunk, world);
    defer gpa.free(bytes);
    try r.expectHashBytes(i, bytes);
}

test "region files are laid out, cached and read as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    const Block = mc.Block;
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.opaqueCubeLookup = @splat(false);
    Block.lightOpacity = @splat(0);
    Block.canBlockGrass = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Blocks.clinit();

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var root_buf: [128]u8 = undefined;
    const root = try std.fmt.bufPrint(&root_buf, ".zig-cache/tmp/{s}", .{tmp.sub_path});
    var cache_buf: [160]u8 = undefined;
    const cache_dir = try std.fmt.bufPrint(&cache_buf, "{s}/cache", .{root});
    var loader_buf: [160]u8 = undefined;
    const loader_dir = try std.fmt.bufPrint(&loader_buf, "{s}/loader", .{root});
    var path_buf: [160]u8 = undefined;
    var file_count: usize = 0;
    var path: []const u8 = "";

    var region: ?*RegionFile = null;
    defer if (region) |f| f.release();
    defer Cache.func_22192_a(io);

    var h: Harness = .{};
    const empty = try NBTTagCompound.init(gpa);
    defer empty.destroy();
    h.info = try .init(gpa, empty);
    defer h.info.deinit();
    h.attach();
    var loader: Loader = .init(gpa, io, loader_dir);
    // Loaded chunks are left to the garbage collector: a mob spawner never frees its id.
    var world_heap: std.heap.ArenaAllocator = .init(gpa);
    defer world_heap.deinit();
    const heap = world_heap.allocator();

    var text: [64]u8 = undefined;
    var it = fixture.iter(@embedFile("fixtures/RegionFile.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            if (region) |f| f.release();
            path = try std.fmt.bufPrint(&path_buf, "{s}/w{d}.mcr", .{ root, r.arg(i32, 0) });
            region = try RegionFile.init(gpa, io, path);
            try r.expect(i32, 0, region.?.func_22209_a());
            try expectFile(r, 1, path);
        } else if (r.is("write")) {
            const n = r.arg(i32, 2);
            const data = try gpa.alloc(i8, @intCast(n));
            defer gpa.free(data);
            var random: java.Random = .init(r.arg(i64, 3));
            random.nextBytes(data);
            try region.?.write(r.arg(i32, 0), r.arg(i32, 1), @ptrCast(data), n);
            try r.expect(i32, 0, region.?.func_22209_a());
            try r.expect(bool, 1, region.?.func_22202_c(r.arg(i32, 0), r.arg(i32, 1)));
            const stat = try std.Io.Dir.cwd().statFile(io, path, .{});
            try r.expect(i32, 2, @intCast(stat.size));
            try expectFile(r, 3, path);
        } else if (r.is("reopen")) {
            region.?.func_22196_b();
            region.?.release();
            region = null;
            region = try RegionFile.init(gpa, io, path);
            try r.expect(i32, 0, region.?.func_22209_a());
            try expectFile(r, 1, path);
        } else if (r.is("file")) {
            if (region) |f| f.release();
            region = null;
            file_count += 1;
            path = try std.fmt.bufPrint(&path_buf, "{s}/f{d}.mcr", .{ root, file_count });
            const data = try gpa.alloc(u8, @intCast(r.arg(i32, 0)));
            defer gpa.free(data);
            @memset(data, 0);
            var ints: [8]i32 = undefined;
            const pairs = fixture.parseArray(i32, r.args[1], &ints);
            var patch_buf: [256]i8 = undefined;
            const patch = fixture.parseArray(i8, r.args[3], &patch_buf);
            var file: std.ArrayList(u8) = .empty;
            defer file.deinit(gpa);
            try file.appendSlice(gpa, data);
            var i: usize = 0;
            while (i < pairs.len) : (i += 2) {
                var bytes: [4]u8 = undefined;
                std.mem.writeInt(i32, &bytes, pairs[i + 1], .big);
                try put(&file, @intCast(pairs[i]), &bytes);
            }
            if (patch.len > 0) try put(&file, @intCast(r.arg(i32, 2)), std.mem.sliceAsBytes(patch));
            try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = path, .data = file.items });
        } else if (r.is("open")) {
            if (RegionFile.init(gpa, io, path)) |f| {
                region = f;
                try r.expect(bool, 0, true);
                try r.expect(i32, 1, f.func_22209_a());
            } else |e| {
                try std.testing.expectEqual(error.IndexOutOfBounds, e);
                try r.expect(bool, 0, false);
            }
            try expectFile(r, 2, path);
        } else if (r.is("read")) {
            const got = if (region.?.getChunkDataInputStream(r.arg(i32, 0), r.arg(i32, 1))) |stream|
                try drain(&text, stream)
            else |e| switch (e) {
                error.NegativeArraySize, error.OutOfMemory => "throws",
                else => return e,
            };
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), got);
        } else if (r.is("outOfBounds")) {
            try r.expect(bool, 0, try region.?.getChunkDataOutputStream(32, 0) == null);
            try r.expect(bool, 1, try region.?.getChunkDataOutputStream(0, -1) == null);
        } else if (r.is("put")) {
            const data = try gpa.alloc(i8, 1 << 14);
            defer gpa.free(data);
            const out = (try Cache.getChunkOutputStream(gpa, io, cache_dir, r.arg(i32, 0), r.arg(i32, 1))).?;
            defer out.destroy();
            try out.writer().writeAll(std.mem.sliceAsBytes(fixture.parseArray(i8, r.args[2], data)));
            try out.close();
        } else if (r.is("get")) {
            const stream = try Cache.getChunkInputStream(gpa, io, cache_dir, r.arg(i32, 0), r.arg(i32, 1));
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), try drain(&text, stream));
        } else if (r.is("sizeDelta")) {
            try r.expect(i32, 0, try Cache.getSizeDelta(gpa, io, cache_dir, r.arg(i32, 0), r.arg(i32, 1)));
        } else if (r.is("names")) {
            var names = std.mem.splitScalar(u8, r.ret([]const u8, 0), ',');
            var expected: usize = 0;
            while (names.next()) |name| : (expected += 1) {
                var buf: [200]u8 = undefined;
                try std.Io.Dir.cwd().access(io, try std.fmt.bufPrint(&buf, "{s}/region/{s}", .{ cache_dir, name }), .{});
            }
            var buf: [200]u8 = undefined;
            var dir = try std.Io.Dir.cwd().openDir(io, try std.fmt.bufPrint(&buf, "{s}/region", .{cache_dir}), .{ .iterate = true });
            defer dir.close(io);
            var entries = dir.iterate();
            var actual: usize = 0;
            while (try entries.next(io)) |_| actual += 1;
            try std.testing.expectEqual(expected, actual);
            Cache.func_22192_a(io);
        } else if (r.is("chunk")) {
            const data = try gpa.alloc(i8, 1 << 16);
            defer gpa.free(data);
            const zlib = fixture.parseArray(i8, r.args[2], data);
            if (zlib.len > 0) {
                const x = r.arg(i32, 0);
                const z = r.arg(i32, 1);
                const f = try Cache.func_22193_a(gpa, io, loader_dir, x, z);
                try f.write(x & 31, z & 31, std.mem.sliceAsBytes(zlib), @intCast(zlib.len));
            }
        } else if (r.is("load")) {
            const what = r.ret([]const u8, 0);
            if (loader.loadChunk(heap, &h.world, r.arg(i32, 0), r.arg(i32, 1))) |loaded| {
                if (loaded) |c| {
                    try std.testing.expectEqualStrings("chunk", what);
                    try r.expect(i32, 1, c.x_position);
                    try r.expect(i32, 2, c.z_position);
                    try expectChunk(r, 3, c, &h.world);
                } else try std.testing.expectEqualStrings("null", what);
            } else |_| try std.testing.expectEqualStrings("throws", what);
        } else if (r.is("save")) {
            const x = r.arg(i32, 0);
            const z = r.arg(i32, 1);
            const c = (try loader.loadChunk(heap, &h.world, x, z)).?;
            h.info.setSizeOnDisk(1000);
            try loader.saveChunk(&h.world, c);
            try r.expect(i64, 0, h.info.getSizeOnDisk());
            try expectChunk(r, 1, (try loader.loadChunk(heap, &h.world, x, z)).?, &h.world);
        } else if (r.is("saveNew")) {
            const data = try gpa.alloc(i8, 1 << 16);
            defer gpa.free(data);
            var in: std.Io.Reader = .fixed(std.mem.sliceAsBytes(fixture.parseArray(i8, r.args[2], data)));
            var window: [std.compress.flate.max_window_len]u8 = undefined;
            var inflate: std.compress.flate.Decompress = .init(&in, .zlib, &window);
            const tag = try mc.CompressedStreamTools.func_1141_a(gpa, &inflate.reader);
            defer tag.destroy();
            const c = try mc.ChunkLoader.loadChunkIntoWorldFromCompound(heap, &h.world, try tag.getCompoundTag("Level"));
            h.info.setSizeOnDisk(1000);
            try loader.saveChunk(&h.world, c);
            try r.expect(i64, 0, h.info.getSizeOnDisk());
            try expectChunk(r, 1, (try loader.loadChunk(heap, &h.world, c.x_position, c.z_position)).?, &h.world);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();

    try loader.saveExtraChunkData(&h.world, undefined);
    loader.func_814_a();
    loader.saveExtraData();
}

fn put(file: *std.ArrayList(u8), at: usize, bytes: []const u8) !void {
    if (at + bytes.len > file.items.len) try file.appendNTimes(gpa, 0, at + bytes.len - file.items.len);
    @memcpy(file.items[at..][0..bytes.len], bytes);
}
