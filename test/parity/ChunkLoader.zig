const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const Chunk = mc.Chunk;
const ChunkFile = mc.ChunkFile;
const Loader = mc.ChunkLoader;
const NBTTagCompound = mc.NBTTagCompound;
const World = mc.World;

const gpa = std.testing.allocator;
const io = std.testing.io;

const Harness = struct {
    world: World = .{ .rand = .init(0) },
    vtable: World.Hooks.VTable = undefined,
    info: mc.WorldInfo = undefined,
    time: i64 = 0,

    fn attach(h: *Harness) void {
        h.vtable.getWorldTime = getWorldTime;
        h.world.hooks = .{ .ptr = h, .vtable = &h.vtable };
        h.world.world_info = &h.info;
        h.world.session_lock = lock;
    }

    fn getWorldTime(p: *anyopaque) i64 {
        const h: *Harness = @ptrCast(@alignCast(p));
        return h.time;
    }

    fn lock(_: *World) anyerror!void {}
};

fn drop(chunk: *Chunk) void {
    var it = chunk.chunk_tile_entity_map.iterator();
    while (it.next()) |node| node.value.destroy(chunk.gpa);
    chunk.deinit();
}

const ids = [_]i32{ 1, 2, 3, 12, 50, 54, 97, 110, 200, 255 };

fn build(world: *World, seed: i64, cx: i32, cz: i32) !*Chunk {
    var r: java.Random = .init(seed);
    const c = try Chunk.init(gpa, world, cx, cz);
    errdefer drop(c);
    c.blocks = try gpa.alloc(i8, 32768);
    @memset(c.blocks, 0);
    c.data = try .init(gpa, 32768);
    c.skylight_map = try .init(gpa, 32768);
    c.blocklight_map = try .init(gpa, 32768);
    for (0..300) |_| {
        const at: usize = @intCast(r.nextIntBound(32768));
        c.blocks[at] = @truncate(ids[@intCast(r.nextIntBound(ids.len))]);
    }
    for ([_][]i8{ c.data.data, c.skylight_map.data, c.blocklight_map.data }) |a| {
        for (0..100) |_| {
            const at: usize = @intCast(r.nextIntBound(16384));
            a[at] = @truncate(r.nextIntBound(256));
        }
    }
    for (0..100) |_| {
        const at: usize = @intCast(r.nextIntBound(256));
        c.height_map[at] = @truncate(r.nextIntBound(128));
    }
    c.is_terrain_populated = r.nextBoolean();
    const tiles = r.nextIntBound(30);
    var k: i32 = 0;
    while (k < tiles) : (k += 1) {
        const x = r.nextIntBound(16);
        const y = r.nextIntBound(128);
        const z = r.nextIntBound(16);
        const at: usize = @intCast((x << 11) | (z << 7) | y);
        // A position drawn twice leaves the first tile entity to the garbage collector.
        const position: mc.ChunkPosition = .init(x, y, z);
        if (c.chunk_tile_entity_map.get(position)) |old| old.destroy(gpa);
        if (r.nextBoolean()) {
            c.blocks[at] = 25;
            const note = try mc.TileEntityNote.init(gpa);
            note.note = @truncate(r.nextIntBound(25));
            try c.setChunkBlockTileEntity(x, y, z, &note.base);
        } else {
            c.blocks[at] = 52;
            const spawner = try mc.TileEntityMobSpawner.init(gpa);
            try c.setChunkBlockTileEntity(x, y, z, &spawner.base);
        }
    }
    c.has_entities = true;
    return c;
}

fn serialize(tag: *NBTTagCompound) ![]u8 {
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try mc.CompressedStreamTools.func_1139_a(tag, &out.writer);
    return out.toOwnedSlice();
}

fn stored(chunk: *Chunk, world: *World) ![]u8 {
    const tag = try NBTTagCompound.init(gpa);
    defer tag.destroy();
    try Loader.storeChunkInCompound(chunk, world, tag);
    return serialize(tag);
}

test "chunk files are named, written and read as in b1.7.3" {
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
    const cwd = std.Io.Dir.cwd();
    try tmp.dir.createDir(io, "folders", .default_dir);
    try tmp.dir.createDir(io, "paths", .default_dir);
    try tmp.dir.createDir(io, "chunks", .default_dir);
    var paths_buf: [160]u8 = undefined;
    const paths_dir = try std.fmt.bufPrint(&paths_buf, "{s}/paths", .{root});
    var chunks_buf: [160]u8 = undefined;
    const chunks_dir = try std.fmt.bufPrint(&chunks_buf, "{s}/chunks", .{root});
    try tmp.dir.createDir(io, "edges", .default_dir);
    var edges_buf: [160]u8 = undefined;
    const edges_dir = try std.fmt.bufPrint(&edges_buf, "{s}/edges", .{root});

    var h: Harness = .{};
    const empty = try NBTTagCompound.init(gpa);
    defer empty.destroy();
    h.info = try .init(gpa, empty);
    defer h.info.deinit();
    h.attach();
    var loader: Loader = .init(gpa, io, chunks_dir, true);

    // Loaded chunks are left to the garbage collector: a mob spawner never frees its id.
    var world_heap: std.heap.ArenaAllocator = .init(gpa);
    defer world_heap.deinit();

    var buf: [512]u8 = undefined;
    var it = fixture.iter(@embedFile("fixtures/ChunkLoader.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("acceptFile")) {
            try r.expect(bool, 0, mc.ChunkFilePattern.accept(root, r.arg([]const u8, 0)));
        } else if (r.is("chunkFile")) {
            const path = try std.fmt.bufPrint(&buf, "dir/{s}", .{r.arg([]const u8, 0)});
            if (ChunkFile.init(path)) |file| {
                try r.expect(bool, 0, true);
                try r.expect(i32, 1, file.func_22323_b());
                try r.expect(i32, 2, file.func_22321_c());
                try std.testing.expectEqualStrings(path, file.func_22324_a());
            } else |_| try r.expect(bool, 0, false);
        } else if (r.is("compareTo")) {
            const a: ChunkFile = try .init(r.arg([]const u8, 0));
            const b: ChunkFile = try .init(r.arg([]const u8, 1));
            try r.expect(i32, 0, a.compareTo(&b));
        } else if (r.is("acceptFolder")) {
            const path = try std.fmt.bufPrint(&buf, "{s}/folders/{s}", .{ root, r.arg([]const u8, 0) });
            const is_dir = r.arg(bool, 1);
            if (is_dir) {
                try cwd.createDir(io, path, .default_dir);
            } else {
                try cwd.writeFile(io, .{ .sub_path = path, .data = "" });
            }
            try r.expect(bool, 0, mc.ChunkFolderPattern.accept(io, path));
            if (is_dir) try cwd.deleteDir(io, path) else try cwd.deleteFile(io, path);
        } else if (r.is("acceptMissing")) {
            const path = try std.fmt.bufPrint(&buf, "{s}/folders/{s}", .{ root, r.arg([]const u8, 0) });
            try r.expect(bool, 0, mc.ChunkFolderPattern.accept(io, path));
        } else if (r.is("chunkFileForXZ")) {
            var paths: Loader = .init(gpa, io, paths_dir, r.arg(bool, 2));
            const x = r.arg(i32, 0);
            const z = r.arg(i32, 1);
            const path = try paths.chunkFileForXZ(x, z);
            defer if (path) |p| gpa.free(p);
            const relative = if (path) |p| p[paths_dir.len + 1 ..] else "null";
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), relative);
            var x_buf: [8]u8 = undefined;
            var z_buf: [8]u8 = undefined;
            const x_name = base36(&x_buf, x & 63);
            const x_dir = try std.fmt.bufPrint(&buf, "{s}/{s}", .{ paths_dir, x_name });
            try r.expect(bool, 1, exists(x_dir));
            const z_dir = try std.fmt.bufPrint(&buf, "{s}/{s}/{s}", .{ paths_dir, x_name, base36(&z_buf, z & 63) });
            try r.expect(bool, 2, exists(z_dir));
        } else if (r.is("touch")) {
            const path = try std.fmt.bufPrint(&buf, "{s}/{s}", .{ paths_dir, r.arg([]const u8, 0) });
            try cwd.writeFile(io, .{ .sub_path = path, .data = "" });
        } else if (r.is("store")) {
            h.time = r.arg(i64, 3);
            const chunk = try build(&h.world, r.arg(i64, 0), r.arg(i32, 1), r.arg(i32, 2));
            defer drop(chunk);
            const bytes = try stored(chunk, &h.world);
            defer gpa.free(bytes);
            try r.expectHashBytes(0, bytes);
            try r.expect(bool, 1, chunk.has_entities);
        } else if (r.is("load")) {
            h.time = 987654321;
            const x = r.arg(i32, 0);
            const z = r.arg(i32, 1);
            const data = try gpa.alloc(i8, 1 << 16);
            defer gpa.free(data);
            const file = fixture.parseArray(i8, r.args[2], data);
            const path = (try loader.chunkFileForXZ(x, z)).?;
            defer gpa.free(path);
            try cwd.writeFile(io, .{ .sub_path = path, .data = std.mem.sliceAsBytes(file) });
            const loaded = try loader.loadChunk(world_heap.allocator(), &h.world, x, z);
            try r.expect(bool, 0, loaded != null);
            if (loaded) |c| {
                try r.expect(i32, 1, c.x_position);
                try r.expect(i32, 2, c.z_position);
                try r.expect(i32, 3, @intCast(c.chunk_tile_entity_map.count()));
                const bytes = try stored(c, &h.world);
                defer gpa.free(bytes);
                try r.expectHashBytes(4, bytes);
            }
        } else if (r.is("save")) {
            h.time = r.arg(i64, 3);
            const x = r.arg(i32, 1);
            const z = r.arg(i32, 2);
            const path = (try loader.chunkFileForXZ(x, z)).?;
            defer gpa.free(path);
            const old: ?i64 = if (cwd.statFile(io, path, .{})) |stat| @intCast(stat.size) else |_| null;
            try r.expect(bool, 0, old != null);
            h.info.setSizeOnDisk(1000);
            const chunk = try build(&h.world, r.arg(i64, 0), x, z);
            defer drop(chunk);
            try loader.saveChunk(&h.world, chunk);
            // The compressed size is not Java's, so the total is checked against the files.
            const new: i64 = @intCast((try cwd.statFile(io, path, .{})).size);
            try std.testing.expectEqual(1000 - (old orelse 0) + new, h.info.getSizeOnDisk());
            const loaded = (try loader.loadChunk(world_heap.allocator(), &h.world, x, z)).?;
            const bytes = try stored(loaded, &h.world);
            defer gpa.free(bytes);
            try r.expectHashBytes(1, bytes);
        } else if (r.is("loadMissing")) {
            var missing: Loader = .init(gpa, io, edges_dir, r.arg(bool, 2));
            const loaded = try missing.loadChunk(world_heap.allocator(), &h.world, r.arg(i32, 0), r.arg(i32, 1));
            try r.expect(bool, 0, loaded == null);
            try r.expect(i32, 1, try countFiles(edges_dir));
        } else if (r.is("saveFails")) {
            h.time = 77;
            var edges: Loader = .init(gpa, io, edges_dir, true);
            const blocked = try std.fmt.bufPrint(&buf, "{s}/tmp_chunk.dat", .{edges_dir});
            if (!exists(blocked)) try cwd.createDir(io, blocked, .default_dir);
            const path = (try edges.chunkFileForXZ(r.arg(i32, 1), r.arg(i32, 2))).?;
            defer gpa.free(path);
            var old_buf: [16]i8 = undefined;
            const old = fixture.parseArray(i8, r.args[3], &old_buf);
            if (old.len > 0) try cwd.writeFile(io, .{ .sub_path = path, .data = std.mem.sliceAsBytes(old) });
            h.info.setSizeOnDisk(1000);
            const chunk = try build(&h.world, r.arg(i64, 0), r.arg(i32, 1), r.arg(i32, 2));
            defer drop(chunk);
            try edges.saveChunk(&h.world, chunk);
            try r.expect(i64, 0, h.info.getSizeOnDisk());
            try r.expect(bool, 1, chunk.has_entities);
            const left = if (exists(path)) try cwd.readFileAlloc(io, path, gpa, .unlimited) else try gpa.alloc(u8, 0);
            defer gpa.free(left);
            try r.expectHashBytes(2, left);
            const stat = try cwd.statFile(io, blocked, .{});
            try r.expect(bool, 3, stat.kind == .directory);
            try r.expect(i32, 4, try countFiles(edges_dir));
        } else if (r.is("nothing")) {
            var edges: Loader = .init(gpa, io, edges_dir, true);
            try cwd.deleteDir(io, try std.fmt.bufPrint(&buf, "{s}/tmp_chunk.dat", .{edges_dir}));
            const chunk = try build(&h.world, r.arg(i64, 0), r.arg(i32, 1), r.arg(i32, 2));
            defer drop(chunk);
            edges.func_814_a();
            edges.saveExtraData();
            try edges.saveExtraChunkData(&h.world, chunk);
            try r.expect(i64, 0, h.info.getSizeOnDisk());
            try r.expect(bool, 1, chunk.has_entities);
            try r.expect(i32, 2, try countFiles(edges_dir));
            const bytes = try stored(chunk, &h.world);
            defer gpa.free(bytes);
            try r.expectHashBytes(3, bytes);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}

// The folder itself and all there is in it.
fn countFiles(path: []const u8) !i32 {
    var dir = try std.Io.Dir.cwd().openDir(io, path, .{ .iterate = true });
    defer dir.close(io);
    var walker = try dir.walk(gpa);
    defer walker.deinit();
    var n: i32 = 1;
    while (try walker.next(io)) |_| n += 1;
    return n;
}

fn exists(path: []const u8) bool {
    std.Io.Dir.cwd().access(io, path, .{}) catch return false;
    return true;
}

// Only for 0..63.
fn base36(buf: *[8]u8, value: i32) []const u8 {
    const digits = "0123456789abcdefghijklmnopqrstuvwxyz";
    const v: usize = @intCast(value);
    if (v < 36) {
        buf[0] = digits[v];
        return buf[0..1];
    }
    buf[0] = digits[v / 36];
    buf[1] = digits[v % 36];
    return buf[0..2];
}
