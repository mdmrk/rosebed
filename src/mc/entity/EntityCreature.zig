const java = @import("java");
const oop = java.oop;

const MathHelper = @import("../util/MathHelper.zig");
const Vec3D = @import("../util/Vec3D.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityLiving = @import("EntityLiving.zig");
const PathEntity = @import("PathEntity.zig");

const EntityCreature = @This();

pub const Base = EntityLiving;

const pi_f: f32 = @floatCast(java.Math.PI);

base: EntityLiving = .{},
path_to_entity: ?*PathEntity = null,
player_to_attack: ?*Entity = null,
has_attacked: bool = false,
// Stands for the overrides of the parity tests.
test_hooks: ?*const TestHooks = null,

pub const TestHooks = struct {
    isMovementCeased: *const fn (*EntityCreature) bool,
    attackEntity: *const fn (*EntityCreature, *Entity, f32) void,
    attackBlockedEntity: *const fn (*EntityCreature, *Entity, f32) void,
    getBlockPathWeight: *const fn (*EntityCreature, i32, i32, i32) f32,
    findPlayerToAttack: *const fn (*EntityCreature) ?*Entity,
};

/// java: EntityCreature.<init>(LWorld;)V
pub fn init(self: *EntityCreature, kind: Entity.Kind, world: ?*World) void {
    self.path_to_entity = null;
    self.player_to_attack = null;
    self.has_attacked = false;
    self.base.init(kind, world);
}

pub fn deinit(self: *EntityCreature) void {
    self.replacePath(null);
    self.base.base.deinit();
}

// The creature owns its path, which Java leaves to the collector.
fn replacePath(self: *EntityCreature, path: ?*PathEntity) void {
    if (self.path_to_entity) |old| {
        if (old != path) old.destroy();
    }
    self.path_to_entity = path;
}

/// java: EntityCreature.isMovementCeased()Z
pub fn isMovementCeased(self: *EntityCreature) bool {
    if (self.test_hooks) |h| return h.isMovementCeased(self);
    return false;
}

/// java: EntityCreature.updatePlayerActionState()V
pub fn updatePlayerActionState(self: *EntityCreature) void {
    const living = &self.base;
    const e = &living.base;
    self.has_attacked = oop.virtual(EntityCreature, "isMovementCeased", self, .{});
    const range: f32 = 16.0;
    if (self.player_to_attack) |target| {
        if (!oop.virtual(Entity, "isEntityAlive", target, .{})) {
            self.player_to_attack = null;
        } else {
            const distance = target.getDistanceToEntity(e);
            if (living.canEntityBeSeen(target)) {
                oop.virtual(EntityCreature, "attackEntity", self, .{ target, distance });
            } else {
                oop.virtual(EntityCreature, "attackBlockedEntity", self, .{ target, distance });
            }
        }
    } else {
        self.player_to_attack = oop.virtual(EntityCreature, "findPlayerToAttack", self, .{});
        if (self.player_to_attack) |target| {
            self.replacePath(e.world_obj.?.getPathToEntity(e, target, range));
        }
    }

    if (self.has_attacked or self.player_to_attack == null or self.path_to_entity != null and e.rand.nextIntBound(20) != 0) {
        if (!self.has_attacked and (self.path_to_entity == null and e.rand.nextIntBound(80) == 0 or e.rand.nextIntBound(80) == 0)) {
            self.updateWanderPath();
        }
    } else {
        self.replacePath(e.world_obj.?.getPathToEntity(e, self.player_to_attack.?, range));
    }

    const floor_y = MathHelper.floorDouble(e.bounding_box.min_y + 0.5);
    const in_water = oop.virtual(Entity, "isInWater", e, .{});
    const in_lava = oop.virtual(Entity, "handleLavaMovement", e, .{});
    e.rotation_pitch = 0.0;
    if (self.path_to_entity != null and e.rand.nextIntBound(100) != 0) {
        var next = self.nextPoint();
        const reach: f64 = e.width * 2.0;

        while (next) |point| {
            if (!(point.squareDistanceToPoint(e.pos_x, point.y_coord, e.pos_z) < reach * reach)) break;
            self.path_to_entity.?.incrementPathIndex();
            if (self.path_to_entity.?.isFinished()) {
                next = null;
                self.replacePath(null);
            } else {
                next = self.nextPoint();
            }
        }

        living.is_jumping = false;
        if (next) |point| {
            const dx = point.x_coord - e.pos_x;
            const dz = point.z_coord - e.pos_z;
            const dy = point.y_coord - @as(f64, @floatFromInt(floor_y));
            const yaw = @as(f32, @floatCast(java.Math.atan2(dz, dx) * 180.0 / @as(f64, pi_f))) - 90.0;
            var turn = yaw - e.rotation_yaw;

            living.move_forward = living.move_speed;
            while (turn < -180.0) : (turn += 360.0) {}

            while (turn >= 180.0) {
                turn -= 360.0;
            }

            if (turn > 30.0) {
                turn = 30.0;
            }

            if (turn < -30.0) {
                turn = -30.0;
            }

            e.rotation_yaw += turn;
            if (self.has_attacked and self.player_to_attack != null) {
                const target = self.player_to_attack.?;
                const tx = target.pos_x - e.pos_x;
                const tz = target.pos_z - e.pos_z;
                const old_yaw = e.rotation_yaw;
                e.rotation_yaw = @as(f32, @floatCast(java.Math.atan2(tz, tx) * 180.0 / @as(f64, pi_f))) - 90.0;
                turn = (old_yaw - e.rotation_yaw + 90.0) * pi_f / 180.0;
                living.move_strafing = -MathHelper.sin(turn) * living.move_forward * 1.0;
                living.move_forward = MathHelper.cos(turn) * living.move_forward * 1.0;
            }

            if (dy > 0.0) {
                living.is_jumping = true;
            }
        }

        if (self.player_to_attack) |target| {
            living.faceEntity(target, 30.0, 30.0);
        }

        if (e.is_collided_horizontally and !self.hasPath()) {
            living.is_jumping = true;
        }

        if (e.rand.nextFloat() < 0.8 and (in_water or in_lava)) {
            living.is_jumping = true;
        }
    } else {
        oop.super(EntityCreature, "updatePlayerActionState", self, .{});
        self.replacePath(null);
    }
}

fn nextPoint(self: *EntityCreature) ?Vec3D {
    return self.path_to_entity.?.getPosition(&self.base.base);
}

/// java: EntityCreature.func_31026_E()V
pub fn updateWanderPath(self: *EntityCreature) void {
    const e = &self.base.base;
    var found = false;
    var best_x: i32 = -1;
    var best_y: i32 = -1;
    var best_z: i32 = -1;
    var best: f32 = -99999.0;

    for (0..10) |_| {
        const x = MathHelper.floorDouble(e.pos_x + @as(f64, @floatFromInt(e.rand.nextIntBound(13))) - 6.0);
        const y = MathHelper.floorDouble(e.pos_y + @as(f64, @floatFromInt(e.rand.nextIntBound(7))) - 3.0);
        const z = MathHelper.floorDouble(e.pos_z + @as(f64, @floatFromInt(e.rand.nextIntBound(13))) - 6.0);
        const weight = oop.virtual(EntityCreature, "getBlockPathWeight", self, .{ x, y, z });
        if (weight > best) {
            best = weight;
            best_x = x;
            best_y = y;
            best_z = z;
            found = true;
        }
    }

    if (found) {
        self.replacePath(e.world_obj.?.getEntityPathToXYZ(e, best_x, best_y, best_z, 10.0));
    }
}

/// java: EntityCreature.attackEntity(LEntity;F)V
pub fn attackEntity(self: *EntityCreature, target: *Entity, distance: f32) void {
    if (self.test_hooks) |h| h.attackEntity(self, target, distance);
}

/// java: EntityCreature.attackBlockedEntity(LEntity;F)V
pub fn attackBlockedEntity(self: *EntityCreature, target: *Entity, distance: f32) void {
    if (self.test_hooks) |h| h.attackBlockedEntity(self, target, distance);
}

/// java: EntityCreature.getBlockPathWeight(III)F
pub fn getBlockPathWeight(self: *EntityCreature, x: i32, y: i32, z: i32) f32 {
    if (self.test_hooks) |h| return h.getBlockPathWeight(self, x, y, z);
    return 0.0;
}

/// java: EntityCreature.findPlayerToAttack()LEntity;
pub fn findPlayerToAttack(self: *EntityCreature) ?*Entity {
    if (self.test_hooks) |h| return h.findPlayerToAttack(self);
    return null;
}

/// java: EntityCreature.getCanSpawnHere()Z
pub fn getCanSpawnHere(self: *EntityCreature) bool {
    const e = &self.base.base;
    const x = MathHelper.floorDouble(e.pos_x);
    const y = MathHelper.floorDouble(e.bounding_box.min_y);
    const z = MathHelper.floorDouble(e.pos_z);
    return oop.super(EntityCreature, "getCanSpawnHere", self, .{}) and oop.virtual(EntityCreature, "getBlockPathWeight", self, .{ x, y, z }) >= 0.0;
}

/// java: EntityCreature.hasPath()Z
pub fn hasPath(self: *EntityCreature) bool {
    return self.path_to_entity != null;
}

/// java: EntityCreature.setPathToEntity(LPathEntity;)V
pub fn setPathToEntity(self: *EntityCreature, path: ?*PathEntity) void {
    self.replacePath(path);
}

/// java: EntityCreature.getTarget()LEntity;
pub fn getTarget(self: *EntityCreature) ?*Entity {
    return self.player_to_attack;
}

/// java: EntityCreature.setTarget(LEntity;)V
pub fn setTarget(self: *EntityCreature, target: ?*Entity) void {
    self.player_to_attack = target;
}
