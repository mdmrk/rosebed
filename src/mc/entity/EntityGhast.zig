const java = @import("java");
const oop = java.oop;

const Items = @import("../item/Items.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityFireball = @import("EntityFireball.zig");
const EntityFlying = @import("EntityFlying.zig");
const EntityLiving = @import("EntityLiving.zig");

const EntityGhast = @This();

pub const Base = EntityFlying;

const pi_f: f32 = @floatCast(java.Math.PI);

base: EntityFlying = .{},
course_change_cooldown: i32 = 0,
waypoint_x: f64 = 0,
waypoint_y: f64 = 0,
waypoint_z: f64 = 0,
targeted_entity: ?*Entity = null,
aggro_cooldown: i32 = 0,
prev_attack_counter: i32 = 0,
attack_counter: i32 = 0,

/// java: EntityGhast.<init>(LWorld;)V
pub fn init(world: *World) *EntityGhast {
    const self = world.gpa.create(EntityGhast) catch @panic("OOM");
    self.* = .{};
    self.base.init(.ghast, world);
    const living = &self.base.base;
    living.texture = "/mob/ghast.png";
    oop.virtual(Entity, "setSize", &living.base, .{ 4.0, 4.0 });
    living.base.is_immune_to_fire = true;
    return self;
}

pub fn destroy(self: *EntityGhast) void {
    const gpa = self.base.base.base.gpa;
    self.base.base.base.deinit();
    gpa.destroy(self);
}

/// java: EntityGhast.entityInit()V
pub fn entityInit(self: *EntityGhast) void {
    oop.super(EntityGhast, "entityInit", self, .{});
    const e = &self.base.base.base;
    e.data_watcher.addObject(e.gpa, 16, .{ .byte = 0 }) catch @panic("OOM");
}

/// java: EntityGhast.onUpdate()V
pub fn onUpdate(self: *EntityGhast) void {
    oop.super(EntityGhast, "onUpdate", self, .{});
    const state = self.base.base.base.data_watcher.getWatchableObjectByte(16);
    self.base.base.texture = if (state == 1) "/mob/ghast_fire.png" else "/mob/ghast.png";
}

// (nextFloat() * 2 - 1) * 16
fn wander(e: *Entity) f64 {
    return @as(f64, (e.rand.nextFloat() * 2.0 - 1.0) * 16.0);
}

fn yawOf(x: f64, z: f64) f32 {
    return -@as(f32, @floatCast(java.Math.atan2(x, z))) * 180.0 / pi_f;
}

fn playGhastSound(self: *EntityGhast, name: []const u8) void {
    const living = &self.base.base;
    const e = &living.base;
    const volume = oop.virtual(EntityLiving, "getSoundVolume", living, .{});
    const first = e.rand.nextFloat();
    const second = e.rand.nextFloat();
    e.world_obj.?.playSoundAtEntity(e, name, volume, (first - second) * 0.2 + 1.0);
}

/// java: EntityGhast.updatePlayerActionState()V
pub fn updatePlayerActionState(self: *EntityGhast) void {
    const living = &self.base.base;
    const e = &living.base;
    const world = e.world_obj.?;
    if (!world.multiplayer_world and world.difficulty_setting == 0) {
        oop.virtual(Entity, "setEntityDead", e, .{});
    }

    living.despawnEntity();
    self.prev_attack_counter = self.attack_counter;
    const dx = self.waypoint_x - e.pos_x;
    const dy = self.waypoint_y - e.pos_y;
    const dz = self.waypoint_z - e.pos_z;
    const distance: f64 = MathHelper.sqrtDouble(dx * dx + dy * dy + dz * dz);
    if (distance < 1.0 or distance > 60.0) {
        self.waypoint_x = e.pos_x + wander(e);
        self.waypoint_y = e.pos_y + wander(e);
        self.waypoint_z = e.pos_z + wander(e);
    }

    const cooldown = self.course_change_cooldown;
    self.course_change_cooldown -%= 1;
    if (cooldown <= 0) {
        self.course_change_cooldown +%= e.rand.nextIntBound(5) + 2;
        if (self.isCourseTraversable(self.waypoint_x, self.waypoint_y, self.waypoint_z, distance)) {
            e.motion_x += dx / distance * 0.1;
            e.motion_y += dy / distance * 0.1;
            e.motion_z += dz / distance * 0.1;
        } else {
            self.waypoint_x = e.pos_x;
            self.waypoint_y = e.pos_y;
            self.waypoint_z = e.pos_z;
        }
    }

    if (self.targeted_entity != null and self.targeted_entity.?.is_dead) {
        self.targeted_entity = null;
    }

    var search = self.targeted_entity == null;
    if (!search) {
        const aggro = self.aggro_cooldown;
        self.aggro_cooldown -%= 1;
        search = aggro <= 0;
    }

    if (search) {
        self.targeted_entity = if (world.getClosestPlayerToEntity(e, 100.0)) |player| oop.cast(Entity, player) else null;
        if (self.targeted_entity != null) {
            self.aggro_cooldown = 20;
        }
    }

    const range: f64 = 64.0;
    if (self.targeted_entity != null and self.targeted_entity.?.getDistanceSqToEntity(e) < range * range) {
        const target = self.targeted_entity.?;
        const ax = target.pos_x - e.pos_x;
        const ay = target.bounding_box.min_y + @as(f64, target.height / 2.0) - (e.pos_y + @as(f64, e.height / 2.0));
        const az = target.pos_z - e.pos_z;
        e.rotation_yaw = yawOf(ax, az);
        living.render_yaw_offset = e.rotation_yaw;
        if (living.canEntityBeSeen(target)) {
            if (self.attack_counter == 10) {
                self.playGhastSound("mob.ghast.charge");
            }

            self.attack_counter +%= 1;
            if (self.attack_counter == 20) {
                self.playGhastSound("mob.ghast.fireball");
                const fireball = EntityFireball.init(world, living, ax, ay, az);
                const ball = oop.cast(Entity, fireball);
                const reach: f64 = 4.0;
                const look = living.getLook(1.0);
                ball.pos_x = e.pos_x + look.x_coord * reach;
                ball.pos_y = e.pos_y + @as(f64, e.height / 2.0) + 0.5;
                ball.pos_z = e.pos_z + look.z_coord * reach;
                _ = world.entityJoinedWorld(ball);
                self.attack_counter = -40;
            }
        } else if (self.attack_counter > 0) {
            self.attack_counter -%= 1;
        }
    } else {
        e.rotation_yaw = yawOf(e.motion_x, e.motion_z);
        living.render_yaw_offset = e.rotation_yaw;
        if (self.attack_counter > 0) {
            self.attack_counter -%= 1;
        }
    }

    if (!world.multiplayer_world) {
        const state = e.data_watcher.getWatchableObjectByte(16);
        const charging: i8 = if (self.attack_counter > 10) 1 else 0;
        if (state != charging) {
            e.data_watcher.updateObject(e.gpa, 16, .{ .byte = charging }) catch @panic("OOM");
        }
    }
}

/// java: EntityGhast.isCourseTraversable(DDDD)Z
fn isCourseTraversable(self: *EntityGhast, _: f64, _: f64, _: f64, distance: f64) bool {
    const e = &self.base.base.base;
    const step_x = (self.waypoint_x - e.pos_x) / distance;
    const step_y = (self.waypoint_y - e.pos_y) / distance;
    const step_z = (self.waypoint_z - e.pos_z) / distance;
    const box = e.bounding_box.copy();

    var i: i32 = 1;
    while (@as(f64, @floatFromInt(i)) < distance) : (i +%= 1) {
        _ = box.offset(step_x, step_y, step_z);
        if (e.world_obj.?.getCollidingBoundingBoxes(e, box).len > 0) {
            return false;
        }
    }

    return true;
}

/// java: EntityGhast.getLivingSound()Ljava/lang/String;
pub fn getLivingSound(_: *EntityGhast) ?[]const u8 {
    return "mob.ghast.moan";
}

/// java: EntityGhast.getHurtSound()Ljava/lang/String;
pub fn getHurtSound(_: *EntityGhast) ?[]const u8 {
    return "mob.ghast.scream";
}

/// java: EntityGhast.getDeathSound()Ljava/lang/String;
pub fn getDeathSound(_: *EntityGhast) ?[]const u8 {
    return "mob.ghast.death";
}

/// java: EntityGhast.getDropItemId()I
pub fn getDropItemId(_: *EntityGhast) i32 {
    return Items.id.gunpowder;
}

/// java: EntityGhast.getSoundVolume()F
pub fn getSoundVolume(_: *EntityGhast) f32 {
    return 10.0;
}

/// java: EntityGhast.getCanSpawnHere()Z
pub fn getCanSpawnHere(self: *EntityGhast) bool {
    const e = &self.base.base.base;
    return e.rand.nextIntBound(20) == 0 and oop.super(EntityGhast, "getCanSpawnHere", self, .{}) and e.world_obj.?.difficulty_setting > 0;
}

/// java: EntityGhast.getMaxSpawnedInChunk()I
pub fn getMaxSpawnedInChunk(_: *EntityGhast) i32 {
    return 1;
}
