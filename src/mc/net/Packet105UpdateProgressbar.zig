const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet105UpdateProgressbar = @This();

pub const Base = Packet;
pub const packet_id: i32 = 105;

base: Packet = undefined,
window_id: i32 = 0,
progress_bar: i32 = 0,
progress_bar_value: i32 = 0,

/// java: Packet105UpdateProgressbar.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet105UpdateProgressbar {
    return Packet.create(Packet105UpdateProgressbar, gpa, .{});
}

/// java: Packet105UpdateProgressbar.<init>(III)V (server only)
pub fn initProgress(gpa: std.mem.Allocator, window_id: i32, progress_bar: i32, value: i32) !*Packet105UpdateProgressbar {
    return Packet.create(Packet105UpdateProgressbar, gpa, .{ .window_id = window_id, .progress_bar = progress_bar, .progress_bar_value = value });
}

/// java: Packet105UpdateProgressbar.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet105UpdateProgressbar, r: *std.Io.Reader) !void {
    self.window_id = try r.takeInt(i8, .big);
    self.progress_bar = try r.takeInt(i16, .big);
    self.progress_bar_value = try r.takeInt(i16, .big);
}

/// java: Packet105UpdateProgressbar.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet105UpdateProgressbar, w: *std.Io.Writer) !void {
    try Packet.stream.write(w, self.window_id);
    try Packet.stream.writeShort(w, self.progress_bar);
    try Packet.stream.writeShort(w, self.progress_bar_value);
}

/// java: Packet105UpdateProgressbar.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet105UpdateProgressbar, handler: NetHandler) void {
    handler.handleUpdateProgressbar(self);
}

/// java: Packet105UpdateProgressbar.getPacketSize()I
pub fn getPacketSize(_: *Packet105UpdateProgressbar) i32 {
    return 5;
}
