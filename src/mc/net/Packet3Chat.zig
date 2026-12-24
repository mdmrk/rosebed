const std = @import("std");

const java = @import("java");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet3Chat = @This();

pub const Base = Packet;
pub const packet_id: i32 = 3;

base: Packet = undefined,
message: ?[]const u8 = null,

/// java: Packet3Chat.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet3Chat {
    return Packet.create(Packet3Chat, gpa, .{});
}

/// java: Packet3Chat.<init>(Ljava/lang/String;)V
pub fn initMessage(gpa: std.mem.Allocator, message: []const u8) !*Packet3Chat {
    const text = if (java.string.length(message) > 119) try substring(gpa, message, 119) else try gpa.dupe(u8, message);
    errdefer gpa.free(text);
    return Packet.create(Packet3Chat, gpa, .{ .message = text });
}

// String.substring(0, end) counts UTF-16 units, so it can leave half of a surrogate pair.
fn substring(gpa: std.mem.Allocator, text: []const u8, end: usize) ![]u8 {
    var it: java.string.Utf16Iterator = .{ .bytes = text };
    for (0..end) |_| _ = it.next();
    if (it.pending_low == null) return gpa.dupe(u8, text[0..it.i]);
    // The cut falls inside a 4-byte sequence: keep its high surrogate as WTF-8.
    const whole = it.i - 4;
    const cp = std.unicode.wtf8Decode(text[whole..it.i]) catch unreachable;
    var high: [3]u8 = undefined;
    _ = std.unicode.wtf8Encode(@intCast(0xD800 + ((cp - 0x10000) >> 10)), &high) catch unreachable;
    return std.mem.concat(gpa, u8, &.{ text[0..whole], &high });
}

pub fn deinit(self: *Packet3Chat, gpa: std.mem.Allocator) void {
    if (self.message) |text| gpa.free(text);
}

/// java: Packet3Chat.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet3Chat, r: *std.Io.Reader) !void {
    const gpa = self.base.gpa;
    const text = try Packet.readString(gpa, r, 119);
    if (self.message) |old| gpa.free(old);
    self.message = text;
}

/// java: Packet3Chat.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet3Chat, w: *std.Io.Writer) !void {
    try Packet.writeString(self.message.?, w);
}

/// java: Packet3Chat.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet3Chat, handler: NetHandler) void {
    handler.handleChat(self);
}

/// java: Packet3Chat.getPacketSize()I
pub fn getPacketSize(self: *Packet3Chat) i32 {
    return java.string.length(self.message.?);
}
