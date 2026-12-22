const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");

// TODO(port: EntityList) only what TileEntityMobSpawner needs.
pub fn createEntityInWorld(_: []const u8, _: *World) ?*Entity {
    @panic("TODO(port: EntityList)");
}
