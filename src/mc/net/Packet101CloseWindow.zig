const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet101CloseWindow = @This();

pub const Base = Packet;
pub const packet_id: i32 = 101;

base: Packet = undefined,
window_id: i32 = 0,

/// java: Packet101CloseWindow.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet101CloseWindow {
    return Packet.create(Packet101CloseWindow, gpa, .{});
}

/// java: Packet101CloseWindow.<init>(I)V
pub fn initWindow(gpa: std.mem.Allocator, window_id: i32) !*Packet101CloseWindow {
    return Packet.create(Packet101CloseWindow, gpa, .{ .window_id = window_id });
}

/// java: Packet101CloseWindow.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet101CloseWindow, r: *std.Io.Reader) !void {
    self.window_id = try r.takeInt(i8, .big);
}

/// java: Packet101CloseWindow.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet101CloseWindow, w: *std.Io.Writer) !void {
    try Packet.stream.write(w, self.window_id);
}

/// java: Packet101CloseWindow.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet101CloseWindow, handler: NetHandler) void {
    handler.handleCloseWindow(self);
}

/// java: Packet101CloseWindow.getPacketSize()I
pub fn getPacketSize(_: *Packet101CloseWindow) i32 {
    return 1;
}
