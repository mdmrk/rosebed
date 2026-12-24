const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet54PlayNoteBlock = @This();

pub const Base = Packet;
pub const packet_id: i32 = 54;

base: Packet = undefined,
x_location: i32 = 0,
y_location: i32 = 0,
z_location: i32 = 0,
instrument_type: i32 = 0,
pitch: i32 = 0,

/// java: Packet54PlayNoteBlock.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet54PlayNoteBlock {
    return Packet.create(Packet54PlayNoteBlock, gpa, .{});
}

/// java: Packet54PlayNoteBlock.<init>(IIIII)V (server only)
pub fn initNote(gpa: std.mem.Allocator, x: i32, y: i32, z: i32, instrument: i32, pitch: i32) !*Packet54PlayNoteBlock {
    return Packet.create(Packet54PlayNoteBlock, gpa, .{ .x_location = x, .y_location = y, .z_location = z, .instrument_type = instrument, .pitch = pitch });
}

/// java: Packet54PlayNoteBlock.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet54PlayNoteBlock, r: *std.Io.Reader) !void {
    self.x_location = try r.takeInt(i32, .big);
    self.y_location = try r.takeInt(i16, .big);
    self.z_location = try r.takeInt(i32, .big);
    self.instrument_type = try Packet.stream.read(r);
    self.pitch = try Packet.stream.read(r);
}

/// java: Packet54PlayNoteBlock.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet54PlayNoteBlock, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.x_location, .big);
    try Packet.stream.writeShort(w, self.y_location);
    try w.writeInt(i32, self.z_location, .big);
    try Packet.stream.write(w, self.instrument_type);
    try Packet.stream.write(w, self.pitch);
}

/// java: Packet54PlayNoteBlock.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet54PlayNoteBlock, handler: NetHandler) void {
    handler.handleNotePlay(self);
}

/// java: Packet54PlayNoteBlock.getPacketSize()I
pub fn getPacketSize(_: *Packet54PlayNoteBlock) i32 {
    return 12;
}
