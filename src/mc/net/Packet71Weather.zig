const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityLightningBolt = @import("../entity/EntityLightningBolt.zig");
const MathHelper = @import("../util/MathHelper.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet71Weather = @This();

pub const Base = Packet;
pub const packet_id: i32 = 71;

base: Packet = undefined,
field_27054_a: i32 = 0,
field_27053_b: i32 = 0,
field_27057_c: i32 = 0,
field_27056_d: i32 = 0,
field_27055_e: i32 = 0,

/// java: Packet71Weather.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet71Weather {
    return Packet.create(Packet71Weather, gpa, .{});
}

/// java: Packet71Weather.<init>(LEntity;)V
pub fn initEntity(gpa: std.mem.Allocator, entity: *Entity) !*Packet71Weather {
    var value: Packet71Weather = .{ .field_27054_a = entity.entity_id };
    value.field_27053_b = MathHelper.floorDouble(entity.pos_x * 32.0);
    value.field_27057_c = MathHelper.floorDouble(entity.pos_y * 32.0);
    value.field_27056_d = MathHelper.floorDouble(entity.pos_z * 32.0);
    if (oop.instanceOf(EntityLightningBolt, entity)) {
        value.field_27055_e = 1;
    }
    return Packet.create(Packet71Weather, gpa, value);
}

/// java: Packet71Weather.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet71Weather, r: *std.Io.Reader) !void {
    self.field_27054_a = try r.takeInt(i32, .big);
    self.field_27055_e = try r.takeInt(i8, .big);
    self.field_27053_b = try r.takeInt(i32, .big);
    self.field_27057_c = try r.takeInt(i32, .big);
    self.field_27056_d = try r.takeInt(i32, .big);
}

/// java: Packet71Weather.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet71Weather, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.field_27054_a, .big);
    try Packet.stream.write(w, self.field_27055_e);
    try w.writeInt(i32, self.field_27053_b, .big);
    try w.writeInt(i32, self.field_27057_c, .big);
    try w.writeInt(i32, self.field_27056_d, .big);
}

/// java: Packet71Weather.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet71Weather, handler: NetHandler) void {
    handler.handleWeather(self);
}

/// java: Packet71Weather.getPacketSize()I
pub fn getPacketSize(_: *Packet71Weather) i32 {
    return 17;
}
