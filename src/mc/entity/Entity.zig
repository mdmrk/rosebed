const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const MathHelper = @import("../util/MathHelper.zig");

const Entity = @This();

pub const Kind = enum {
    plain,
    item,
    falling_sand,
    tnt_primed,
    player,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => Entity,
            .item => @import("EntityItem.zig"),
            .falling_sand => @import("EntityFallingSand.zig"),
            .tnt_primed => @import("EntityTNTPrimed.zig"),
            .player => @import("EntityPlayer.zig"),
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
y_size: f32 = 0,
width: f32 = 0.6,
height: f32 = 1.8,
last_tick_pos_x: f64 = 0,
last_tick_pos_y: f64 = 0,
last_tick_pos_z: f64 = 0,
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

// `attackEntityFrom` until Entity is ported (tests only).
attack_hook: ?*const fn (*Entity, ?*Entity, i32) bool = null,
// `onUpdate` until Entity is ported (tests only).
update_hook: ?*const fn (*Entity) void = null,
riding_entity: ?*Entity = null,
ridden_by_entity: ?*Entity = null,
prevent_entity_spawning: bool = false,

// TODO(port: Entity)
pub fn attackEntityFrom(self: *Entity, attacker: ?*Entity, damage: i32) bool {
    if (self.attack_hook) |attack| return attack(self, attacker, damage);
    @panic("TODO(port: Entity)");
}

// TODO(port: Entity)
pub fn getDistanceSq(self: *Entity, x: f64, y: f64, z: f64) f64 {
    const dx = self.pos_x - x;
    const dy = self.pos_y - y;
    const dz = self.pos_z - z;
    return dx * dx + dy * dy + dz * dz;
}

pub fn heal(_: *Entity, _: i32) void {
    @panic("TODO(port: Entity)");
}

pub fn ridingEntity(self: *Entity) ?*Entity {
    return self.riding_entity;
}
pub fn riddenByEntity(self: *Entity) ?*Entity {
    return self.ridden_by_entity;
}

// TODO(port: Entity) the virtuals World calls.
pub fn onUpdate(self: *Entity) void {
    if (self.update_hook) |update| return update(self);
    @panic("TODO(port: Entity)");
}
pub fn updateRidden(self: *Entity) void {
    if (self.update_hook) |update| return update(self);
    @panic("TODO(port: Entity)");
}
pub fn mountEntity(_: *Entity, _: ?*Entity) void {
    @panic("TODO(port: Entity)");
}
pub fn setEntityDead(self: *Entity) void {
    self.is_dead = true;
}
pub fn getBoundingBox(_: *Entity) ?*AxisAlignedBB {
    return null;
}
pub fn getCollisionBox(_: *Entity, _: *Entity) ?*AxisAlignedBB {
    return null;
}

/// java: Entity.setLocationAndAngles(DDDFF)V
pub fn setLocationAndAngles(self: *Entity, x: f64, y: f64, z: f64, yaw: f32, pitch: f32) void {
    self.pos_x = x;
    self.prev_pos_x = x;
    self.last_tick_pos_x = x;
    self.pos_y = y + @as(f64, self.y_offset);
    self.prev_pos_y = self.pos_y;
    self.last_tick_pos_y = self.pos_y;
    self.pos_z = z;
    self.prev_pos_z = z;
    self.last_tick_pos_z = z;
    self.rotation_yaw = yaw;
    self.rotation_pitch = pitch;
    self.setPosition(self.pos_x, self.pos_y, self.pos_z);
}

/// java: Entity.setPosition(DDD)V
pub fn setPosition(self: *Entity, x: f64, y: f64, z: f64) void {
    self.pos_x = x;
    self.pos_y = y;
    self.pos_z = z;
    const half: f32 = self.width / 2.0;
    const tall: f32 = self.height;
    const bottom = y - @as(f64, self.y_offset) + @as(f64, self.y_size);
    _ = self.bounding_box.setBounds(x - @as(f64, half), bottom, z - @as(f64, half), x + @as(f64, half), bottom + @as(f64, tall), z + @as(f64, half));
}

/// java: Entity.getDistance(DDD)D
pub fn getDistance(self: *Entity, x: f64, y: f64, z: f64) f64 {
    const dx = self.pos_x - x;
    const dy = self.pos_y - y;
    const dz = self.pos_z - z;
    return MathHelper.sqrtDouble(dx * dx + dy * dy + dz * dz);
}
// TODO(port: Entity)
pub fn addEntityID(_: *Entity, _: *@import("../nbt/NBTTagCompound.zig")) bool {
    @panic("TODO(port: Entity)");
}
pub fn setInPortal(_: *Entity) void {
    @panic("TODO(port: Entity)");
}
