const std = @import("std");

const java = @import("java");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet100OpenWindow = @This();

pub const Base = Packet;
pub const packet_id: i32 = 100;

base: Packet = undefined,
window_id: i32 = 0,
inventory_type: i32 = 0,
window_title: ?[]const u8 = null,
slots_count: i32 = 0,

/// java: Packet100OpenWindow.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet100OpenWindow {
    return Packet.create(Packet100OpenWindow, gpa, .{});
}

/// java: Packet100OpenWindow.<init>(IILjava/lang/String;I)V (server only)
pub fn initWindow(gpa: std.mem.Allocator, window_id: i32, inventory_type: i32, window_title: []const u8, slots_count: i32) !*Packet100OpenWindow {
    const title = try gpa.dupe(u8, window_title);
    errdefer gpa.free(title);
    return Packet.create(Packet100OpenWindow, gpa, .{ .window_id = window_id, .inventory_type = inventory_type, .window_title = title, .slots_count = slots_count });
}

pub fn deinit(self: *Packet100OpenWindow, gpa: std.mem.Allocator) void {
    if (self.window_title) |title| gpa.free(title);
}

/// java: Packet100OpenWindow.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet100OpenWindow, r: *std.Io.Reader) !void {
    self.window_id = try r.takeInt(i8, .big);
    self.inventory_type = try r.takeInt(i8, .big);
    const gpa = self.base.gpa;
    const title = try java.string.readUTF(gpa, r);
    if (self.window_title) |old| gpa.free(old);
    self.window_title = title;
    self.slots_count = try r.takeInt(i8, .big);
}

/// java: Packet100OpenWindow.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet100OpenWindow, w: *std.Io.Writer) !void {
    try Packet.stream.write(w, self.window_id);
    try Packet.stream.write(w, self.inventory_type);
    try java.string.writeUTF(w, self.window_title orelse return error.NullPointer);
    try Packet.stream.write(w, self.slots_count);
}

/// java: Packet100OpenWindow.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet100OpenWindow, handler: NetHandler) void {
    handler.handleOpenWindow(self);
}

/// java: Packet100OpenWindow.getPacketSize()I
pub fn getPacketSize(self: *Packet100OpenWindow) i32 {
    return 3 +% java.string.length(self.window_title.?);
}
