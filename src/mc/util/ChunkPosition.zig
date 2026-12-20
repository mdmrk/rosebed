const ChunkPosition = @This();

x: i32,
y: i32,
z: i32,

/// java: ChunkPosition.<init>(III)V
pub fn init(x: i32, y: i32, z: i32) ChunkPosition {
    return .{ .x = x, .y = y, .z = z };
}

/// java: ChunkPosition.equals(Ljava/lang/Object;)Z
pub fn equals(self: ChunkPosition, other: ChunkPosition) bool {
    return other.x == self.x and other.y == self.y and other.z == self.z;
}

/// java: ChunkPosition.hashCode()I
pub fn hashCode(self: ChunkPosition) i32 {
    return self.x *% 8976890 +% self.y *% 981131 +% self.z;
}
