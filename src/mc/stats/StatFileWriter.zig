const std = @import("std");

const java = @import("java");

const Session = @import("../client/Session.zig");
const Achievement = @import("Achievement.zig");
const StatBase = @import("StatBase.zig");
const StatList = @import("StatList.zig");
const StatsSyncher = @import("StatsSyncher.zig");

const StatFileWriter = @This();

// Java hashes stats by identity, so its iteration order differs from run to run.
const StatContext = struct {
    pub fn hashCode(stat: *StatBase) i32 {
        return stat.stat_id;
    }
    pub fn equals(a: *StatBase, b: *StatBase) bool {
        return a == b;
    }
};

pub const Map = java.HashMap(*StatBase, i32, StatContext);

pub const ReadError = error{ BadStats, StackOverflow, OutOfMemory };

gpa: std.mem.Allocator,
field_25102_a: Map = .empty,
field_25101_b: Map = .empty,
field_27189_c: bool = false,
stats_syncher: ?*StatsSyncher = null,

/// java: StatFileWriter.<init>(LSession;Ljava/io/File;)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, session: *const Session, dir: []const u8) !*StatFileWriter {
    const self = try gpa.create(StatFileWriter);
    errdefer gpa.destroy(self);
    self.* = .{ .gpa = gpa };
    errdefer self.deinitMaps();

    const stats_dir = try std.fs.path.join(gpa, &.{ dir, "stats" });
    defer gpa.free(stats_dir);
    const cwd = std.Io.Dir.cwd();
    cwd.createDir(io, stats_dir, .default_dir) catch {};

    var names: std.ArrayList([]u8) = .empty;
    defer {
        for (names.items) |n| gpa.free(n);
        names.deinit(gpa);
    }
    {
        var listed = try cwd.openDir(io, dir, .{ .iterate = true });
        defer listed.close(io);
        var it = listed.iterate();
        while (try it.next(io)) |entry| {
            if (std.mem.startsWith(u8, entry.name, "stats_") and std.mem.endsWith(u8, entry.name, ".dat")) {
                try names.ensureUnusedCapacity(gpa, 1);
                names.appendAssumeCapacity(try gpa.dupe(u8, entry.name));
            }
        }
    }
    for (names.items) |name| {
        const from = try std.fs.path.join(gpa, &.{ dir, name });
        defer gpa.free(from);
        const to = try std.fs.path.join(gpa, &.{ stats_dir, name });
        defer gpa.free(to);
        if (cwd.access(io, to, .{})) |_| {} else |_| {
            std.log.info("Relocating {s}", .{name});
            cwd.rename(from, cwd, to, io) catch {};
        }
    }

    self.stats_syncher = try StatsSyncher.init(gpa, io, session, self, stats_dir);
    return self;
}

pub fn deinit(self: *StatFileWriter) void {
    if (self.stats_syncher) |s| s.deinit();
    self.deinitMaps();
    self.gpa.destroy(self);
}

fn deinitMaps(self: *StatFileWriter) void {
    self.field_25102_a.deinit(self.gpa);
    self.field_25101_b.deinit(self.gpa);
}

/// java: StatFileWriter.readStat(LStatBase;I)V
pub fn readStat(self: *StatFileWriter, stat: *StatBase, value: i32) std.mem.Allocator.Error!void {
    try self.writeStatToMap(&self.field_25101_b, stat, value);
    try self.writeStatToMap(&self.field_25102_a, stat, value);
    self.field_27189_c = true;
}

/// java: StatFileWriter.writeStatToMap(Ljava/util/Map;LStatBase;I)V
fn writeStatToMap(self: *StatFileWriter, map: *Map, stat: *StatBase, value: i32) std.mem.Allocator.Error!void {
    const old = map.get(stat) orelse 0;
    _ = try map.put(self.gpa, stat, old +% value);
}

/// java: StatFileWriter.func_27176_a()Ljava/util/Map;
pub fn func_27176_a(self: *StatFileWriter) std.mem.Allocator.Error!Map {
    var copy: Map = .empty;
    errdefer copy.deinit(self.gpa);
    var it = self.field_25101_b.iterator();
    while (it.next()) |node| _ = try copy.put(self.gpa, node.key, node.value);
    return copy;
}

/// java: StatFileWriter.func_27179_a(Ljava/util/Map;)V
pub fn func_27179_a(self: *StatFileWriter, map: ?*Map) std.mem.Allocator.Error!void {
    const other = map orelse return;
    self.field_27189_c = true;
    var it = other.iterator();
    while (it.next()) |node| {
        try self.writeStatToMap(&self.field_25101_b, node.key, node.value);
        try self.writeStatToMap(&self.field_25102_a, node.key, node.value);
    }
}

/// java: StatFileWriter.func_27180_b(Ljava/util/Map;)V
pub fn func_27180_b(self: *StatFileWriter, map: ?*Map) std.mem.Allocator.Error!void {
    const other = map orelse return;
    var it = other.iterator();
    while (it.next()) |node| {
        const unsent = self.field_25101_b.get(node.key) orelse 0;
        _ = try self.field_25102_a.put(self.gpa, node.key, node.value +% unsent);
    }
}

/// java: StatFileWriter.func_27187_c(Ljava/util/Map;)V
pub fn func_27187_c(self: *StatFileWriter, map: ?*Map) std.mem.Allocator.Error!void {
    const other = map orelse return;
    self.field_27189_c = true;
    var it = other.iterator();
    while (it.next()) |node| try self.writeStatToMap(&self.field_25101_b, node.key, node.value);
}

fn stringOf(value: std.json.Value) error{BadStats}![]const u8 {
    return switch (value) {
        .string, .number_string => |s| s,
        else => error.BadStats,
    };
}

// Integer.parseInt: unlike Zig, no digit separators.
fn parseJavaInt(text: []const u8) error{BadStats}!i32 {
    if (std.mem.indexOfScalar(u8, text, '_') != null) return error.BadStats;
    return std.fmt.parseInt(i32, text, 10) catch error.BadStats;
}

// MD5String.func_27369_a: as many bytes as the string has chars, printed as a BigInteger.
fn md5String(gpa: std.mem.Allocator, salt: []const u8, text: []const u8) std.mem.Allocator.Error![]u8 {
    const joined = try std.mem.concat(gpa, u8, &.{ salt, text });
    defer gpa.free(joined);
    const chars: usize = @intCast(java.string.length(joined));
    var digest: [16]u8 = undefined;
    std.crypto.hash.Md5.hash(joined[0..chars], &digest, .{});
    return std.fmt.allocPrint(gpa, "{x}", .{std.mem.readInt(u128, &digest, .big)});
}

// Java's parser calls itself for each array or object inside another, and std.json does not.
// About where the stack ends in Java 8 when it reads its first file (port/DIVERGENCES.md).
const max_depth = 1000;

fn overflowsStack(gpa: std.mem.Allocator, text: []const u8) std.mem.Allocator.Error!bool {
    var scanner: std.json.Scanner = .initCompleteInput(gpa, text);
    defer scanner.deinit();
    while (scanner.stackHeight() <= max_depth) {
        const token = scanner.next() catch |e| switch (e) {
            error.OutOfMemory => return error.OutOfMemory,
            else => return false,
        };
        if (token == .end_of_document) return false;
    }
    return true;
}

/// java: StatFileWriter.func_27177_a(Ljava/lang/String;)Ljava/util/Map;
/// The caller owns the map. `error.BadStats` stands for the exceptions Java lets through.
pub fn func_27177_a(gpa: std.mem.Allocator, text: []const u8) ReadError!?Map {
    var result: Map = .empty;
    errdefer result.deinit(gpa);

    if (try overflowsStack(gpa, text)) return error.StackOverflow;
    const parsed = std.json.parseFromSlice(std.json.Value, gpa, text, .{ .parse_numbers = false }) catch |e| switch (e) {
        error.OutOfMemory => return error.OutOfMemory,
        // J_InvalidSyntaxException is printed and the empty map returned.
        else => return result,
    };
    defer parsed.deinit();
    const root = switch (parsed.value) {
        .object => |o| o,
        .array => return error.BadStats,
        else => return result,
    };

    var checked: std.ArrayList(u8) = .empty;
    defer checked.deinit(gpa);
    const changes = root.get("stats-change") orelse return error.BadStats;
    if (changes != .array) return error.BadStats;
    for (changes.array.items) |change| {
        if (change != .object) return error.BadStats;
        var fields = change.object.iterator();
        const field = fields.next() orelse return error.BadStats;
        const id = try parseJavaInt(field.key_ptr.*);
        const value = try parseJavaInt(try stringOf(field.value_ptr.*));
        if (StatList.func_27361_a(id)) |stat| {
            const line = try std.fmt.allocPrint(gpa, "{s},{d},", .{ stat.stat_guid orelse "null", value });
            defer gpa.free(line);
            try checked.appendSlice(gpa, line);
            _ = try result.put(gpa, stat, value);
        } else {
            std.log.info("{d} is not a valid stat", .{id});
        }
    }

    const sum = try md5String(gpa, "local", checked.items);
    defer gpa.free(sum);
    const expected = try stringOf(root.get("checksum") orelse return error.BadStats);
    if (!std.mem.eql(u8, sum, expected)) {
        std.log.info("CHECKSUM MISMATCH", .{});
        result.deinit(gpa);
        return null;
    }
    return result;
}

/// java: StatFileWriter.func_27185_a(Ljava/lang/String;Ljava/lang/String;Ljava/util/Map;)Ljava/lang/String;
/// `map` is anything whose `iterator()` yields nodes with a `key` and a `value`.
pub fn func_27185_a(gpa: std.mem.Allocator, user: ?[]const u8, session_id: ?[]const u8, map: anytype) std.mem.Allocator.Error![]u8 {
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(gpa);
    var checked: std.ArrayList(u8) = .empty;
    defer checked.deinit(gpa);
    var first = true;
    try out.appendSlice(gpa, "{\r\n");
    if (user != null and session_id != null) {
        try out.appendSlice(gpa, "  \"user\":{\r\n    \"name\":\"");
        try out.appendSlice(gpa, user.?);
        try out.appendSlice(gpa, "\",\r\n    \"sessionid\":\"");
        try out.appendSlice(gpa, session_id.?);
        try out.appendSlice(gpa, "\"\r\n  },\r\n");
    }

    try out.appendSlice(gpa, "  \"stats-change\":[");
    var it = map.iterator();
    while (it.next()) |node| {
        if (!first) {
            try out.appendSlice(gpa, "},");
        } else {
            first = false;
        }
        var buf: [64]u8 = undefined;
        try out.appendSlice(gpa, std.fmt.bufPrint(&buf, "\r\n    {{\"{d}\":{d}", .{ node.key.stat_id, node.value }) catch unreachable);
        try checked.appendSlice(gpa, node.key.stat_guid orelse "null");
        try checked.appendSlice(gpa, std.fmt.bufPrint(&buf, ",{d},", .{node.value}) catch unreachable);
    }
    if (!first) try out.appendSlice(gpa, "}");

    const sum = try md5String(gpa, session_id orelse "null", checked.items);
    defer gpa.free(sum);
    try out.appendSlice(gpa, "\r\n  ],\r\n  \"checksum\":\"");
    try out.appendSlice(gpa, sum);
    try out.appendSlice(gpa, "\"\r\n}");
    return out.toOwnedSlice(gpa);
}

/// java: StatFileWriter.hasAchievementUnlocked(LAchievement;)Z
pub fn hasAchievementUnlocked(self: *StatFileWriter, achievement: *Achievement) bool {
    return self.field_25102_a.containsKey(&achievement.base);
}

/// java: StatFileWriter.func_27181_b(LAchievement;)Z
pub fn func_27181_b(self: *StatFileWriter, achievement: *Achievement) bool {
    const parent = achievement.parent_achievement orelse return true;
    return self.hasAchievementUnlocked(parent);
}

/// java: StatFileWriter.writeStat(LStatBase;)I
pub fn writeStat(self: *StatFileWriter, stat: *StatBase) i32 {
    return self.field_25102_a.get(stat) orelse 0;
}

/// java: StatFileWriter.func_27175_b()V
pub fn func_27175_b(_: *StatFileWriter) void {}

/// java: StatFileWriter.syncStats()V
pub fn syncStats(self: *StatFileWriter) std.mem.Allocator.Error!void {
    var copy = try self.func_27176_a();
    defer copy.deinit(self.gpa);
    self.stats_syncher.?.syncStatsFileWithMap(&copy);
}

/// java: StatFileWriter.func_27178_d()V
pub fn func_27178_d(self: *StatFileWriter) !void {
    const syncher = self.stats_syncher.?;
    if (self.field_27189_c and syncher.func_27420_b()) {
        try syncher.func_27424_a(try self.func_27176_a());
    }
    try syncher.func_27425_c();
}
