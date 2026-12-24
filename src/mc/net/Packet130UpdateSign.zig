const std = @import("std");

const java = @import("java");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet130UpdateSign = @This();

pub const Base = Packet;
pub const packet_id: i32 = 130;

base: Packet = undefined,
x_position: i32 = 0,
y_position: i32 = 0,
z_position: i32 = 0,
sign_lines: ?[4]?[]const u8 = null,

/// java: Packet130UpdateSign.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet130UpdateSign {
    const self = try Packet.create(Packet130UpdateSign, gpa, .{});
    self.base.is_chunk_data_packet = true;
    return self;
}

/// java: Packet130UpdateSign.<init>(III[Ljava/lang/String;)V
pub fn initSign(gpa: std.mem.Allocator, x: i32, y: i32, z: i32, lines: [4][]const u8) !*Packet130UpdateSign {
    var copies: [4]?[]const u8 = @splat(null);
    errdefer for (copies) |line| if (line) |text| gpa.free(text);
    for (&copies, lines) |*copy, line| copy.* = try gpa.dupe(u8, line);
    const self = try Packet.create(Packet130UpdateSign, gpa, .{ .x_position = x, .y_position = y, .z_position = z, .sign_lines = copies });
    self.base.is_chunk_data_packet = true;
    return self;
}

pub fn deinit(self: *Packet130UpdateSign, gpa: std.mem.Allocator) void {
    if (self.sign_lines) |lines| for (lines) |line| if (line) |text| gpa.free(text);
}

/// java: Packet130UpdateSign.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet130UpdateSign, r: *std.Io.Reader) !void {
    self.x_position = try r.takeInt(i32, .big);
    self.y_position = try r.takeInt(i16, .big);
    self.z_position = try r.takeInt(i32, .big);
    const gpa = self.base.gpa;
    self.deinit(gpa);
    self.sign_lines = @splat(null);

    for (&self.sign_lines.?) |*line| line.* = try Packet.readString(gpa, r, 15);
}

/// java: Packet130UpdateSign.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet130UpdateSign, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.x_position, .big);
    try Packet.stream.writeShort(w, self.y_position);
    try w.writeInt(i32, self.z_position, .big);
    const lines = self.sign_lines orelse return error.NullPointer;

    for (lines) |line| try Packet.writeString(line orelse return error.NullPointer, w);
}

/// java: Packet130UpdateSign.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet130UpdateSign, handler: NetHandler) void {
    handler.handleSignUpdate(self);
}

/// java: Packet130UpdateSign.getPacketSize()I
pub fn getPacketSize(self: *Packet130UpdateSign) i32 {
    var size: i32 = 0;

    for (self.sign_lines.?) |line| size +%= java.string.length(line.?);

    return size;
}
