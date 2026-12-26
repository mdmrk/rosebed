const std = @import("std");

const java = @import("java");

const Session = @import("../client/Session.zig");
const StatFileWriter = @import("StatFileWriter.zig");

const StatsSyncher = @This();

const Map = StatFileWriter.Map;

/// Java's Errors, which its `catch (Exception)` lets through.
pub const Error = error{ StackOverflow, OutOfMemory };

// What Java prints with printStackTrace, which is not among the lines of the game.
const log = std.log.scoped(.stack_trace);

/// What the two threads do: ThreadStatSyncherReceive, and ThreadStatSyncherSend with its own map.
pub const Work = union(enum) {
    receive,
    send: Map,

    pub fn run(work: Work, self: *StatsSyncher) void {
        switch (work) {
            .receive => self.receive(),
            .send => |map| self.send(map),
        }
    }
};

// Starts one of them. A test starts no thread.
pub var launch: *const fn (*StatsSyncher, Work) anyerror!void = startThread;

fn startThread(self: *StatsSyncher, work: Work) anyerror!void {
    self.join();
    self.thread = try std.Thread.spawn(.{}, Work.run, .{ work, self });
}

gpa: std.mem.Allocator,
io: std.Io,
field_27438_a: std.atomic.Value(bool) = .init(false),
// Written by the receive thread before it clears the busy flag.
field_27437_b: std.atomic.Value(?*Map) = .init(null),
field_27436_c: ?*Map = null,
field_27435_d: *StatFileWriter,
field_27434_e: []const u8,
field_27433_f: []const u8,
field_27432_g: []const u8,
field_27431_h: []const u8,
field_27430_i: []const u8,
field_27429_j: []const u8,
field_27428_k: *const Session,
field_27427_l: i32 = 0,
field_27426_m: i32 = 0,
thread: ?std.Thread = null,
paths: std.heap.ArenaAllocator,

/// java: StatsSyncher.<init>(LSession;LStatFileWriter;Ljava/io/File;)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, session: *const Session, writer: *StatFileWriter, dir: []const u8) !*StatsSyncher {
    const self = try gpa.create(StatsSyncher);
    errdefer gpa.destroy(self);
    var paths: std.heap.ArenaAllocator = .init(gpa);
    errdefer paths.deinit();
    const arena = paths.allocator();

    const name = session.username;
    const lower = try java.string.toLowerCase(arena, name);
    const suffixes = [_][]const u8{ "_unsent.dat", ".dat", "_unsent.old", ".old", "_unsent.tmp", ".tmp" };
    var files: [suffixes.len][]const u8 = undefined;
    for (&files, suffixes) |*file, suffix| {
        const base = try std.mem.concat(arena, u8, &.{ "stats_", lower, suffix });
        file.* = try std.fs.path.join(arena, &.{ dir, base });
    }

    self.* = .{
        .gpa = gpa,
        .io = io,
        .field_27435_d = writer,
        .field_27434_e = files[0],
        .field_27433_f = files[1],
        .field_27430_i = files[2],
        .field_27429_j = files[3],
        .field_27432_g = files[4],
        .field_27431_h = files[5],
        .field_27428_k = session,
        .paths = undefined,
    };
    if (!std.mem.eql(u8, lower, name)) {
        for (files, suffixes) |file, suffix| {
            const old = try std.mem.concat(arena, u8, &.{ "stats_", name, suffix });
            try self.func_28214_a(dir, old, file);
        }
    }
    self.paths = paths;

    if (self.exists(self.field_27434_e)) {
        var unsent = try self.func_27415_a(self.field_27434_e, self.field_27432_g, self.field_27430_i);
        defer if (unsent) |*m| m.deinit(gpa);
        try writer.func_27179_a(if (unsent) |*m| m else null);
    }

    try self.func_27418_a();
    return self;
}

pub fn deinit(self: *StatsSyncher) void {
    self.join();
    if (self.field_27437_b.load(.acquire)) |m| self.destroyMap(m);
    if (self.field_27436_c) |m| self.destroyMap(m);
    self.paths.deinit();
    self.gpa.destroy(self);
}

/// Waits for the running thread, if any.
pub fn join(self: *StatsSyncher) void {
    if (self.thread) |t| t.join();
    self.thread = null;
}

fn destroyMap(self: *StatsSyncher, map: *Map) void {
    map.deinit(self.gpa);
    self.gpa.destroy(map);
}

fn exists(self: *StatsSyncher, path: []const u8) bool {
    std.Io.Dir.cwd().access(self.io, path, .{}) catch return false;
    return true;
}

fn renameTo(self: *StatsSyncher, from: []const u8, to: []const u8) void {
    const cwd = std.Io.Dir.cwd();
    cwd.rename(from, cwd, to, self.io) catch {};
}

/// java: StatsSyncher.func_28214_a(Ljava/io/File;Ljava/lang/String;Ljava/io/File;)V
fn func_28214_a(self: *StatsSyncher, dir: []const u8, name: []const u8, to: []const u8) std.mem.Allocator.Error!void {
    const from = try std.fs.path.join(self.gpa, &.{ dir, name });
    defer self.gpa.free(from);
    const stat = std.Io.Dir.cwd().statFile(self.io, from, .{}) catch return;
    if (stat.kind != .directory and !self.exists(to)) self.renameTo(from, to);
}

/// java: StatsSyncher.func_27415_a(Ljava/io/File;Ljava/io/File;Ljava/io/File;)Ljava/util/Map;
pub fn func_27415_a(self: *StatsSyncher, current: []const u8, tmp: []const u8, old: []const u8) Error!?Map {
    return if (self.exists(current)) self.func_27408_a(current) else if (self.exists(old)) self.func_27408_a(old) else if (self.exists(tmp)) self.func_27408_a(tmp) else null;
}

/// java: StatsSyncher.func_27408_a(Ljava/io/File;)Ljava/util/Map;
fn func_27408_a(self: *StatsSyncher, path: []const u8) Error!?Map {
    return self.read(path) catch |e| switch (e) {
        error.StackOverflow, error.OutOfMemory => |fatal| return fatal,
        else => {
            log.warn("{s}: {t}", .{ path, e });
            return null;
        },
    };
}

fn read(self: *StatsSyncher, path: []const u8) !?Map {
    const data = try std.Io.Dir.cwd().readFileAlloc(self.io, path, self.gpa, .unlimited);
    defer self.gpa.free(data);
    // readLine strips the terminators.
    var len: usize = 0;
    for (data) |c| {
        if (c == '\n' or c == '\r') continue;
        data[len] = c;
        len += 1;
    }
    return StatFileWriter.func_27177_a(self.gpa, data[0..len]);
}

/// java: StatsSyncher.func_27410_a(Ljava/util/Map;Ljava/io/File;Ljava/io/File;Ljava/io/File;)V
fn func_27410_a(self: *StatsSyncher, map: *Map, current: []const u8, tmp: []const u8, old: []const u8) !void {
    const text = try StatFileWriter.func_27185_a(self.gpa, self.field_27428_k.username, "local", map);
    defer self.gpa.free(text);
    const cwd = std.Io.Dir.cwd();
    try cwd.writeFile(self.io, .{ .sub_path = tmp, .data = text });
    if (self.exists(old)) cwd.deleteFile(self.io, old) catch cwd.deleteDir(self.io, old) catch {};
    if (self.exists(current)) self.renameTo(current, old);
    self.renameTo(tmp, current);
}

/// java: StatsSyncher.func_27418_a()V
pub fn func_27418_a(self: *StatsSyncher) !void {
    if (self.field_27438_a.load(.acquire)) return error.StatsSyncherBusy;
    self.field_27427_l = 100;
    self.field_27438_a.store(true, .release);
    try launch(self, .receive);
}

// ThreadStatSyncherReceive.run
fn receive(self: *StatsSyncher) void {
    defer _ = func_27416_a(self, false);
    if (func_27422_a(self)) |map| {
        func_27412_a(self, map, func_27423_b(self), func_27411_c(self), func_27413_d(self)) catch |e| log.warn("stats: {t}", .{e});
    } else if (self.exists(func_27423_b(self))) {
        const read_back = func_27409_a(self, func_27423_b(self), func_27411_c(self), func_27413_d(self)) catch |e| {
            log.warn("stats: {t}", .{e});
            return;
        };
        var found = read_back orelse return;
        const map = self.gpa.create(Map) catch {
            found.deinit(self.gpa);
            return;
        };
        map.* = found;
        _ = func_27421_a(self, map);
    }
}

/// java: StatsSyncher.func_27424_a(Ljava/util/Map;)V
/// Takes ownership of `map`.
pub fn func_27424_a(self: *StatsSyncher, map: Map) !void {
    var owned = map;
    errdefer owned.deinit(self.gpa);
    if (self.field_27438_a.load(.acquire)) return error.StatsSyncherBusy;
    self.field_27427_l = 100;
    self.field_27438_a.store(true, .release);
    launch(self, .{ .send = owned }) catch |e| {
        self.field_27438_a.store(false, .release);
        return e;
    };
}

// ThreadStatSyncherSend.run
fn send(self: *StatsSyncher, map: Map) void {
    var owned = map;
    defer _ = func_27416_a(self, false);
    defer owned.deinit(self.gpa);
    func_27412_a(self, &owned, func_27414_e(self), func_27417_f(self), func_27419_g(self)) catch |e| log.warn("stats: {t}", .{e});
}

/// java: StatsSyncher.syncStatsFileWithMap(Ljava/util/Map;)V
pub fn syncStatsFileWithMap(self: *StatsSyncher, map: *Map) void {
    var tries: i32 = 30;
    while (self.field_27438_a.load(.acquire)) {
        tries -= 1;
        if (tries <= 0) break;
        self.io.sleep(.fromMilliseconds(100), .awake) catch {};
    }

    self.field_27438_a.store(true, .release);
    defer self.field_27438_a.store(false, .release);
    self.func_27410_a(map, self.field_27434_e, self.field_27432_g, self.field_27430_i) catch |e| log.warn("stats: {t}", .{e});
}

/// java: StatsSyncher.func_27420_b()Z
pub fn func_27420_b(self: *const StatsSyncher) bool {
    return self.field_27427_l <= 0 and !self.field_27438_a.load(.acquire) and self.field_27436_c == null;
}

/// java: StatsSyncher.func_27425_c()V
pub fn func_27425_c(self: *StatsSyncher) std.mem.Allocator.Error!void {
    if (self.field_27427_l > 0) self.field_27427_l -= 1;
    if (self.field_27426_m > 0) self.field_27426_m -= 1;
    if (self.field_27436_c) |map| {
        try self.field_27435_d.func_27187_c(map);
        self.destroyMap(map);
        self.field_27436_c = null;
    }
    if (self.field_27437_b.swap(null, .acq_rel)) |map| {
        defer self.destroyMap(map);
        try self.field_27435_d.func_27180_b(map);
    }
}

/// java: StatsSyncher.func_27422_a(LStatsSyncher;)Ljava/util/Map;
fn func_27422_a(self: *StatsSyncher) ?*Map {
    return self.field_27437_b.load(.acquire);
}

/// java: StatsSyncher.func_27423_b(LStatsSyncher;)Ljava/io/File;
fn func_27423_b(self: *StatsSyncher) []const u8 {
    return self.field_27433_f;
}

/// java: StatsSyncher.func_27411_c(LStatsSyncher;)Ljava/io/File;
fn func_27411_c(self: *StatsSyncher) []const u8 {
    return self.field_27431_h;
}

/// java: StatsSyncher.func_27413_d(LStatsSyncher;)Ljava/io/File;
fn func_27413_d(self: *StatsSyncher) []const u8 {
    return self.field_27429_j;
}

/// java: StatsSyncher.func_27412_a(LStatsSyncher;Ljava/util/Map;Ljava/io/File;Ljava/io/File;Ljava/io/File;)V
fn func_27412_a(self: *StatsSyncher, map: *Map, current: []const u8, tmp: []const u8, old: []const u8) !void {
    try self.func_27410_a(map, current, tmp, old);
}

/// java: StatsSyncher.func_27421_a(LStatsSyncher;Ljava/util/Map;)Ljava/util/Map;
fn func_27421_a(self: *StatsSyncher, map: *Map) *Map {
    self.field_27437_b.store(map, .release);
    return map;
}

/// java: StatsSyncher.func_27409_a(LStatsSyncher;Ljava/io/File;Ljava/io/File;Ljava/io/File;)Ljava/util/Map;
fn func_27409_a(self: *StatsSyncher, current: []const u8, tmp: []const u8, old: []const u8) Error!?Map {
    return self.func_27415_a(current, tmp, old);
}

/// java: StatsSyncher.func_27416_a(LStatsSyncher;Z)Z
fn func_27416_a(self: *StatsSyncher, busy: bool) bool {
    self.field_27438_a.store(busy, .release);
    return busy;
}

/// java: StatsSyncher.func_27414_e(LStatsSyncher;)Ljava/io/File;
fn func_27414_e(self: *StatsSyncher) []const u8 {
    return self.field_27434_e;
}

/// java: StatsSyncher.func_27417_f(LStatsSyncher;)Ljava/io/File;
fn func_27417_f(self: *StatsSyncher) []const u8 {
    return self.field_27432_g;
}

/// java: StatsSyncher.func_27419_g(LStatsSyncher;)Ljava/io/File;
fn func_27419_g(self: *StatsSyncher) []const u8 {
    return self.field_27430_i;
}
