const std = @import("std");

const java = @import("java");

const Entity = @import("../entity/Entity.zig");
const MathHelper = @import("../util/MathHelper.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet23VehicleSpawn = @This();

pub const Base = Packet;
pub const packet_id: i32 = 23;

base: Packet = undefined,
entity_id: i32 = 0,
x_position: i32 = 0,
y_position: i32 = 0,
z_position: i32 = 0,
field_28047_e: i32 = 0, // server name: field_28044_e
field_28046_f: i32 = 0, // server name: field_28043_f
field_28045_g: i32 = 0, // server name: field_28042_g
type: i32 = 0,
field_28044_i: i32 = 0, // server name: field_28041_i

/// java: Packet23VehicleSpawn.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet23VehicleSpawn {
    return Packet.create(Packet23VehicleSpawn, gpa, .{});
}

/// java: Packet23VehicleSpawn.<init>(LEntity;I)V
pub fn initVehicle(gpa: std.mem.Allocator, entity: *const Entity, vehicle: i32) !*Packet23VehicleSpawn {
    return initThrown(gpa, entity, vehicle, 0);
}

/// java: Packet23VehicleSpawn.<init>(LEntity;II)V
pub fn initThrown(gpa: std.mem.Allocator, entity: *const Entity, vehicle: i32, thrower: i32) !*Packet23VehicleSpawn {
    var value: Packet23VehicleSpawn = .{ .entity_id = entity.entity_id };
    value.x_position = MathHelper.floorDouble(entity.pos_x * 32.0);
    value.y_position = MathHelper.floorDouble(entity.pos_y * 32.0);
    value.z_position = MathHelper.floorDouble(entity.pos_z * 32.0);
    value.type = vehicle;
    value.field_28044_i = thrower;
    if (thrower > 0) {
        var x = entity.motion_x;
        var y = entity.motion_y;
        var z = entity.motion_z;
        const limit: f64 = 3.9;
        if (x < -limit) x = -limit;
        if (y < -limit) y = -limit;
        if (z < -limit) z = -limit;
        if (x > limit) x = limit;
        if (y > limit) y = limit;
        if (z > limit) z = limit;
        value.field_28047_e = java.int.d2i(x * 8000.0);
        value.field_28046_f = java.int.d2i(y * 8000.0);
        value.field_28045_g = java.int.d2i(z * 8000.0);
    }
    return Packet.create(Packet23VehicleSpawn, gpa, value);
}

/// java: Packet23VehicleSpawn.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet23VehicleSpawn, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
    self.type = try r.takeInt(i8, .big);
    self.x_position = try r.takeInt(i32, .big);
    self.y_position = try r.takeInt(i32, .big);
    self.z_position = try r.takeInt(i32, .big);
    self.field_28044_i = try r.takeInt(i32, .big);
    if (self.field_28044_i > 0) {
        self.field_28047_e = try r.takeInt(i16, .big);
        self.field_28046_f = try r.takeInt(i16, .big);
        self.field_28045_g = try r.takeInt(i16, .big);
    }
}

/// java: Packet23VehicleSpawn.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet23VehicleSpawn, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
    try Packet.stream.write(w, self.type);
    try w.writeInt(i32, self.x_position, .big);
    try w.writeInt(i32, self.y_position, .big);
    try w.writeInt(i32, self.z_position, .big);
    try w.writeInt(i32, self.field_28044_i, .big);
    if (self.field_28044_i > 0) {
        try Packet.stream.writeShort(w, self.field_28047_e);
        try Packet.stream.writeShort(w, self.field_28046_f);
        try Packet.stream.writeShort(w, self.field_28045_g);
    }
}

/// java: Packet23VehicleSpawn.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet23VehicleSpawn, handler: NetHandler) void {
    handler.handleVehicleSpawn(self);
}

/// java: Packet23VehicleSpawn.getPacketSize()I
pub fn getPacketSize(self: *Packet23VehicleSpawn) i32 {
    // Java parses this as (21 + field) > 0 ? 6 : 0.
    return if (21 +% self.field_28044_i > 0) 6 else 0;
}
