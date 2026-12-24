const std = @import("std");

const java = @import("java");

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const MathHelper = @import("../util/MathHelper.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet20NamedEntitySpawn = @This();

pub const Base = Packet;
pub const packet_id: i32 = 20;

base: Packet = undefined,
entity_id: i32 = 0,
name: ?[]const u8 = null,
x_position: i32 = 0,
y_position: i32 = 0,
z_position: i32 = 0,
rotation: i8 = 0,
pitch: i8 = 0,
current_item: i32 = 0,

/// java: Packet20NamedEntitySpawn.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet20NamedEntitySpawn {
    return Packet.create(Packet20NamedEntitySpawn, gpa, .{});
}

/// java: Packet20NamedEntitySpawn.<init>(LEntityPlayer;)V
pub fn initPlayer(gpa: std.mem.Allocator, player: *const EntityPlayer) !*Packet20NamedEntitySpawn {
    const entity = &player.base.base;
    var value: Packet20NamedEntitySpawn = .{ .entity_id = entity.entity_id };
    value.x_position = MathHelper.floorDouble(entity.pos_x * 32.0);
    value.y_position = MathHelper.floorDouble(entity.pos_y * 32.0);
    value.z_position = MathHelper.floorDouble(entity.pos_z * 32.0);
    value.rotation = java.int.i2b(java.int.f2i(entity.rotation_yaw * 256.0 / 360.0));
    value.pitch = java.int.i2b(java.int.f2i(entity.rotation_pitch * 256.0 / 360.0));
    value.current_item = if (player.inventory.getCurrentItem()) |stack| stack.item_id else 0;
    const name = try gpa.dupe(u8, player.username);
    errdefer gpa.free(name);
    value.name = name;
    return Packet.create(Packet20NamedEntitySpawn, gpa, value);
}

pub fn deinit(self: *Packet20NamedEntitySpawn, gpa: std.mem.Allocator) void {
    if (self.name) |name| gpa.free(name);
}

/// java: Packet20NamedEntitySpawn.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet20NamedEntitySpawn, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
    const gpa = self.base.gpa;
    const name = try Packet.readString(gpa, r, 16);
    if (self.name) |old| gpa.free(old);
    self.name = name;
    self.x_position = try r.takeInt(i32, .big);
    self.y_position = try r.takeInt(i32, .big);
    self.z_position = try r.takeInt(i32, .big);
    self.rotation = try r.takeInt(i8, .big);
    self.pitch = try r.takeInt(i8, .big);
    self.current_item = try r.takeInt(i16, .big);
}

/// java: Packet20NamedEntitySpawn.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet20NamedEntitySpawn, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
    try Packet.writeString(self.name.?, w);
    try w.writeInt(i32, self.x_position, .big);
    try w.writeInt(i32, self.y_position, .big);
    try w.writeInt(i32, self.z_position, .big);
    try w.writeInt(i8, self.rotation, .big);
    try w.writeInt(i8, self.pitch, .big);
    try Packet.stream.writeShort(w, self.current_item);
}

/// java: Packet20NamedEntitySpawn.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet20NamedEntitySpawn, handler: NetHandler) void {
    handler.handleNamedEntitySpawn(self);
}

/// java: Packet20NamedEntitySpawn.getPacketSize()I
pub fn getPacketSize(_: *Packet20NamedEntitySpawn) i32 {
    return 28;
}
