const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Chunk = @import("../world/Chunk.zig");
const World = @import("../world/World.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet52MultiBlockChange = @This();

pub const Base = Packet;
pub const packet_id: i32 = 52;

base: Packet = undefined,
x_position: i32 = 0,
z_position: i32 = 0,
coordinate_array: ?[]i16 = null,
type_array: ?[]i8 = null,
metadata_array: ?[]i8 = null,
size: i32 = 0,

/// java: Packet52MultiBlockChange.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet52MultiBlockChange {
    const self = try Packet.create(Packet52MultiBlockChange, gpa, .{});
    self.base.is_chunk_data_packet = true;
    return self;
}

/// java: Packet52MultiBlockChange.<init>(II[SILWorld;)V (server only)
pub fn initChanges(gpa: std.mem.Allocator, x: i32, z: i32, coordinates: []const i16, count: i32, world: *World) !*Packet52MultiBlockChange {
    var value: Packet52MultiBlockChange = .{ .x_position = x, .z_position = z, .size = count };
    errdefer value.deinit(gpa);
    try value.allocate(gpa);
    const chunk = world.getChunkFromChunkCoords(x, z);
    for (0..@intCast(count)) |i| {
        const coordinate: i32 = coordinates[i];
        const cx = (coordinate >> 12) & 15;
        const cz = (coordinate >> 8) & 15;
        const cy = coordinate & 255;
        value.coordinate_array.?[i] = coordinates[i];
        value.type_array.?[i] = java.int.i2b(oop.virtual(Chunk, "getBlockID", chunk, .{ cx, cy, cz }));
        value.metadata_array.?[i] = java.int.i2b(oop.virtual(Chunk, "getBlockMetadata", chunk, .{ cx, cy, cz }));
    }
    const self = try Packet.create(Packet52MultiBlockChange, gpa, value);
    self.base.is_chunk_data_packet = true;
    return self;
}

// The three arrays, of `size` zeros each.
fn allocate(self: *Packet52MultiBlockChange, gpa: std.mem.Allocator) !void {
    const len: usize = @intCast(self.size);
    const coordinates = try gpa.alloc(i16, len);
    errdefer gpa.free(coordinates);
    const types = try gpa.alloc(i8, len);
    errdefer gpa.free(types);
    const metadata = try gpa.alloc(i8, len);
    @memset(coordinates, 0);
    @memset(types, 0);
    @memset(metadata, 0);
    self.deinit(gpa);
    self.coordinate_array = coordinates;
    self.type_array = types;
    self.metadata_array = metadata;
}

pub fn deinit(self: *Packet52MultiBlockChange, gpa: std.mem.Allocator) void {
    if (self.coordinate_array) |a| gpa.free(a);
    if (self.type_array) |a| gpa.free(a);
    if (self.metadata_array) |a| gpa.free(a);
}

/// java: Packet52MultiBlockChange.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet52MultiBlockChange, r: *std.Io.Reader) !void {
    self.x_position = try r.takeInt(i32, .big);
    self.z_position = try r.takeInt(i32, .big);
    self.size = @as(i32, try r.takeInt(i16, .big)) & 0xffff;
    try self.allocate(self.base.gpa);
    for (self.coordinate_array.?) |*coordinate| coordinate.* = try r.takeInt(i16, .big);
    try r.readSliceAll(@ptrCast(self.type_array.?));
    try r.readSliceAll(@ptrCast(self.metadata_array.?));
}

/// java: Packet52MultiBlockChange.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet52MultiBlockChange, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.x_position, .big);
    try w.writeInt(i32, self.z_position, .big);
    try Packet.stream.writeShort(w, self.size);
    var i: usize = 0;
    while (i < self.size) : (i += 1) {
        try w.writeInt(i16, (self.coordinate_array orelse return error.NullPointer)[i], .big);
    }
    try w.writeAll(@ptrCast(self.type_array orelse return error.NullPointer));
    try w.writeAll(@ptrCast(self.metadata_array orelse return error.NullPointer));
}

/// java: Packet52MultiBlockChange.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet52MultiBlockChange, handler: NetHandler) void {
    handler.handleMultiBlockChange(self);
}

/// java: Packet52MultiBlockChange.getPacketSize()I
pub fn getPacketSize(self: *Packet52MultiBlockChange) i32 {
    return 10 +% self.size *% 4;
}
