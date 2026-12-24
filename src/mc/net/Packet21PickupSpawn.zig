const std = @import("std");

const java = @import("java");

const EntityItem = @import("../entity/EntityItem.zig");
const MathHelper = @import("../util/MathHelper.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet21PickupSpawn = @This();

pub const Base = Packet;
pub const packet_id: i32 = 21;

base: Packet = undefined,
entity_id: i32 = 0,
x_position: i32 = 0,
y_position: i32 = 0,
z_position: i32 = 0,
rotation: i8 = 0,
pitch: i8 = 0,
roll: i8 = 0,
item_id: i32 = 0,
count: i32 = 0,
item_damage: i32 = 0,

/// java: Packet21PickupSpawn.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet21PickupSpawn {
    return Packet.create(Packet21PickupSpawn, gpa, .{});
}

/// java: Packet21PickupSpawn.<init>(LEntityItem;)V
pub fn initItem(gpa: std.mem.Allocator, item: *const EntityItem) !*Packet21PickupSpawn {
    const entity = &item.base;
    var value: Packet21PickupSpawn = .{ .entity_id = entity.entity_id };
    value.item_id = item.item.item_id;
    value.count = item.item.stack_size;
    value.item_damage = item.item.getItemDamage();
    value.x_position = MathHelper.floorDouble(entity.pos_x * 32.0);
    value.y_position = MathHelper.floorDouble(entity.pos_y * 32.0);
    value.z_position = MathHelper.floorDouble(entity.pos_z * 32.0);
    value.rotation = java.int.i2b(java.int.d2i(entity.motion_x * 128.0));
    value.pitch = java.int.i2b(java.int.d2i(entity.motion_y * 128.0));
    value.roll = java.int.i2b(java.int.d2i(entity.motion_z * 128.0));
    return Packet.create(Packet21PickupSpawn, gpa, value);
}

/// java: Packet21PickupSpawn.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet21PickupSpawn, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
    self.item_id = try r.takeInt(i16, .big);
    self.count = try r.takeInt(i8, .big);
    self.item_damage = try r.takeInt(i16, .big);
    self.x_position = try r.takeInt(i32, .big);
    self.y_position = try r.takeInt(i32, .big);
    self.z_position = try r.takeInt(i32, .big);
    self.rotation = try r.takeInt(i8, .big);
    self.pitch = try r.takeInt(i8, .big);
    self.roll = try r.takeInt(i8, .big);
}

/// java: Packet21PickupSpawn.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet21PickupSpawn, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
    try Packet.stream.writeShort(w, self.item_id);
    try Packet.stream.write(w, self.count);
    try Packet.stream.writeShort(w, self.item_damage);
    try w.writeInt(i32, self.x_position, .big);
    try w.writeInt(i32, self.y_position, .big);
    try w.writeInt(i32, self.z_position, .big);
    try w.writeInt(i8, self.rotation, .big);
    try w.writeInt(i8, self.pitch, .big);
    try w.writeInt(i8, self.roll, .big);
}

/// java: Packet21PickupSpawn.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet21PickupSpawn, handler: NetHandler) void {
    handler.handlePickupSpawn(self);
}

/// java: Packet21PickupSpawn.getPacketSize()I
pub fn getPacketSize(_: *Packet21PickupSpawn) i32 {
    return 24;
}
