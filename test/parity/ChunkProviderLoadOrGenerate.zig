const std = @import("std");

const java = @import("java");
const mc = @import("mc");
const oop = java.oop;
const Chunk = mc.Chunk;
const World = mc.World;
const Provider = mc.ChunkProviderLoadOrGenerate;
const IChunkProvider = mc.IChunkProvider;

const fixture = @import("fixture.zig");

var log: std.ArrayList(i32) = .empty;

fn note(values: []const i32) void {
    log.appendSlice(std.testing.allocator, values) catch @panic("OOM");
}

const Harness = struct {
    world: World,
    time: i64 = 0,
    vtable: World.Hooks.VTable = undefined,
    chunk_vtable: World.ChunkHooks.VTable = undefined,

    fn attach(h: *Harness) void {
        h.vtable.getWorldTime = getWorldTime;
        h.chunk_vtable.func_31054_a = tiles;
        h.chunk_vtable.func_636_a = loaded;
        h.chunk_vtable.func_632_b = unloaded;
        h.world.hooks = .{ .ptr = h, .vtable = &h.vtable };
        h.world.chunk_hooks = .{ .ptr = h, .vtable = &h.chunk_vtable };
    }
    fn getWorldTime(p: *anyopaque) i64 {
        const h: *Harness = @ptrCast(@alignCast(p));
        return h.time;
    }
    fn tiles(_: *anyopaque, list: []const *mc.TileEntity) void {
        note(&.{ 1, @intCast(list.len) });
    }
    fn loaded(_: *anyopaque, list: []const *mc.Entity) void {
        note(&.{ 2, @intCast(list.len) });
    }
    fn unloaded(_: *anyopaque, list: []const *mc.Entity) void {
        note(&.{ 3, @intCast(list.len) });
    }
};

fn kind(x: i32, z: i32) u32 {
    return @abs(x * 31 + z * 17) % 11;
}

fn make(gpa: std.mem.Allocator, world: *World, x: i32, z: i32) !*Chunk {
    const blocks = try gpa.alloc(i8, 32768);
    errdefer gpa.free(blocks);
    @memset(blocks, 0);
    const c = try Chunk.initBlocks(gpa, world, blocks, x, z);
    c.has_entities = kind(x, z) % 3 == 0;
    c.never_save = kind(x, z) == 4;
    c.is_terrain_populated = kind(x, z) == 2;
    return c;
}

const Loader = struct {
    pub fn loadChunk(_: *Loader, gpa: std.mem.Allocator, world: *World, x: i32, z: i32) !?*Chunk {
        note(&.{ 4, x, z });
        if (kind(x, z) == 7) return error.IOException;
        return if (kind(x, z) < 3) try make(gpa, world, x, z) else null;
    }
    pub fn saveChunk(_: *Loader, _: *World, c: *Chunk) !void {
        note(&.{ 5, c.x_position, c.z_position, @intCast(c.last_save_time) });
        if (kind(c.x_position, c.z_position) == 8) return error.IOException;
    }
    pub fn saveExtraChunkData(_: *Loader, _: *World, c: *Chunk) !void {
        note(&.{ 6, c.x_position, c.z_position });
        if (kind(c.x_position, c.z_position) == 9) return error.IOException;
    }
    pub fn func_814_a(_: *Loader) void {
        note(&.{7});
    }
    pub fn saveExtraData(_: *Loader) void {
        note(&.{8});
    }
};

const Generator = struct {
    world: *World,

    pub fn chunkExists(_: *Generator, _: i32, _: i32) bool {
        return true;
    }
    pub fn provideChunk(g: *Generator, gpa: std.mem.Allocator, x: i32, z: i32) !*Chunk {
        note(&.{ 9, x, z });
        return make(gpa, g.world, x, z);
    }
    pub fn prepareChunk(g: *Generator, gpa: std.mem.Allocator, x: i32, z: i32) !*Chunk {
        return g.provideChunk(gpa, x, z);
    }
    pub fn populate(_: *Generator, _: IChunkProvider, x: i32, z: i32) void {
        note(&.{ 10, x, z });
    }
    pub fn saveChunks(_: *Generator, _: bool, _: ?mc.IProgressUpdate) bool {
        return true;
    }
    pub fn unload100OldestChunks(_: *Generator) bool {
        note(&.{11});
        return false;
    }
    pub fn canSave(_: *Generator) bool {
        return true;
    }
    pub fn makeString(_: *Generator) []const u8 {
        return "g";
    }
};

const Progress = struct {
    pub fn resetProgressAndMessage(_: *Progress, _: []const u8) void {}
    pub fn displayLoadingString(_: *Progress, _: []const u8) void {}
    pub fn setLoadingProgress(_: *Progress, percent: i32) void {
        note(&.{ 12, percent });
    }
};

fn expectLog(token: []const u8) !void {
    var expected: [16384]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, token, &expected), log.items);
    log.clearRetainingCapacity();
}

fn noteChunk(c: *Chunk, blank: *Chunk) void {
    if (c == blank) note(&.{0}) else note(&.{ 1, c.x_position, c.z_position });
}

test "the 32x32 chunk cache behaves as b1.7.3's" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    defer log.deinit(gpa);

    var harness: Harness = .{ .world = .{ .rand = .init(0) } };
    harness.attach();
    var loader: Loader = .{};
    var generator: Generator = .{ .world = &harness.world };
    var progress: Progress = .{};
    var chunks: [1024]?*Chunk = undefined;
    var blank = try mc.EmptyChunk.init(gpa, &harness.world, 0, 0);
    defer blank.base.deinit();
    var provider: Provider = .init(gpa);
    defer provider.deinit();

    var it = fixture.iter(@embedFile("fixtures/ChunkProviderLoadOrGenerate.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        const p = &provider;
        if (r.is("new")) {
            provider.deinit();
            provider = .init(gpa);
            harness.time = 0;
            harness.world.finding_spawn_point = false;
            @memset(&chunks, null);
            // As in the generator, one per run: populate marks it.
            blank.base.deinit();
            blank = try mc.EmptyChunk.init(gpa, &harness.world, 0, 0);
            p.blank_chunk = &blank.base;
            p.chunks = &chunks;
            p.world_obj = &harness.world;
            if (r.arg(bool, 0)) p.chunk_loader = .from(Loader, &loader);
            if (r.arg(bool, 1)) p.chunk_provider = .from(Generator, &generator);
            log.clearRetainingCapacity();
            continue;
        }
        const iface = p.iface();
        if (r.is("unload")) {
            try r.expect(bool, 0, try iface.unload100OldestChunks());
            try expectLog(r.rets[1]);
        } else if (r.is("provide")) {
            noteChunk(try iface.provideChunk(gpa, r.arg(i32, 0), r.arg(i32, 1)), &blank.base);
            try expectLog(r.rets[0]);
        } else if (r.is("prepare")) {
            noteChunk(try iface.prepareChunk(gpa, r.arg(i32, 0), r.arg(i32, 1)), &blank.base);
            try expectLog(r.rets[0]);
        } else if (r.is("exists")) {
            try r.expect(bool, 0, iface.chunkExists(r.arg(i32, 0), r.arg(i32, 1)));
            try r.expect(bool, 1, p.canChunkExist(r.arg(i32, 0), r.arg(i32, 1)));
        } else if (r.is("over")) {
            p.setCurrentChunkOver(r.arg(i32, 0), r.arg(i32, 1));
        } else if (r.is("finding")) {
            harness.world.finding_spawn_point = r.arg(bool, 0);
        } else if (r.is("modify")) {
            if (chunks[@intCast(r.arg(i32, 0))]) |c| c.is_modified = true;
        } else if (r.is("time")) {
            harness.time = r.arg(i64, 0);
        } else if (r.is("save")) {
            const update: ?mc.IProgressUpdate = if (r.arg(bool, 1)) .from(Progress, &progress) else null;
            try r.expect(bool, 0, try iface.saveChunks(r.arg(bool, 0), update));
            try expectLog(r.rets[1]);
        } else if (r.is("populate")) {
            try iface.populate(iface, r.arg(i32, 0), r.arg(i32, 1));
            try expectLog(r.rets[0]);
        } else if (r.is("makeString")) {
            var name: [64]i8 = undefined;
            try std.testing.expectEqualStrings(std.mem.sliceAsBytes(fixture.parseArray(i8, r.rets[0], &name)), iface.makeString());
            try r.expect(bool, 1, iface.canSave());
        } else if (r.is("list")) {
            for (chunks) |slot| {
                if (slot) |c| note(&.{ c.x_position, c.z_position, @intFromBool(c.is_modified), @intFromBool(c.is_terrain_populated), @intCast(c.last_save_time) });
            }
            try expectLog(r.rets[0]);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
