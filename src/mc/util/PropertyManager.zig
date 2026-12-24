const std = @import("std");

const java = @import("java");

const PropertyManager = @This();

const Table = java.Properties.Table;

// Java recurses until StackOverflowError, which its `catch Exception` does not stop.
const max_save_depth = 64;

gpa: std.mem.Allocator,
io: std.Io,
server_properties: Table = .{},
server_properties_file: []u8,
save_depth: u32 = 0,

pub const Error = error{ OutOfMemory, StackOverflow };

/// java: PropertyManager.<init>(Ljava/io/File;)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, path: []const u8) Error!PropertyManager {
    var self: PropertyManager = .{ .gpa = gpa, .io = io, .server_properties_file = try gpa.dupe(u8, path) };
    errdefer self.deinit();
    if (std.Io.Dir.cwd().access(io, path, .{})) |_| {
        self.load() catch |e| switch (e) {
            error.OutOfMemory => return error.OutOfMemory,
            else => {
                std.log.warn("Failed to load {s}: {t}", .{ path, e });
                try self.generateNewProperties();
            },
        };
    } else |_| {
        std.log.warn("{s} does not exist", .{path});
        try self.generateNewProperties();
    }
    return self;
}

pub fn deinit(self: *PropertyManager) void {
    self.server_properties.deinit(self.gpa);
    self.gpa.free(self.server_properties_file);
}

fn load(self: *PropertyManager) !void {
    const bytes = try std.Io.Dir.cwd().readFileAlloc(self.io, self.server_properties_file, self.gpa, .unlimited);
    defer self.gpa.free(bytes);
    try self.server_properties.load(self.gpa, bytes);
}

/// java: PropertyManager.generateNewProperties()V
pub fn generateNewProperties(self: *PropertyManager) Error!void {
    std.log.info("Generating new properties file", .{});
    try self.saveProperties();
}

/// java: PropertyManager.saveProperties()V
pub fn saveProperties(self: *PropertyManager) Error!void {
    self.store() catch |e| switch (e) {
        // A full allocating writer reports WriteFailed.
        error.WriteFailed => return error.OutOfMemory,
        else => {
            std.log.warn("Failed to save {s}: {t}", .{ self.server_properties_file, e });
            if (self.save_depth == max_save_depth) return error.StackOverflow;
            self.save_depth += 1;
            defer self.save_depth -= 1;
            try self.generateNewProperties();
        },
    };
}

fn store(self: *PropertyManager) !void {
    var out: std.Io.Writer.Allocating = .init(self.gpa);
    defer out.deinit();
    var date: [40]u8 = undefined;
    const seconds: i64 = @intCast(@divFloor(std.Io.Clock.now(.real, self.io).nanoseconds, std.time.ns_per_s));
    try self.server_properties.store(&out.writer, "Minecraft server properties", dateText(&date, seconds));
    try std.Io.Dir.cwd().writeFile(self.io, .{ .sub_path = self.server_properties_file, .data = out.written() });
}

/// java.util.Date.toString() in UTC.
fn dateText(buf: *[40]u8, seconds: i64) []const u8 {
    const epoch: std.time.epoch.EpochSeconds = .{ .secs = @intCast(@max(seconds, 0)) };
    const day = epoch.getEpochDay();
    const year_day = day.calculateYearDay();
    const month_day = year_day.calculateMonthDay();
    const time = epoch.getDaySeconds();
    const weekdays = [_][]const u8{ "Thu", "Fri", "Sat", "Sun", "Mon", "Tue", "Wed" };
    const months = [_][]const u8{ "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" };
    return std.fmt.bufPrint(buf, "{s} {s} {d:0>2} {d:0>2}:{d:0>2}:{d:0>2} UTC {d}", .{
        weekdays[day.day % 7],
        months[month_day.month.numeric() - 1],
        @as(u32, month_day.day_index) + 1,
        time.getHoursIntoDay(),
        time.getMinutesIntoHour(),
        time.getSecondsIntoMinute(),
        year_day.year,
    }) catch unreachable;
}

/// java: PropertyManager.getStringProperty(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;
/// The result is valid until the key is set again.
pub fn getStringProperty(self: *PropertyManager, key: []const u8, default: []const u8) Error![]const u8 {
    if (!self.server_properties.containsKey(key)) {
        try self.server_properties.put(self.gpa, key, default);
        try self.saveProperties();
    }

    return self.server_properties.get(key) orelse default;
}

/// java: PropertyManager.getIntProperty(Ljava/lang/String;I)I
pub fn getIntProperty(self: *PropertyManager, key: []const u8, default: i32) Error!i32 {
    var buf: [11]u8 = undefined;
    const text = std.fmt.bufPrint(&buf, "{d}", .{default}) catch unreachable;
    const value = try self.getStringProperty(key, text);
    return java.int.parseInt(value) catch {
        try self.server_properties.put(self.gpa, key, text);
        return default;
    };
}

/// java: PropertyManager.getBooleanProperty(Ljava/lang/String;Z)Z
pub fn getBooleanProperty(self: *PropertyManager, key: []const u8, default: bool) Error!bool {
    const value = try self.getStringProperty(key, if (default) "true" else "false");
    return std.ascii.eqlIgnoreCase(value, "true");
}

/// java: PropertyManager.setProperty(Ljava/lang/String;Z)V
pub fn setProperty(self: *PropertyManager, key: []const u8, value: bool) Error!void {
    try self.server_properties.put(self.gpa, key, if (value) "true" else "false");
    try self.saveProperties();
}
