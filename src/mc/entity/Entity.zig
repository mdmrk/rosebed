const Entity = @This();

pub const Kind = enum {
    plain,
    item,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => Entity,
            .item => @import("EntityItem.zig"),
        };
    }
};

// TODO(port: Entity): only the fields other classes read or write so far.
kind: Kind = .plain,
pos_x: f64 = 0,
pos_y: f64 = 0,
pos_z: f64 = 0,
motion_x: f64 = 0,
motion_y: f64 = 0,
motion_z: f64 = 0,
rotation_yaw: f32 = 0,
rotation_pitch: f32 = 0,
on_ground: bool = false,
is_in_web: bool = false,
is_dead: bool = false,
fall_distance: f32 = 0,

pub fn attackEntityFrom(_: *Entity, _: ?*Entity, _: i32) bool {
    @panic("TODO(port: Entity)");
}

pub fn heal(self: *Entity, amount: i32) void {
    self.pos_x += @as(f64, amount);
    @panic("TODO(port: Entity)");
}

pub fn ridingEntity(_: *Entity) ?*Entity {
    @panic("TODO(port: Entity)");
}
pub fn riddenByEntity(_: *Entity) ?*Entity {
    @panic("TODO(port: Entity)");
}
pub fn setInPortal(_: *Entity) void {
    @panic("TODO(port: Entity)");
}
