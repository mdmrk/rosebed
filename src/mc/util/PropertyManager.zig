const java = @import("java");
const std = @import("std");

const PropertyManager = @This();

const Level = enum {
    warning,
    info,
};

const Entry = struct {
    key: []const u8,
    value: []const u8,
};

/// java: PropertyManager.<clinit>()V
pub var logger: Logger = .{ .name = "Minecraft" };

pub const Logger = struct {
    name: []const u8,

    pub fn log(_: Logger, level: Level, message: []const u8) void {
        std.debug.print("[{s}][{s}]\n", .{ @tagName(level), message });
    }
};

gpa: std.mem.Allocator = std.heap.page_allocator,
path: []const u8 = "",
server_properties: std.ArrayList(Entry) = .empty,

/// java: PropertyManager.<init>(Ljava/io/File;)V
pub fn init(gpa: std.mem.Allocator, path: []const u8) !*PropertyManager {
    const self = try gpa.create(PropertyManager);
    self.* = .{ .gpa = gpa, .path = path, .server_properties = .empty };
    if (std.Io.Dir.cwd().access(std.Io.Threaded.global_single_threaded.io(), path, .{})) |_| {
        // TODO(port: server-1) the Java catches whatever load throws and logs it.
        @panic("TODO(port: server-1)");
    } else |_| {
        logger.log(.warning, try std.fmt.allocPrint(gpa, "{s} does not exist", .{path}));
        try self.generateNewProperties();
    }
    return self;
}

pub fn deinit(self: *PropertyManager) void {
    for (self.server_properties.items) |e| {
        self.gpa.free(e.key);
        self.gpa.free(e.value);
    }
    self.server_properties.deinit(self.gpa);
}

/// java: PropertyManager.generateNewProperties()V
pub fn generateNewProperties(self: *PropertyManager) !void {
    logger.log(.info, "Generating new properties file");
    try self.saveProperties();
}

/// java: PropertyManager.saveProperties()V
pub fn saveProperties(_: *PropertyManager) !void {
    // TODO(port: server-1) Properties.store needs the java.util.Properties writer.
    @panic("TODO(port: server-1)");
}

/// java: PropertyManager.getStringProperty(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;
pub fn getStringProperty(self: *PropertyManager, key: []const u8, fallback: []const u8) ![]const u8 {
    if (self.indexOfKey(key) == null) {
        try self.putValue(key, fallback);
        try self.saveProperties();
    }
    return self.getProperty(key, fallback);
}

/// java: PropertyManager.getIntProperty(Ljava/lang/String;I)I
pub fn getIntProperty(self: *PropertyManager, key: []const u8, fallback: i32) !i32 {
    const text = try self.getStringProperty(key, try intToString(self.gpa, fallback));
    return std.fmt.parseInt(i32, text, 10) catch blk: {
        try self.putValue(key, try intToString(self.gpa, fallback));
        break :blk fallback;
    };
}

/// java: PropertyManager.getBooleanProperty(Ljava/lang/String;Z)Z
pub fn getBooleanProperty(self: *PropertyManager, key: []const u8, fallback: bool) !bool {
    const text = try self.getStringProperty(key, try boolToString(self.gpa, fallback));
    return std.ascii.eqlIgnoreCase(text, "true");
}

/// java: PropertyManager.setProperty(Ljava/lang/String;Z)V
pub fn setProperty(self: *PropertyManager, key: []const u8, value: bool) !void {
    try self.putValue(key, try boolToString(self.gpa, value));
    try self.saveProperties();
}

fn indexOfKey(self: *const PropertyManager, key: []const u8) ?usize {
    for (self.server_properties.items, 0..) |e, i| {
        if (std.mem.eql(u8, e.key, key)) return i;
    }
    return null;
}

fn putValue(self: *PropertyManager, key: []const u8, value: []const u8) !void {
    if (self.indexOfKey(key)) |i| {
        self.gpa.free(self.server_properties.items[i].value);
        self.server_properties.items[i].value = try self.gpa.dupe(u8, value);
    } else {
        try self.server_properties.append(self.gpa, .{
            .key = try self.gpa.dupe(u8, key),
            .value = try self.gpa.dupe(u8, value),
        });
    }
}

fn getProperty(self: *const PropertyManager, key: []const u8, fallback: []const u8) []const u8 {
    for (self.server_properties.items) |e| {
        if (std.mem.eql(u8, e.key, key)) return e.value;
    }
    return fallback;
}

fn intToString(gpa: std.mem.Allocator, value: i32) ![]u8 {
    return try std.fmt.allocPrint(gpa, "{d}", .{value});
}

fn boolToString(gpa: std.mem.Allocator, value: bool) ![]u8 {
    return try std.fmt.allocPrint(gpa, "{}", .{value});
}
