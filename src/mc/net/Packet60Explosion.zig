const std = @import("std");

const java = @import("java");

const ChunkPosition = @import("../util/ChunkPosition.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet60Explosion = @This();

pub const Base = Packet;
pub const packet_id: i32 = 60;
pub const Positions = java.HashSet(ChunkPosition, ChunkPosition);

base: Packet = undefined,
explosion_x: f64 = 0,
explosion_y: f64 = 0,
explosion_z: f64 = 0,
explosion_size: f32 = 0,
destroyed_block_positions: ?Positions = null,

/// java: Packet60Explosion.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet60Explosion {
    return Packet.create(Packet60Explosion, gpa, .{});
}

/// java: Packet60Explosion.<init>(DDDFLjava/util/Set;)V (server only)
pub fn initExplosion(gpa: std.mem.Allocator, x: f64, y: f64, z: f64, size: f32, positions: *Positions) !*Packet60Explosion {
    // `new HashSet(collection)` sizes its table for the collection, which decides the order.
    const capacity = java.int.f2i(@as(f32, @floatFromInt(positions.count())) / 0.75) +% 1;
    var copy: Positions = .{ .map = .initCapacity(@intCast(@max(capacity, 16))) };
    errdefer copy.deinit(gpa);
    var it = positions.iterator();
    while (it.next()) |node| _ = try copy.add(gpa, node.key);
    return Packet.create(Packet60Explosion, gpa, .{
        .explosion_x = x,
        .explosion_y = y,
        .explosion_z = z,
        .explosion_size = size,
        .destroyed_block_positions = copy,
    });
}

pub fn deinit(self: *Packet60Explosion, gpa: std.mem.Allocator) void {
    if (self.destroyed_block_positions) |*set| set.deinit(gpa);
}

/// java: Packet60Explosion.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet60Explosion, r: *std.Io.Reader) !void {
    self.explosion_x = try Packet.stream.readDouble(r);
    self.explosion_y = try Packet.stream.readDouble(r);
    self.explosion_z = try Packet.stream.readDouble(r);
    self.explosion_size = try Packet.stream.readFloat(r);
    const count = try r.takeInt(i32, .big);
    const gpa = self.base.gpa;
    if (self.destroyed_block_positions) |*old| old.deinit(gpa);
    self.destroyed_block_positions = .empty;
    const x = java.int.d2i(self.explosion_x);
    const y = java.int.d2i(self.explosion_y);
    const z = java.int.d2i(self.explosion_z);

    var i: i32 = 0;
    while (i < count) : (i += 1) {
        const px = @as(i32, try r.takeInt(i8, .big)) +% x;
        const py = @as(i32, try r.takeInt(i8, .big)) +% y;
        const pz = @as(i32, try r.takeInt(i8, .big)) +% z;
        _ = try self.destroyed_block_positions.?.add(gpa, .init(px, py, pz));
    }
}

/// java: Packet60Explosion.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet60Explosion, w: *std.Io.Writer) !void {
    try Packet.stream.writeDouble(w, self.explosion_x);
    try Packet.stream.writeDouble(w, self.explosion_y);
    try Packet.stream.writeDouble(w, self.explosion_z);
    try Packet.stream.writeFloat(w, self.explosion_size);
    const set = if (self.destroyed_block_positions) |*set| set else return error.NullPointer;
    try w.writeInt(i32, @intCast(set.count()), .big);
    const x = java.int.d2i(self.explosion_x);
    const y = java.int.d2i(self.explosion_y);
    const z = java.int.d2i(self.explosion_z);
    var it = set.iterator();
    while (it.next()) |node| {
        try Packet.stream.write(w, node.key.x -% x);
        try Packet.stream.write(w, node.key.y -% y);
        try Packet.stream.write(w, node.key.z -% z);
    }
}

/// java: Packet60Explosion.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet60Explosion, handler: NetHandler) void {
    handler.handleExplosion(self);
}

/// java: Packet60Explosion.getPacketSize()I
pub fn getPacketSize(self: *Packet60Explosion) i32 {
    // Java throws without a set.
    const set = self.destroyed_block_positions orelse return -1;
    return 32 +% @as(i32, @intCast(set.count())) *% 3;
}
