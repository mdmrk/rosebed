const PacketCounter = @This();

total_packets: i32 = 0,
total_bytes: i64 = 0,

/// java: PacketCounter.<init>()V
pub fn init() PacketCounter {
    return .{};
}

/// java: PacketCounter.addPacket(I)V
pub fn addPacket(self: *PacketCounter, size: i32) void {
    self.total_packets +%= 1;
    self.total_bytes +%= size;
}
