const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");

// TODO(port: EntityList) only what TileEntityMobSpawner and ChunkLoader need.
pub fn createEntityInWorld(_: []const u8, _: *World) ?*Entity {
    @panic("TODO(port: EntityList)");
}

// TODO(port: EntityList)
pub fn createEntityFromNBT(_: *NBTTagCompound, _: *World) ?*Entity {
    @panic("TODO(port: EntityList)");
}
