const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");

const Entity = @This();

pub const Kind = enum {
    plain,
    item,
    falling_sand,
    tnt_primed,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => Entity,
            .item => @import("EntityItem.zig"),
            .falling_sand => @import("EntityFallingSand.zig"),
            .tnt_primed => @import("EntityTNTPrimed.zig"),
        };
    }
};

// TODO(port: Entity): only the fields other classes read or write so far.
kind: Kind = .plain,
pos_x: f64 = 0,
pos_y: f64 = 0,
pos_z: f64 = 0,
prev_pos_x: f64 = 0,
prev_pos_y: f64 = 0,
prev_pos_z: f64 = 0,
y_offset: f32 = 0,
motion_x: f64 = 0,
motion_y: f64 = 0,
motion_z: f64 = 0,
rotation_yaw: f32 = 0,
rotation_pitch: f32 = 0,
prev_rotation_yaw: f32 = 0,
prev_rotation_pitch: f32 = 0,
on_ground: bool = false,
is_in_web: bool = false,
is_dead: bool = false,
fall_distance: f32 = 0,
entity_id: i32 = 0,
added_to_chunk: bool = false,
chunk_coord_x: i32 = 0,
chunk_coord_y: i32 = 0,
chunk_coord_z: i32 = 0,
bounding_box: AxisAlignedBB = .{ .min_x = 0, .min_y = 0, .min_z = 0, .max_x = 0, .max_y = 0, .max_z = 0 },

pub fn attackEntityFrom(_: *Entity, _: ?*Entity, _: i32) bool {
    @panic("TODO(port: Entity)");
}

pub fn getDistanceSq(_: *Entity, _: f64, _: f64, _: f64) f64 {
    @panic("TODO(port: Entity)");
}

pub fn heal(_: *Entity, _: i32) void {
    @panic("TODO(port: Entity)");
}

pub fn ridingEntity(_: *Entity) ?*Entity {
    @panic("TODO(port: Entity)");
}
pub fn riddenByEntity(_: *Entity) ?*Entity {
    @panic("TODO(port: Entity)");
}
pub fn setLocationAndAngles(_: *Entity, _: f64, _: f64, _: f64, _: f32, _: f32) void {
    @panic("TODO(port: Entity)");
}
// TODO(port: Entity)
pub fn addEntityID(_: *Entity, _: *@import("../nbt/NBTTagCompound.zig")) bool {
    @panic("TODO(port: Entity)");
}
pub fn setInPortal(_: *Entity) void {
    @panic("TODO(port: Entity)");
}
