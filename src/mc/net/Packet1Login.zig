const std = @import("std");

const java = @import("java");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet1Login = @This();

pub const Base = Packet;
pub const packet_id: i32 = 1;

base: Packet = undefined,
protocol_version: i32 = 0,
username: ?[]const u8 = null,
map_seed: i64 = 0,
dimension: i8 = 0,

/// java: Packet1Login.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet1Login {
    return Packet.create(Packet1Login, gpa, .{});
}

/// java: Packet1Login.<init>(Ljava/lang/String;I)V
pub fn initClient(gpa: std.mem.Allocator, username: []const u8, protocol_version: i32) !*Packet1Login {
    return initServer(gpa, username, protocol_version, 0, 0);
}

/// java: Packet1Login.<init>(Ljava/lang/String;IJB)V
pub fn initServer(gpa: std.mem.Allocator, username: []const u8, protocol_version: i32, map_seed: i64, dimension: i8) !*Packet1Login {
    const text = try gpa.dupe(u8, username);
    errdefer gpa.free(text);
    return Packet.create(Packet1Login, gpa, .{ .username = text, .protocol_version = protocol_version, .map_seed = map_seed, .dimension = dimension });
}

pub fn deinit(self: *Packet1Login, gpa: std.mem.Allocator) void {
    if (self.username) |text| gpa.free(text);
}

/// java: Packet1Login.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet1Login, r: *std.Io.Reader) !void {
    self.protocol_version = try r.takeInt(i32, .big);
    const gpa = self.base.gpa;
    const text = try Packet.readString(gpa, r, 16);
    if (self.username) |old| gpa.free(old);
    self.username = text;
    self.map_seed = try r.takeInt(i64, .big);
    self.dimension = try r.takeInt(i8, .big);
}

/// java: Packet1Login.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet1Login, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.protocol_version, .big);
    try Packet.writeString(self.username.?, w);
    try w.writeInt(i64, self.map_seed, .big);
    try w.writeInt(i8, self.dimension, .big);
}

/// java: Packet1Login.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet1Login, handler: NetHandler) void {
    handler.handleLogin(self);
}

/// java: Packet1Login.getPacketSize()I
pub fn getPacketSize(self: *Packet1Login) i32 {
    return 4 +% java.string.length(self.username.?) +% 4 +% 5;
}
