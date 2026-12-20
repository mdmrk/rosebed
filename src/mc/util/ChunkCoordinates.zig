const java = @import("java");

const int = java.int;

const ChunkCoordinates = @This();

x: i32 = 0,
y: i32 = 0,
z: i32 = 0,

/// java: ChunkCoordinates.<init>()V
pub const zero: ChunkCoordinates = .{};

/// java: ChunkCoordinates.<init>(III)V
pub fn init(x: i32, y: i32, z: i32) ChunkCoordinates {
    return .{ .x = x, .y = y, .z = z };
}

/// java: ChunkCoordinates.<init>(LChunkCoordinates;)V
pub fn initCopy(other: ChunkCoordinates) ChunkCoordinates {
    return .{ .x = other.x, .y = other.y, .z = other.z };
}

/// java: ChunkCoordinates.equals(Ljava/lang/Object;)Z
pub fn equals(self: ChunkCoordinates, other: ChunkCoordinates) bool {
    return self.x == other.x and self.y == other.y and self.z == other.z;
}

/// java: ChunkCoordinates.hashCode()I
pub fn hashCode(self: ChunkCoordinates) i32 {
    // Kept: Java parses this as ((x + z) << (8 + y)) << 16, shift counts masked to 5 bits.
    return int.ishl(int.ishl(self.x +% self.z, 8 +% self.y), 16);
}

/// java: ChunkCoordinates.compareChunkCoordinate(LChunkCoordinates;)I
pub fn compareChunkCoordinate(self: ChunkCoordinates, other: ChunkCoordinates) i32 {
    return if (self.y == other.y)
        (if (self.z == other.z) self.x -% other.x else self.z -% other.z)
    else
        self.y -% other.y;
}

/// java: ChunkCoordinates.getSqDistanceTo(III)D
pub fn getSqDistanceTo(self: ChunkCoordinates, x: i32, y: i32, z: i32) f64 {
    const dx = self.x -% x;
    const dy = self.y -% y;
    const dz = self.z -% z;
    // Kept: despite the name this is the distance, not its square.
    return java.Math.sqrt(@floatFromInt(dx *% dx +% dy *% dy +% dz *% dz));
}

/// java: ChunkCoordinates.compareTo(Ljava/lang/Object;)I
pub fn compareTo(self: ChunkCoordinates, other: ChunkCoordinates) i32 {
    return self.compareChunkCoordinate(other);
}
