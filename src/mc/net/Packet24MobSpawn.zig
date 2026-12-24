const std = @import("std");

const java = @import("java");

const EntityList = @import("../entity/EntityList.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const DataWatcher = @import("../util/DataWatcher.zig");
const MathHelper = @import("../util/MathHelper.zig");
const WatchableObject = @import("../util/WatchableObject.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet24MobSpawn = @This();

pub const Base = Packet;
pub const packet_id: i32 = 24;

base: Packet = undefined,
entity_id: i32 = 0,
type: i8 = 0,
x_position: i32 = 0,
y_position: i32 = 0,
z_position: i32 = 0,
yaw: i8 = 0,
pitch: i8 = 0,
// Java keeps the live DataWatcher, which may outlive the mob: these are its bytes at construction.
meta_data: ?[]u8 = null,
received_metadata: ?DataWatcher.List = null,

/// java: Packet24MobSpawn.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet24MobSpawn {
    return Packet.create(Packet24MobSpawn, gpa, .{});
}

/// java: Packet24MobSpawn.<init>(LEntityLiving;)V
pub fn initMob(gpa: std.mem.Allocator, mob: *EntityLiving) !*Packet24MobSpawn {
    const entity = &mob.base;
    var value: Packet24MobSpawn = .{ .entity_id = entity.entity_id };
    value.type = java.int.i2b(EntityList.getEntityID(entity));
    value.x_position = MathHelper.floorDouble(entity.pos_x * 32.0);
    value.y_position = MathHelper.floorDouble(entity.pos_y * 32.0);
    value.z_position = MathHelper.floorDouble(entity.pos_z * 32.0);
    value.yaw = java.int.i2b(java.int.f2i(entity.rotation_yaw * 256.0 / 360.0));
    value.pitch = java.int.i2b(java.int.f2i(entity.rotation_pitch * 256.0 / 360.0));
    var bytes: std.Io.Writer.Allocating = .init(gpa);
    defer bytes.deinit();
    try entity.getDataWatcher().writeWatchableObjects(&bytes.writer);
    const meta_data = try bytes.toOwnedSlice();
    errdefer gpa.free(meta_data);
    value.meta_data = meta_data;
    return Packet.create(Packet24MobSpawn, gpa, value);
}

pub fn deinit(self: *Packet24MobSpawn, gpa: std.mem.Allocator) void {
    if (self.meta_data) |bytes| gpa.free(bytes);
    if (self.received_metadata) |*list| DataWatcher.deinitList(gpa, list);
}

/// java: Packet24MobSpawn.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet24MobSpawn, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
    self.type = try r.takeInt(i8, .big);
    self.x_position = try r.takeInt(i32, .big);
    self.y_position = try r.takeInt(i32, .big);
    self.z_position = try r.takeInt(i32, .big);
    self.yaw = try r.takeInt(i8, .big);
    self.pitch = try r.takeInt(i8, .big);
    const gpa = self.base.gpa;
    const list = try DataWatcher.readWatchableObjects(gpa, r);
    if (self.received_metadata) |*old| DataWatcher.deinitList(gpa, old);
    self.received_metadata = list;
}

/// java: Packet24MobSpawn.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet24MobSpawn, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
    try w.writeInt(i8, self.type, .big);
    try w.writeInt(i32, self.x_position, .big);
    try w.writeInt(i32, self.y_position, .big);
    try w.writeInt(i32, self.z_position, .big);
    try w.writeInt(i8, self.yaw, .big);
    try w.writeInt(i8, self.pitch, .big);
    // A received packet has no watcher: Java throws here.
    try w.writeAll(self.meta_data orelse return error.NullPointer);
}

/// java: Packet24MobSpawn.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet24MobSpawn, handler: NetHandler) void {
    handler.handleMobSpawn(self);
}

/// java: Packet24MobSpawn.getPacketSize()I
pub fn getPacketSize(_: *Packet24MobSpawn) i32 {
    return 20;
}

/// java: Packet24MobSpawn.getMetadata()Ljava/util/List;
pub fn getMetadata(self: *const Packet24MobSpawn) ?[]const ?WatchableObject {
    return if (self.received_metadata) |list| list.items else null;
}
