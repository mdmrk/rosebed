const Packet = @import("Packet.zig");

const Packet131MapData = @This();

pub const Base = Packet;

base: Packet = undefined,
map_id: i16 = 0,
damage: i16 = 0,
data: []const u8 = "",

pub fn init(_: i16, _: i16, _: []const u8) *Packet131MapData {
    @panic("TODO(port: packets-3)");
}
