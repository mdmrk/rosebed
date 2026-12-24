const std = @import("std");

const World = @import("../world/World.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet53BlockChange = @This();

pub const Base = Packet;
pub const packet_id: i32 = 53;

base: Packet = undefined,
x_position: i32 = 0,
y_position: i32 = 0,
z_position: i32 = 0,
type: i32 = 0,
metadata: i32 = 0,

/// java: Packet53BlockChange.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet53BlockChange {
    const self = try Packet.create(Packet53BlockChange, gpa, .{});
    self.base.is_chunk_data_packet = true;
    return self;
}

/// java: Packet53BlockChange.<init>(IIILWorld;)V (server only)
pub fn initBlock(gpa: std.mem.Allocator, x: i32, y: i32, z: i32, world: *World) !*Packet53BlockChange {
    var value: Packet53BlockChange = .{ .x_position = x, .y_position = y, .z_position = z };
    value.type = world.getBlockId(x, y, z);
    value.metadata = world.getBlockMetadata(x, y, z);
    const self = try Packet.create(Packet53BlockChange, gpa, value);
    self.base.is_chunk_data_packet = true;
    return self;
}

/// java: Packet53BlockChange.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet53BlockChange, r: *std.Io.Reader) !void {
    self.x_position = try r.takeInt(i32, .big);
    self.y_position = try Packet.stream.read(r);
    self.z_position = try r.takeInt(i32, .big);
    self.type = try Packet.stream.read(r);
    self.metadata = try Packet.stream.read(r);
}

/// java: Packet53BlockChange.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet53BlockChange, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.x_position, .big);
    try Packet.stream.write(w, self.y_position);
    try w.writeInt(i32, self.z_position, .big);
    try Packet.stream.write(w, self.type);
    try Packet.stream.write(w, self.metadata);
}

/// java: Packet53BlockChange.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet53BlockChange, handler: NetHandler) void {
    handler.handleBlockChange(self);
}

/// java: Packet53BlockChange.getPacketSize()I
pub fn getPacketSize(_: *Packet53BlockChange) i32 {
    return 11;
}
