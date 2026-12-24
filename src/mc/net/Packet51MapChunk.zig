const std = @import("std");

const java = @import("java");

const World = @import("../world/World.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const flate = std.compress.flate;

const Packet51MapChunk = @This();

pub const Base = Packet;
pub const packet_id: i32 = 51;

base: Packet = undefined,
x_position: i32 = 0,
y_position: i32 = 0,
z_position: i32 = 0,
x_size: i32 = 0,
y_size: i32 = 0,
z_size: i32 = 0,
chunk: ?[]i8 = null,
chunk_size: i32 = 0,

/// java: Packet51MapChunk.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet51MapChunk {
    const self = try Packet.create(Packet51MapChunk, gpa, .{});
    self.base.is_chunk_data_packet = true;
    return self;
}

/// java: Packet51MapChunk.<init>(IIIIIILWorld;)V (server only)
pub fn initRegion(gpa: std.mem.Allocator, x: i32, y: i32, z: i32, x_size: i32, y_size: i32, z_size: i32, world: *World) !*Packet51MapChunk {
    var value: Packet51MapChunk = .{ .x_position = x, .y_position = y, .z_position = z, .x_size = x_size, .y_size = y_size, .z_size = z_size };
    const data = try world.getChunkData(gpa, x, y, z, x_size, y_size, z_size);
    defer gpa.free(data);
    var compressed: std.Io.Writer.Allocating = try .initCapacity(gpa, 4096);
    defer compressed.deinit();
    try deflate(gpa, @ptrCast(data), &compressed.writer);
    const chunk = try gpa.alloc(i8, @intCast(java.int.idiv(x_size *% y_size *% z_size *% 5, 2)));
    errdefer gpa.free(chunk);
    @memset(chunk, 0);
    // Deflater.deflate is called once: what does not fit is lost.
    const bytes = compressed.written();
    const len = @min(bytes.len, chunk.len);
    @memcpy(chunk[0..len], @as([]const i8, @ptrCast(bytes[0..len])));
    value.chunk = chunk;
    value.chunk_size = @intCast(len);
    const self = try Packet.create(Packet51MapChunk, gpa, value);
    self.base.is_chunk_data_packet = true;
    return self;
}

fn deflate(gpa: std.mem.Allocator, data: []const u8, w: *std.Io.Writer) !void {
    const window = try gpa.alloc(u8, flate.max_window_len);
    defer gpa.free(window);
    const compress = try gpa.create(flate.Compress);
    defer gpa.destroy(compress);
    compress.* = try flate.Compress.init(w, window, .zlib, .default);
    try compress.writer.writeAll(data);
    try compress.finish();
}

pub fn deinit(self: *Packet51MapChunk, gpa: std.mem.Allocator) void {
    if (self.chunk) |chunk| gpa.free(chunk);
}

/// java: Packet51MapChunk.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet51MapChunk, r: *std.Io.Reader) !void {
    self.x_position = try r.takeInt(i32, .big);
    self.y_position = try r.takeInt(i16, .big);
    self.z_position = try r.takeInt(i32, .big);
    self.x_size = try Packet.stream.read(r) + 1;
    self.y_size = try Packet.stream.read(r) + 1;
    self.z_size = try Packet.stream.read(r) + 1;
    self.chunk_size = try r.takeInt(i32, .big);
    if (self.chunk_size < 0) return error.NegativeArraySize;
    const gpa = self.base.gpa;
    const compressed = try gpa.alloc(u8, @intCast(self.chunk_size));
    defer gpa.free(compressed);
    try r.readSliceAll(compressed);
    const chunk = try gpa.alloc(i8, @intCast(java.int.idiv(self.x_size *% self.y_size *% self.z_size *% 5, 2)));
    @memset(chunk, 0);
    if (self.chunk) |old| gpa.free(old);
    self.chunk = chunk;
    // DataFormatException, which Java rethrows as an IOException.
    _ = try java.Inflater.inflate(compressed, @ptrCast(chunk));
}

/// java: Packet51MapChunk.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet51MapChunk, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.x_position, .big);
    try Packet.stream.writeShort(w, self.y_position);
    try w.writeInt(i32, self.z_position, .big);
    try Packet.stream.write(w, self.x_size -% 1);
    try Packet.stream.write(w, self.y_size -% 1);
    try Packet.stream.write(w, self.z_size -% 1);
    try w.writeInt(i32, self.chunk_size, .big);
    const chunk = self.chunk orelse return error.NullPointer;
    // A received packet holds the inflated bytes: Java writes the first chunkSize of those.
    if (self.chunk_size < 0 or self.chunk_size > chunk.len) return error.IndexOutOfBounds;
    try w.writeAll(@ptrCast(chunk[0..@intCast(self.chunk_size)]));
}

/// java: Packet51MapChunk.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet51MapChunk, handler: NetHandler) void {
    handler.handleMapChunk(self);
}

/// java: Packet51MapChunk.getPacketSize()I
pub fn getPacketSize(self: *Packet51MapChunk) i32 {
    return 17 +% self.chunk_size;
}
