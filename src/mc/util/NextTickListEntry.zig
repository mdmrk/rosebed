const NextTickListEntry = @This();

/// java: NextTickListEntry.<clinit>()V
pub var next_tick_entry_id: i64 = 0;

x_coord: i32,
y_coord: i32,
z_coord: i32,
block_id: i32,
scheduled_time: i64 = 0,
tick_entry_id: i64,

/// java: NextTickListEntry.<init>(IIII)V
pub fn init(x: i32, y: i32, z: i32, block_id: i32) NextTickListEntry {
    const id = next_tick_entry_id;
    next_tick_entry_id +%= 1;
    return .{ .x_coord = x, .y_coord = y, .z_coord = z, .block_id = block_id, .tick_entry_id = id };
}

/// java: NextTickListEntry.equals(Ljava/lang/Object;)Z
pub fn equals(self: NextTickListEntry, other: NextTickListEntry) bool {
    return self.x_coord == other.x_coord and self.y_coord == other.y_coord and self.z_coord == other.z_coord and self.block_id == other.block_id;
}

/// java: NextTickListEntry.hashCode()I
pub fn hashCode(self: NextTickListEntry) i32 {
    return (self.x_coord *% 128 *% 1024 +% self.z_coord *% 128 +% self.y_coord) *% 256 +% self.block_id;
}

/// java: NextTickListEntry.setScheduledTime(J)LNextTickListEntry;
pub fn setScheduledTime(self: *NextTickListEntry, time: i64) *NextTickListEntry {
    self.scheduled_time = time;
    return self;
}

/// java: NextTickListEntry.comparer(LNextTickListEntry;)I
pub fn comparer(self: NextTickListEntry, other: NextTickListEntry) i32 {
    if (self.scheduled_time < other.scheduled_time) return -1;
    if (self.scheduled_time > other.scheduled_time) return 1;
    if (self.tick_entry_id < other.tick_entry_id) return -1;
    if (self.tick_entry_id > other.tick_entry_id) return 1;
    return 0;
}

/// java: NextTickListEntry.compareTo(Ljava/lang/Object;)I
pub fn compareTo(self: NextTickListEntry, other: NextTickListEntry) i32 {
    return self.comparer(other);
}
