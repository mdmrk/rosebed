const ChunkCoordIntPair = @This();

chunk_x_pos: i32,
chunk_z_pos: i32,

/// java: ChunkCoordIntPair.<init>(II)V
pub inline fn init(x: i32, z: i32) ChunkCoordIntPair {
    return .{ .chunk_x_pos = x, .chunk_z_pos = z };
}

/// java: ChunkCoordIntPair.chunkXZ2Int(II)I
pub inline fn chunkXZ2Int(x: i32, z: i32) i32 {
    return @as(i32, if (x < 0) @as(i32, @bitCast(@as(u32, 0x80000000))) else 0) |
        ((x & 0x7fff) << 16) |
        @as(i32, if (z < 0) 0x8000 else 0) |
        (z & 0x7fff);
}

/// java: ChunkCoordIntPair.hashCode()I
pub inline fn hashCode(self: ChunkCoordIntPair) i32 {
    return chunkXZ2Int(self.chunk_x_pos, self.chunk_z_pos);
}

/// java: ChunkCoordIntPair.equals(Ljava/lang/Object;)Z
pub inline fn equals(self: ChunkCoordIntPair, other: ChunkCoordIntPair) bool {
    return other.chunk_x_pos == self.chunk_x_pos and other.chunk_z_pos == self.chunk_z_pos;
}
