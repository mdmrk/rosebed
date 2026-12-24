const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet70Bed = @This();

pub const Base = Packet;
pub const packet_id: i32 = 70;

/// java: Packet70Bed.<clinit>()V
pub const field_25020_a = [3]?[]const u8{ "tile.bed.notValid", null, null };

base: Packet = undefined,
field_25019_b: i32 = 0,

/// java: Packet70Bed.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet70Bed {
    return Packet.create(Packet70Bed, gpa, .{});
}

/// java: Packet70Bed.<init>(I)V (server only)
pub fn initReason(gpa: std.mem.Allocator, reason: i32) !*Packet70Bed {
    return Packet.create(Packet70Bed, gpa, .{ .field_25019_b = reason });
}

/// java: Packet70Bed.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet70Bed, r: *std.Io.Reader) !void {
    self.field_25019_b = try r.takeInt(i8, .big);
}

/// java: Packet70Bed.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet70Bed, w: *std.Io.Writer) !void {
    try Packet.stream.write(w, self.field_25019_b);
}

/// java: Packet70Bed.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet70Bed, handler: NetHandler) void {
    handler.handleBed(self);
}

/// java: Packet70Bed.getPacketSize()I
pub fn getPacketSize(_: *Packet70Bed) i32 {
    return 1;
}
