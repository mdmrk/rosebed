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

// TODO(port: Entity): only the position MovingObjectPosition reads so far.
kind: Kind = .plain,
pos_x: f64 = 0,
pos_y: f64 = 0,
pos_z: f64 = 0,

pub fn attackEntityFrom(_: *Entity, _: ?*Entity, _: i32) bool {
    @panic("TODO(port: Entity)");
}
