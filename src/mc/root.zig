const std = @import("std");

pub const side = @import("mc_options").side;

pub const ChunkCoordinates = @import("util/ChunkCoordinates.zig");
pub const ChunkCoordIntPair = @import("util/ChunkCoordIntPair.zig");
pub const ChunkPosition = @import("util/ChunkPosition.zig");
pub const DataWatcher = @import("util/DataWatcher.zig");
pub const IProgressUpdate = @import("util/IProgressUpdate.zig");
pub const MathHelper = @import("util/MathHelper.zig");
pub const NextTickListEntry = @import("util/NextTickListEntry.zig");
pub const NibbleArray = @import("util/NibbleArray.zig");
pub const Vec3D = @import("util/Vec3D.zig");
pub const WatchableObject = @import("util/WatchableObject.zig");

test {
    inline for (comptime std.meta.declarations(@This())) |name| {
        const value = @field(@This(), name);
        if (@TypeOf(value) == type) std.testing.refAllDecls(value);
    }
}
