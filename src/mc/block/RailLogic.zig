const oop = @import("java").oop;

const ChunkPosition = @import("../util/ChunkPosition.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const BlockRail = @import("BlockRail.zig");

const RailLogic = @This();

world_obj: *World,
track_x: i32,
track_y: i32,
track_z: i32,
is_powered_rail: bool,
// The Java list never grows past three: two from setConnections, one more from connectTo.
tracks_buf: [3]ChunkPosition = undefined,
tracks_len: usize = 0,
rail: *BlockRail,

/// java: RailLogic.<init>(LBlockRail;LWorld;III)V
pub fn init(rail: *BlockRail, world: *World, x: i32, y: i32, z: i32) RailLogic {
    var self: RailLogic = .{
        .rail = rail,
        .world_obj = world,
        .track_x = x,
        .track_y = y,
        .track_z = z,
        .is_powered_rail = undefined,
    };
    const id = world.getBlockId(x, y, z);
    var meta = world.getBlockMetadata(x, y, z);
    if (BlockRail.isPoweredBlockRail(oop.cast(BlockRail, Block.blocksList[@intCast(id)].?))) {
        self.is_powered_rail = true;
        meta &= -9;
    } else {
        self.is_powered_rail = false;
    }

    self.setConnections(meta);
    return self;
}

pub fn connectedTracks(self: *const RailLogic) []const ChunkPosition {
    return self.tracks_buf[0..self.tracks_len];
}

fn addTrack(self: *RailLogic, x: i32, y: i32, z: i32) void {
    self.tracks_buf[self.tracks_len] = .init(x, y, z);
    self.tracks_len += 1;
}

/// java: RailLogic.setConnections(I)V
pub fn setConnections(self: *RailLogic, shape: i32) void {
    const x = self.track_x;
    const y = self.track_y;
    const z = self.track_z;
    self.tracks_len = 0;
    if (shape == 0) {
        self.addTrack(x, y, z -% 1);
        self.addTrack(x, y, z +% 1);
    } else if (shape == 1) {
        self.addTrack(x -% 1, y, z);
        self.addTrack(x +% 1, y, z);
    } else if (shape == 2) {
        self.addTrack(x -% 1, y, z);
        self.addTrack(x +% 1, y +% 1, z);
    } else if (shape == 3) {
        self.addTrack(x -% 1, y +% 1, z);
        self.addTrack(x +% 1, y, z);
    } else if (shape == 4) {
        self.addTrack(x, y +% 1, z -% 1);
        self.addTrack(x, y, z +% 1);
    } else if (shape == 5) {
        self.addTrack(x, y, z -% 1);
        self.addTrack(x, y +% 1, z +% 1);
    } else if (shape == 6) {
        self.addTrack(x +% 1, y, z);
        self.addTrack(x, y, z +% 1);
    } else if (shape == 7) {
        self.addTrack(x -% 1, y, z);
        self.addTrack(x, y, z +% 1);
    } else if (shape == 8) {
        self.addTrack(x -% 1, y, z);
        self.addTrack(x, y, z -% 1);
    } else if (shape == 9) {
        self.addTrack(x +% 1, y, z);
        self.addTrack(x, y, z -% 1);
    }
}

/// java: RailLogic.func_785_b()V
fn refreshConnections(self: *RailLogic) void {
    var i: usize = 0;
    while (i < self.tracks_len) {
        const found = self.getMinecartTrackLogic(self.tracks_buf[i]);
        if (found != null and found.?.isConnectedTo(self)) {
            const other = found.?;
            self.tracks_buf[i] = .init(other.track_x, other.track_y, other.track_z);
            i += 1;
        } else {
            var k = i + 1;
            while (k < self.tracks_len) : (k += 1) self.tracks_buf[k - 1] = self.tracks_buf[k];
            self.tracks_len -= 1;
        }
    }
}

/// java: RailLogic.isMinecartTrack(III)Z
fn isMinecartTrack(self: *RailLogic, x: i32, y: i32, z: i32) bool {
    return if (BlockRail.isRailBlockAt(self.world_obj, x, y, z))
        true
    else if (BlockRail.isRailBlockAt(self.world_obj, x, y +% 1, z))
        true
    else
        BlockRail.isRailBlockAt(self.world_obj, x, y -% 1, z);
}

/// java: RailLogic.getMinecartTrackLogic(LChunkPosition;)LRailLogic;
fn getMinecartTrackLogic(self: *RailLogic, pos: ChunkPosition) ?RailLogic {
    return if (BlockRail.isRailBlockAt(self.world_obj, pos.x, pos.y, pos.z))
        init(self.rail, self.world_obj, pos.x, pos.y, pos.z)
    else if (BlockRail.isRailBlockAt(self.world_obj, pos.x, pos.y +% 1, pos.z))
        init(self.rail, self.world_obj, pos.x, pos.y +% 1, pos.z)
    else if (BlockRail.isRailBlockAt(self.world_obj, pos.x, pos.y -% 1, pos.z))
        init(self.rail, self.world_obj, pos.x, pos.y -% 1, pos.z)
    else
        null;
}

/// java: RailLogic.isConnectedTo(LRailLogic;)Z
pub fn isConnectedTo(self: *const RailLogic, other: *const RailLogic) bool {
    for (self.connectedTracks()) |pos| {
        if (pos.x == other.track_x and pos.z == other.track_z) {
            return true;
        }
    }

    return false;
}

/// java: RailLogic.isInTrack(III)Z
pub fn isInTrack(self: *const RailLogic, x: i32, _: i32, z: i32) bool {
    for (self.connectedTracks()) |pos| {
        if (pos.x == x and pos.z == z) {
            return true;
        }
    }

    return false;
}

/// java: RailLogic.getAdjacentTracks()I
fn getAdjacentTracks(self: *RailLogic) i32 {
    var count: i32 = 0;
    if (self.isMinecartTrack(self.track_x, self.track_y, self.track_z -% 1)) {
        count += 1;
    }

    if (self.isMinecartTrack(self.track_x, self.track_y, self.track_z +% 1)) {
        count += 1;
    }

    if (self.isMinecartTrack(self.track_x -% 1, self.track_y, self.track_z)) {
        count += 1;
    }

    if (self.isMinecartTrack(self.track_x +% 1, self.track_y, self.track_z)) {
        count += 1;
    }

    return count;
}

/// java: RailLogic.handleKeyPress(LRailLogic;)Z
pub fn handleKeyPress(self: *const RailLogic, other: *const RailLogic) bool {
    if (self.isConnectedTo(other)) {
        return true;
    } else if (self.tracks_len == 2) {
        return false;
    } else if (self.tracks_len == 0) {
        return true;
    } else {
        // Both arms of the Java conditional give true.
        return true;
    }
}

/// java: RailLogic.func_788_d(LRailLogic;)V
fn connectTo(self: *RailLogic, other: *const RailLogic) void {
    self.addTrack(other.track_x, other.track_y, other.track_z);
    const north = self.isInTrack(self.track_x, self.track_y, self.track_z -% 1);
    const south = self.isInTrack(self.track_x, self.track_y, self.track_z +% 1);
    const west = self.isInTrack(self.track_x -% 1, self.track_y, self.track_z);
    const east = self.isInTrack(self.track_x +% 1, self.track_y, self.track_z);
    var shape: i32 = -1;
    if (north or south) {
        shape = 0;
    }

    if (west or east) {
        shape = 1;
    }

    if (!self.is_powered_rail) {
        if (south and east and !north and !west) {
            shape = 6;
        }

        if (south and west and !north and !east) {
            shape = 7;
        }

        if (north and west and !south and !east) {
            shape = 8;
        }

        if (north and east and !south and !west) {
            shape = 9;
        }
    }

    if (shape == 0) {
        if (BlockRail.isRailBlockAt(self.world_obj, self.track_x, self.track_y +% 1, self.track_z -% 1)) {
            shape = 4;
        }

        if (BlockRail.isRailBlockAt(self.world_obj, self.track_x, self.track_y +% 1, self.track_z +% 1)) {
            shape = 5;
        }
    }

    if (shape == 1) {
        if (BlockRail.isRailBlockAt(self.world_obj, self.track_x +% 1, self.track_y +% 1, self.track_z)) {
            shape = 2;
        }

        if (BlockRail.isRailBlockAt(self.world_obj, self.track_x -% 1, self.track_y +% 1, self.track_z)) {
            shape = 3;
        }
    }

    if (shape < 0) {
        shape = 0;
    }

    var meta = shape;
    if (self.is_powered_rail) {
        meta = (self.world_obj.getBlockMetadata(self.track_x, self.track_y, self.track_z) & 8) | shape;
    }

    self.world_obj.setBlockMetadataWithNotify(self.track_x, self.track_y, self.track_z, meta);
}

/// java: RailLogic.func_786_c(III)Z
fn canConnectFrom(self: *RailLogic, x: i32, y: i32, z: i32) bool {
    var found = self.getMinecartTrackLogic(.init(x, y, z));
    if (found) |*other| {
        other.refreshConnections();
        return other.handleKeyPress(self);
    } else {
        return false;
    }
}

/// java: RailLogic.func_792_a(ZZ)V
pub fn updateShape(self: *RailLogic, powered: bool, force: bool) void {
    const north = self.canConnectFrom(self.track_x, self.track_y, self.track_z -% 1);
    const south = self.canConnectFrom(self.track_x, self.track_y, self.track_z +% 1);
    const west = self.canConnectFrom(self.track_x -% 1, self.track_y, self.track_z);
    const east = self.canConnectFrom(self.track_x +% 1, self.track_y, self.track_z);
    var shape: i32 = -1;
    if ((north or south) and !west and !east) {
        shape = 0;
    }

    if ((west or east) and !north and !south) {
        shape = 1;
    }

    if (!self.is_powered_rail) {
        if (south and east and !north and !west) {
            shape = 6;
        }

        if (south and west and !north and !east) {
            shape = 7;
        }

        if (north and west and !south and !east) {
            shape = 8;
        }

        if (north and east and !south and !west) {
            shape = 9;
        }
    }

    if (shape == -1) {
        if (north or south) {
            shape = 0;
        }

        if (west or east) {
            shape = 1;
        }

        if (!self.is_powered_rail) {
            if (powered) {
                if (south and east) {
                    shape = 6;
                }

                if (west and south) {
                    shape = 7;
                }

                if (east and north) {
                    shape = 9;
                }

                if (north and west) {
                    shape = 8;
                }
            } else {
                if (north and west) {
                    shape = 8;
                }

                if (east and north) {
                    shape = 9;
                }

                if (west and south) {
                    shape = 7;
                }

                if (south and east) {
                    shape = 6;
                }
            }
        }
    }

    if (shape == 0) {
        if (BlockRail.isRailBlockAt(self.world_obj, self.track_x, self.track_y +% 1, self.track_z -% 1)) {
            shape = 4;
        }

        if (BlockRail.isRailBlockAt(self.world_obj, self.track_x, self.track_y +% 1, self.track_z +% 1)) {
            shape = 5;
        }
    }

    if (shape == 1) {
        if (BlockRail.isRailBlockAt(self.world_obj, self.track_x +% 1, self.track_y +% 1, self.track_z)) {
            shape = 2;
        }

        if (BlockRail.isRailBlockAt(self.world_obj, self.track_x -% 1, self.track_y +% 1, self.track_z)) {
            shape = 3;
        }
    }

    if (shape < 0) {
        shape = 0;
    }

    self.setConnections(shape);
    var meta = shape;
    if (self.is_powered_rail) {
        meta = (self.world_obj.getBlockMetadata(self.track_x, self.track_y, self.track_z) & 8) | shape;
    }

    if (force or self.world_obj.getBlockMetadata(self.track_x, self.track_y, self.track_z) != meta) {
        self.world_obj.setBlockMetadataWithNotify(self.track_x, self.track_y, self.track_z, meta);

        var i: usize = 0;
        while (i < self.tracks_len) : (i += 1) {
            var found = self.getMinecartTrackLogic(self.tracks_buf[i]);
            if (found) |*other| {
                other.refreshConnections();
                if (other.handleKeyPress(self)) {
                    other.connectTo(self);
                }
            }
        }
    }
}

/// java: RailLogic.getNAdjacentTracks(LRailLogic;)I
pub fn getNAdjacentTracks(logic: *RailLogic) i32 {
    return logic.getAdjacentTracks();
}
