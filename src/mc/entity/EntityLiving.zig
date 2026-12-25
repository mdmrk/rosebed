const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const StepSound = @import("../block/StepSound.zig");
const ItemStack = @import("../item/ItemStack.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const MathHelper = @import("../util/MathHelper.zig");
const MovingObjectPosition = @import("../util/MovingObjectPosition.zig");
const Vec3D = @import("../util/Vec3D.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");

const EntityLiving = @This();

pub const Base = Entity;

const pi_f: f32 = @floatCast(java.Math.PI);

base: Entity = .{ .kind = .living },
hearts_halves_life: i32 = 20,
field_9365_p: f32 = 0,
field_9363_r: f32 = 0,
render_yaw_offset: f32 = 0.0,
prev_render_yaw_offset: f32 = 0.0,
field_9362_u: f32 = 0,
field_9361_v: f32 = 0,
field_9360_w: f32 = 0,
field_9359_x: f32 = 0,
field_9358_y: bool = true,
texture: ?[]const u8 = "/mob/char.png",
field_9355_a: bool = true,
field_9353_b: f32 = 0.0,
field_9351_c: ?[]const u8 = null,
field_9349_d: f32 = 1.0,
score_value: i32 = 0,
field_9345_f: f32 = 0.0,
is_multiplayer_entity: bool = false,
prev_swing_progress: f32 = 0,
swing_progress: f32 = 0,
health: i32 = 10,
prev_health: i32 = 0,
living_sound_time: i32 = 0,
hurt_time: i32 = 0,
max_hurt_time: i32 = 0,
attacked_at_yaw: f32 = 0.0,
death_time: i32 = 0,
attack_time: i32 = 0,
camera_pitch: f32 = 0,
field_9328_r: f32 = 0,
unused_flag: bool = false,
field_9326_t: i32 = -1,
field_9325_u: f32 = 0,
field_705_q: f32 = 0,
field_704_r: f32 = 0,
field_703_s: f32 = 0,
new_pos_rotation_increments: i32 = 0,
new_pos_x: f64 = 0,
new_pos_y: f64 = 0,
new_pos_z: f64 = 0,
new_rotation_yaw: f64 = 0,
new_rotation_pitch: f64 = 0,
field_9348_ae: f32 = 0.0,
field_9346_af: i32 = 0,
entity_age: i32 = 0,
move_strafing: f32 = 0,
move_forward: f32 = 0,
random_yaw_velocity: f32 = 0,
is_jumping: bool = false,
default_pitch: f32 = 0.0,
move_speed: f32 = 0.7,
current_target: ?*Entity = null,
num_ticks_to_chase_target: i32 = 0,
// Stands for the getDropItemId override of the parity tests.
drop_item_id_hook: ?i32 = null,
// Lets a renderer test stand in for an override of getHeldItem.
held_item_hook: ?*ItemStack = null,

fn theWorld(self: *EntityLiving) *World {
    return self.base.world_obj.?;
}

fn isInWater(self: *EntityLiving) bool {
    return oop.virtual(Entity, "isInWater", &self.base, .{});
}

fn handleLavaMovement(self: *EntityLiving) bool {
    return oop.virtual(Entity, "handleLavaMovement", &self.base, .{});
}

fn eyeHeight(self: *EntityLiving) f32 {
    return oop.virtual(Entity, "getEyeHeight", &self.base, .{});
}

fn setEntityDeadVirtual(self: *EntityLiving) void {
    oop.virtual(Entity, "setEntityDead", &self.base, .{});
}

fn attack(self: *EntityLiving, attacker: ?*Entity, damage: i32) bool {
    return oop.virtual(Entity, "attackEntityFrom", &self.base, .{ attacker, damage });
}

// The sound argument is evaluated first, then the volume, then the two floats of the pitch.
fn playMobSound(self: *EntityLiving, name: ?[]const u8) void {
    const volume = oop.virtual(EntityLiving, "getSoundVolume", self, .{});
    const first = self.base.rand.nextFloat();
    const second = self.base.rand.nextFloat();
    // A null name finds no sound, as an empty one does.
    self.theWorld().playSoundAtEntity(&self.base, name orelse "", volume, (first - second) * 0.2 + 1.0);
}

/// java: EntityLiving.<init>(LWorld;)V
pub fn init(self: *EntityLiving, kind: Entity.Kind, world: ?*World) void {
    self.* = .{};
    Entity.init(&self.base, kind, world);
    self.field_9325_u = @floatCast(java.Math.random() * @as(f64, @as(f32, 0.9)) + @as(f64, @as(f32, 0.1)));
    self.base.prevent_entity_spawning = true;
    self.field_9363_r = @as(f32, @floatCast(java.Math.random() + 1.0)) * 0.01;
    oop.virtual(Entity, "setPosition", &self.base, .{ self.base.pos_x, self.base.pos_y, self.base.pos_z });
    self.field_9365_p = @as(f32, @floatCast(java.Math.random())) * 12398.0;
    self.base.rotation_yaw = @floatCast(java.Math.random() * @as(f64, pi_f) * 2.0);
    self.base.step_height = 0.5;
}

/// java: EntityLiving.entityInit()V
pub fn entityInit(_: *EntityLiving) void {}

/// java: EntityLiving.canEntityBeSeen(LEntity;)Z
pub fn canEntityBeSeen(self: *EntityLiving, other: *Entity) bool {
    const from = Vec3D.createVector(self.base.pos_x, self.base.pos_y + @as(f64, self.eyeHeight()), self.base.pos_z);
    const to = Vec3D.createVector(other.pos_x, other.pos_y + @as(f64, oop.virtual(Entity, "getEyeHeight", other, .{})), other.pos_z);
    return self.theWorld().rayTraceBlocks(from, to) == null;
}

/// java: EntityLiving.getEntityTexture()Ljava/lang/String; (client only)
pub fn getEntityTexture(self: *EntityLiving) ?[]const u8 {
    return self.texture;
}

/// java: EntityLiving.canBeCollidedWith()Z
pub fn canBeCollidedWith(self: *EntityLiving) bool {
    return !self.base.is_dead;
}

/// java: EntityLiving.canBePushed()Z
pub fn canBePushed(self: *EntityLiving) bool {
    return !self.base.is_dead;
}

/// java: EntityLiving.getEyeHeight()F
pub fn getEyeHeight(self: *EntityLiving) f32 {
    return self.base.height * 0.85;
}

/// java: EntityLiving.getTalkInterval()I
pub fn getTalkInterval(_: *EntityLiving) i32 {
    return 80;
}

/// java: EntityLiving.playLivingSound()V
pub fn playLivingSound(self: *EntityLiving) void {
    if (oop.virtual(EntityLiving, "getLivingSound", self, .{})) |name| {
        self.playMobSound(name);
    }
}

/// java: EntityLiving.onEntityUpdate()V
pub fn onEntityUpdate(self: *EntityLiving) void {
    const e = &self.base;
    self.prev_swing_progress = self.swing_progress;
    oop.super(EntityLiving, "onEntityUpdate", self, .{});
    const roll = e.rand.nextIntBound(1000);
    const sound_time = self.living_sound_time;
    self.living_sound_time +%= 1;
    if (roll < sound_time) {
        self.living_sound_time = -%oop.virtual(EntityLiving, "getTalkInterval", self, .{});
        self.playLivingSound();
    }

    if (oop.virtual(Entity, "isEntityAlive", e, .{}) and oop.virtual(Entity, "isEntityInsideOpaqueBlock", e, .{})) {
        _ = self.attack(null, 1);
    }

    if (e.is_immune_to_fire or self.theWorld().isMultiplayerWorld()) {
        e.fire = 0;
    }

    if (oop.virtual(Entity, "isEntityAlive", e, .{}) and oop.virtual(Entity, "isInsideOfMaterial", e, .{Material.water}) and !oop.virtual(EntityLiving, "canBreatheUnderwater", self, .{})) {
        e.air -%= 1;
        if (e.air == -20) {
            e.air = 0;

            for (0..8) |_| {
                const ax = e.rand.nextFloat();
                const dx = ax - e.rand.nextFloat();
                const ay = e.rand.nextFloat();
                const dy = ay - e.rand.nextFloat();
                const az = e.rand.nextFloat();
                const dz = az - e.rand.nextFloat();
                self.theWorld().spawnParticle("bubble", e.pos_x + @as(f64, dx), e.pos_y + @as(f64, dy), e.pos_z + @as(f64, dz), e.motion_x, e.motion_y, e.motion_z);
            }

            _ = self.attack(null, 2);
        }

        e.fire = 0;
    } else {
        e.air = e.max_air;
    }

    self.camera_pitch = self.field_9328_r;
    if (self.attack_time > 0) {
        self.attack_time -= 1;
    }

    if (self.hurt_time > 0) {
        self.hurt_time -= 1;
    }

    if (e.hearts_life > 0) {
        e.hearts_life -= 1;
    }

    if (self.health <= 0) {
        self.death_time +%= 1;
        if (self.death_time > 20) {
            self.onEntityDeath();
            self.setEntityDeadVirtual();

            for (0..20) |_| {
                const dx = e.rand.nextGaussian() * 0.02;
                const dy = e.rand.nextGaussian() * 0.02;
                const dz = e.rand.nextGaussian() * 0.02;
                const x = e.pos_x + @as(f64, e.rand.nextFloat() * e.width * 2.0) - @as(f64, e.width);
                const y = e.pos_y + @as(f64, e.rand.nextFloat() * e.height);
                const z = e.pos_z + @as(f64, e.rand.nextFloat() * e.width * 2.0) - @as(f64, e.width);
                self.theWorld().spawnParticle("explode", x, y, z, dx, dy, dz);
            }
        }
    }

    self.field_9359_x = self.field_9360_w;
    self.prev_render_yaw_offset = self.render_yaw_offset;
    e.prev_rotation_yaw = e.rotation_yaw;
    e.prev_rotation_pitch = e.rotation_pitch;
}

/// java: EntityLiving.spawnExplosionParticle()V
pub fn spawnExplosionParticle(self: *EntityLiving) void {
    const e = &self.base;
    for (0..20) |_| {
        const dx = e.rand.nextGaussian() * 0.02;
        const dy = e.rand.nextGaussian() * 0.02;
        const dz = e.rand.nextGaussian() * 0.02;
        const far: f64 = 10.0;
        const x = e.pos_x + @as(f64, e.rand.nextFloat() * e.width * 2.0) - @as(f64, e.width) - dx * far;
        const y = e.pos_y + @as(f64, e.rand.nextFloat() * e.height) - dy * far;
        const z = e.pos_z + @as(f64, e.rand.nextFloat() * e.width * 2.0) - @as(f64, e.width) - dz * far;
        self.theWorld().spawnParticle("explode", x, y, z, dx, dy, dz);
    }
}

/// java: EntityLiving.updateRidden()V
pub fn updateRidden(self: *EntityLiving) void {
    oop.super(EntityLiving, "updateRidden", self, .{});
    self.field_9362_u = self.field_9361_v;
    self.field_9361_v = 0.0;
}

/// java: EntityLiving.setPositionAndRotation2(DDDFFI)V (client only)
pub fn setPositionAndRotation2(self: *EntityLiving, x: f64, y: f64, z: f64, yaw: f32, pitch: f32, increments: i32) void {
    self.base.y_offset = 0.0;
    self.new_pos_x = x;
    self.new_pos_y = y;
    self.new_pos_z = z;
    self.new_rotation_yaw = yaw;
    self.new_rotation_pitch = pitch;
    self.new_pos_rotation_increments = increments;
}

/// java: EntityLiving.onUpdate()V
pub fn onUpdate(self: *EntityLiving) void {
    const e = &self.base;
    oop.super(EntityLiving, "onUpdate", self, .{});
    oop.virtual(EntityLiving, "onLivingUpdate", self, .{});
    const dx = e.pos_x - e.prev_pos_x;
    const dz = e.pos_z - e.prev_pos_z;
    const distance = MathHelper.sqrtDouble(dx * dx + dz * dz);
    var body = self.render_yaw_offset;
    var walked: f32 = 0.0;
    self.field_9362_u = self.field_9361_v;
    var moving: f32 = 0.0;
    if (!(distance <= 0.05)) {
        moving = 1.0;
        walked = distance * 3.0;
        body = @as(f32, @floatCast(java.Math.atan2(dz, dx))) * 180.0 / pi_f - 90.0;
    }

    if (self.swing_progress > 0.0) {
        body = e.rotation_yaw;
    }

    if (!e.on_ground) {
        moving = 0.0;
    }

    self.field_9361_v += (moving - self.field_9361_v) * 0.3;

    var turn = body - self.render_yaw_offset;
    while (turn < -180.0) : (turn += 360.0) {}
    while (turn >= 180.0) turn -= 360.0;

    self.render_yaw_offset += turn * 0.3;

    var head = e.rotation_yaw - self.render_yaw_offset;
    while (head < -180.0) : (head += 360.0) {}
    while (head >= 180.0) head -= 360.0;

    const backwards = head < -90.0 or head >= 90.0;
    if (head < -75.0) {
        head = -75.0;
    }

    if (head >= 75.0) {
        head = 75.0;
    }

    self.render_yaw_offset = e.rotation_yaw - head;
    if (head * head > 2500.0) {
        self.render_yaw_offset += head * 0.2;
    }

    if (backwards) {
        walked *= -1.0;
    }

    while (e.rotation_yaw - e.prev_rotation_yaw < -180.0) e.prev_rotation_yaw -= 360.0;
    while (e.rotation_yaw - e.prev_rotation_yaw >= 180.0) e.prev_rotation_yaw += 360.0;
    while (self.render_yaw_offset - self.prev_render_yaw_offset < -180.0) self.prev_render_yaw_offset -= 360.0;
    while (self.render_yaw_offset - self.prev_render_yaw_offset >= 180.0) self.prev_render_yaw_offset += 360.0;
    while (e.rotation_pitch - e.prev_rotation_pitch < -180.0) e.prev_rotation_pitch -= 360.0;
    while (e.rotation_pitch - e.prev_rotation_pitch >= 180.0) e.prev_rotation_pitch += 360.0;

    self.field_9360_w += walked;
}

/// java: EntityLiving.setSize(FF)V
pub fn setSize(self: *EntityLiving, width: f32, height: f32) void {
    oop.super(EntityLiving, "setSize", self, .{ width, height });
}

/// java: EntityLiving.heal(I)V
pub fn heal(self: *EntityLiving, amount: i32) void {
    if (self.health > 0) {
        self.health +%= amount;
        if (self.health > 20) {
            self.health = 20;
        }

        self.base.hearts_life = java.int.idiv(self.hearts_halves_life, 2);
    }
}

/// java: EntityLiving.attackEntityFrom(LEntity;I)Z
pub fn attackEntityFrom(self: *EntityLiving, attacker: ?*Entity, damage: i32) bool {
    const e = &self.base;
    if (self.theWorld().isMultiplayerWorld()) return false;
    self.entity_age = 0;
    if (self.health <= 0) return false;

    self.field_704_r = 1.5;
    var fresh = true;
    if (@as(f32, @floatFromInt(e.hearts_life)) > @as(f32, @floatFromInt(self.hearts_halves_life)) / 2.0) {
        if (damage <= self.field_9346_af) return false;

        oop.virtual(EntityLiving, "damageEntity", self, .{damage -% self.field_9346_af});
        self.field_9346_af = damage;
        fresh = false;
    } else {
        self.field_9346_af = damage;
        self.prev_health = self.health;
        e.hearts_life = self.hearts_halves_life;
        oop.virtual(EntityLiving, "damageEntity", self, .{damage});
        self.max_hurt_time = 10;
        self.hurt_time = 10;
    }

    self.attacked_at_yaw = 0.0;
    if (fresh) {
        oop.virtual(World, "func_9425_a", self.theWorld(), .{ e, 2 });
        oop.virtual(Entity, "setBeenAttacked", e, .{});
        if (attacker) |by| {
            var dx = by.pos_x - e.pos_x;
            var dz = by.pos_z - e.pos_z;
            while (dx * dx + dz * dz < 1.0e-4) {
                const ax = java.Math.random();
                dx = (ax - java.Math.random()) * 0.01;
                const az = java.Math.random();
                dz = (az - java.Math.random()) * 0.01;
            }

            self.attacked_at_yaw = @as(f32, @floatCast(java.Math.atan2(dz, dx) * 180.0 / @as(f64, pi_f))) - e.rotation_yaw;
            self.knockBack(by, damage, dx, dz);
        } else {
            self.attacked_at_yaw = @floatFromInt(java.int.d2i(java.Math.random() * 2.0) *% 180);
        }
    }

    if (self.health <= 0) {
        if (fresh) {
            self.playMobSound(oop.virtual(EntityLiving, "getDeathSound", self, .{}));
        }

        oop.virtual(EntityLiving, "onDeath", self, .{attacker});
    } else if (fresh) {
        self.playMobSound(oop.virtual(EntityLiving, "getHurtSound", self, .{}));
    }

    return true;
}

/// java: EntityLiving.performHurtAnimation()V (client only)
pub fn performHurtAnimation(self: *EntityLiving) void {
    self.max_hurt_time = 10;
    self.hurt_time = 10;
    self.attacked_at_yaw = 0.0;
}

/// java: EntityLiving.damageEntity(I)V
pub fn damageEntity(self: *EntityLiving, damage: i32) void {
    self.health -%= damage;
}

/// java: EntityLiving.getSoundVolume()F
pub fn getSoundVolume(_: *EntityLiving) f32 {
    return 1.0;
}

/// java: EntityLiving.getLivingSound()Ljava/lang/String;
pub fn getLivingSound(_: *EntityLiving) ?[]const u8 {
    return null;
}

/// java: EntityLiving.getHurtSound()Ljava/lang/String;
pub fn getHurtSound(_: *EntityLiving) ?[]const u8 {
    return "random.hurt";
}

/// java: EntityLiving.getDeathSound()Ljava/lang/String;
pub fn getDeathSound(_: *EntityLiving) ?[]const u8 {
    return "random.hurt";
}

/// java: EntityLiving.knockBack(LEntity;IDD)V
pub fn knockBack(self: *EntityLiving, _: *Entity, _: i32, dx: f64, dz: f64) void {
    const e = &self.base;
    const length: f64 = MathHelper.sqrtDouble(dx * dx + dz * dz);
    const strength: f64 = @as(f32, 0.4);
    e.motion_x /= 2.0;
    e.motion_y /= 2.0;
    e.motion_z /= 2.0;
    e.motion_x -= dx / length * strength;
    e.motion_y += @as(f64, @as(f32, 0.4));
    e.motion_z -= dz / length * strength;
    if (e.motion_y > @as(f64, @as(f32, 0.4))) {
        e.motion_y = @as(f32, 0.4);
    }
}

/// java: EntityLiving.onDeath(LEntity;)V
pub fn onDeath(self: *EntityLiving, killer: ?*Entity) void {
    if (self.score_value >= 0) {
        if (killer) |by| oop.virtual(Entity, "addToPlayerScore", by, .{ &self.base, self.score_value });
    }

    if (killer) |by| {
        oop.virtual(Entity, "onKillEntity", by, .{self});
    }

    self.unused_flag = true;
    if (!self.theWorld().isMultiplayerWorld()) {
        oop.virtual(EntityLiving, "dropFewItems", self, .{});
    }

    oop.virtual(World, "func_9425_a", self.theWorld(), .{ &self.base, 3 });
}

/// java: EntityLiving.dropFewItems()V
pub fn dropFewItems(self: *EntityLiving) void {
    const id = oop.virtual(EntityLiving, "getDropItemId", self, .{});
    if (id > 0) {
        const count = self.base.rand.nextIntBound(3);

        var i: i32 = 0;
        while (i < count) : (i += 1) {
            _ = self.base.dropItem(id, 1);
        }
    }
}

/// java: EntityLiving.getDropItemId()I
pub fn getDropItemId(self: *EntityLiving) i32 {
    return self.drop_item_id_hook orelse 0;
}

/// java: EntityLiving.fall(F)V
pub fn fall(self: *EntityLiving, distance: f32) void {
    const e = &self.base;
    oop.super(EntityLiving, "fall", self, .{distance});
    const damage = java.int.d2i(java.Math.ceil(distance - 3.0));
    if (damage > 0) {
        _ = self.attack(null, damage);
        const id = self.theWorld().getBlockId(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y - @as(f64, @as(f32, 0.2)) - @as(f64, e.y_offset)), MathHelper.floorDouble(e.pos_z));
        if (id > 0) {
            const sound = Block.blocksList[@intCast(id)].?.step_sound;
            var name: [StepSound.dir_buf_len]u8 = undefined;
            self.theWorld().playSoundAtEntity(e, sound.placeSoundDir(&name), sound.getVolume() * 0.5, sound.getPitch() * (12.0 / 16.0));
        }
    }
}

fn groundFriction(self: *EntityLiving) f32 {
    const e = &self.base;
    var friction: f32 = 0.91;
    if (e.on_ground) {
        friction = @as(f32, 546.0) * @as(f32, 0.1) * @as(f32, 0.1) * @as(f32, 0.1);
        const id = self.theWorld().getBlockId(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.bounding_box.min_y) -% 1, MathHelper.floorDouble(e.pos_z));
        if (id > 0) {
            friction = Block.blocksList[@intCast(id)].?.slipperiness * 0.91;
        }
    }
    return friction;
}

fn moveInLiquid(self: *EntityLiving, strafe: f32, forward: f32, drag: f64) void {
    const e = &self.base;
    const start_y = e.pos_y;
    oop.virtual(Entity, "moveFlying", e, .{ strafe, forward, 0.02 });
    oop.virtual(Entity, "moveEntity", e, .{ e.motion_x, e.motion_y, e.motion_z });
    e.motion_x *= drag;
    e.motion_y *= drag;
    e.motion_z *= drag;
    e.motion_y -= 0.02;
    if (e.is_collided_horizontally and oop.virtual(Entity, "isOffsetPositionInLiquid", e, .{ e.motion_x, e.motion_y + @as(f64, @as(f32, 0.6)) - e.pos_y + start_y, e.motion_z })) {
        e.motion_y = @as(f32, 0.3);
    }
}

/// java: EntityLiving.moveEntityWithHeading(FF)V
pub fn moveEntityWithHeading(self: *EntityLiving, strafe: f32, forward: f32) void {
    const e = &self.base;
    if (self.isInWater()) {
        self.moveInLiquid(strafe, forward, @as(f32, 0.8));
    } else if (self.handleLavaMovement()) {
        self.moveInLiquid(strafe, forward, 0.5);
    } else {
        var friction = self.groundFriction();
        const accel = @as(f32, 0.16277136) / (friction * friction * friction);
        oop.virtual(Entity, "moveFlying", e, .{ strafe, forward, if (e.on_ground) @as(f32, 0.1) * accel else @as(f32, 0.02) });
        friction = self.groundFriction();

        if (oop.virtual(EntityLiving, "isOnLadder", self, .{})) {
            const limit: f32 = 0.15;
            if (e.motion_x < @as(f64, -limit)) {
                e.motion_x = -limit;
            }

            if (e.motion_x > @as(f64, limit)) {
                e.motion_x = limit;
            }

            if (e.motion_z < @as(f64, -limit)) {
                e.motion_z = -limit;
            }

            if (e.motion_z > @as(f64, limit)) {
                e.motion_z = limit;
            }

            e.fall_distance = 0.0;
            if (e.motion_y < -0.15) {
                e.motion_y = -0.15;
            }

            if (oop.virtual(Entity, "isSneaking", e, .{}) and e.motion_y < 0.0) {
                e.motion_y = 0.0;
            }
        }

        oop.virtual(Entity, "moveEntity", e, .{ e.motion_x, e.motion_y, e.motion_z });
        if (e.is_collided_horizontally and oop.virtual(EntityLiving, "isOnLadder", self, .{})) {
            e.motion_y = 0.2;
        }

        e.motion_y -= 0.08;
        e.motion_y *= @as(f32, 0.98);
        e.motion_x *= friction;
        e.motion_z *= friction;
    }

    self.field_705_q = self.field_704_r;
    const dx = e.pos_x - e.prev_pos_x;
    const dz = e.pos_z - e.prev_pos_z;
    var swing = MathHelper.sqrtDouble(dx * dx + dz * dz) * 4.0;
    if (swing > 1.0) {
        swing = 1.0;
    }

    self.field_704_r += (swing - self.field_704_r) * 0.4;
    self.field_703_s += self.field_704_r;
}

/// java: EntityLiving.isOnLadder()Z
pub fn isOnLadder(self: *EntityLiving) bool {
    const x = MathHelper.floorDouble(self.base.pos_x);
    const y = MathHelper.floorDouble(self.base.bounding_box.min_y);
    const z = MathHelper.floorDouble(self.base.pos_z);
    return self.theWorld().getBlockId(x, y, z) == Blocks.id.ladder;
}

/// java: EntityLiving.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityLiving, tag: *NBTTagCompound) void {
    tag.setShort("Health", @truncate(self.health)) catch @panic("OOM");
    tag.setShort("HurtTime", @truncate(self.hurt_time)) catch @panic("OOM");
    tag.setShort("DeathTime", @truncate(self.death_time)) catch @panic("OOM");
    tag.setShort("AttackTime", @truncate(self.attack_time)) catch @panic("OOM");
}

/// java: EntityLiving.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityLiving, tag: *NBTTagCompound) void {
    self.health = tag.getShort("Health");
    if (!tag.hasKey("Health")) {
        self.health = 10;
    }

    self.hurt_time = tag.getShort("HurtTime");
    self.death_time = tag.getShort("DeathTime");
    self.attack_time = tag.getShort("AttackTime");
}

/// java: EntityLiving.isEntityAlive()Z
pub fn isEntityAlive(self: *EntityLiving) bool {
    return !self.base.is_dead and self.health > 0;
}

/// java: EntityLiving.canBreatheUnderwater()Z
pub fn canBreatheUnderwater(_: *EntityLiving) bool {
    return false;
}

/// java: EntityLiving.onLivingUpdate()V
pub fn onLivingUpdate(self: *EntityLiving) void {
    const e = &self.base;
    if (self.new_pos_rotation_increments > 0) {
        const steps: f64 = @floatFromInt(self.new_pos_rotation_increments);
        const x = e.pos_x + (self.new_pos_x - e.pos_x) / steps;
        var y = e.pos_y + (self.new_pos_y - e.pos_y) / steps;
        const z = e.pos_z + (self.new_pos_z - e.pos_z) / steps;

        var turn = self.new_rotation_yaw - @as(f64, e.rotation_yaw);
        while (turn < -180.0) : (turn += 360.0) {}
        while (turn >= 180.0) turn -= 360.0;

        e.rotation_yaw = @floatCast(@as(f64, e.rotation_yaw) + turn / steps);
        e.rotation_pitch = @floatCast(@as(f64, e.rotation_pitch) + (self.new_rotation_pitch - @as(f64, e.rotation_pitch)) / steps);
        self.new_pos_rotation_increments -= 1;
        oop.virtual(Entity, "setPosition", e, .{ x, y, z });
        oop.virtual(Entity, "setRotation", e, .{ e.rotation_yaw, e.rotation_pitch });
        const boxes = self.theWorld().getCollidingBoundingBoxes(e, e.bounding_box.getInsetBoundingBox(1.0 / 32.0, 0.0, 1.0 / 32.0));
        if (boxes.len > 0) {
            var top: f64 = 0.0;
            for (boxes) |box| {
                if (box.max_y > top) {
                    top = box.max_y;
                }
            }

            y += top - e.bounding_box.min_y;
            oop.virtual(Entity, "setPosition", e, .{ x, y, z });
        }
    }

    if (oop.virtual(EntityLiving, "isMovementBlocked", self, .{})) {
        self.is_jumping = false;
        self.move_strafing = 0.0;
        self.move_forward = 0.0;
        self.random_yaw_velocity = 0.0;
    } else if (!self.is_multiplayer_entity) {
        oop.virtual(EntityLiving, "updatePlayerActionState", self, .{});
    }

    const in_water = self.isInWater();
    const in_lava = self.handleLavaMovement();
    if (self.is_jumping) {
        if (in_water) {
            e.motion_y += @as(f64, @as(f32, 0.04));
        } else if (in_lava) {
            e.motion_y += @as(f64, @as(f32, 0.04));
        } else if (e.on_ground) {
            oop.virtual(EntityLiving, "jump", self, .{});
        }
    }

    self.move_strafing *= 0.98;
    self.move_forward *= 0.98;
    self.random_yaw_velocity *= 0.9;
    oop.virtual(EntityLiving, "moveEntityWithHeading", self, .{ self.move_strafing, self.move_forward });
    const near = self.theWorld().getEntitiesWithinAABBExcludingEntity(e, e.bounding_box.expand(@as(f32, 0.2), 0.0, @as(f32, 0.2)));
    for (near) |other| {
        if (oop.virtual(Entity, "canBePushed", other, .{})) {
            oop.virtual(Entity, "applyEntityCollision", other, .{e});
        }
    }
}

/// java: EntityLiving.isMovementBlocked()Z
pub fn isMovementBlocked(self: *EntityLiving) bool {
    return self.health <= 0;
}

/// java: EntityLiving.jump()V
pub fn jump(self: *EntityLiving) void {
    self.base.motion_y = @as(f32, 0.42);
}

/// java: EntityLiving.canDespawn()Z
pub fn canDespawn(_: *EntityLiving) bool {
    return true;
}

/// java: EntityLiving.func_27021_X()V
pub fn despawnEntity(self: *EntityLiving) void {
    const found = self.theWorld().getClosestPlayerToEntity(&self.base, -1.0);
    if (oop.virtual(EntityLiving, "canDespawn", self, .{})) {
        if (found) |player| {
            const other = oop.cast(Entity, player);
            const dx = other.pos_x - self.base.pos_x;
            const dy = other.pos_y - self.base.pos_y;
            const dz = other.pos_z - self.base.pos_z;
            const distance = dx * dx + dy * dy + dz * dz;
            if (distance > 16384.0) {
                self.setEntityDeadVirtual();
            }

            if (self.entity_age > 600 and self.base.rand.nextIntBound(800) == 0) {
                if (distance < 1024.0) {
                    self.entity_age = 0;
                } else {
                    self.setEntityDeadVirtual();
                }
            }
        }
    }
}

/// java: EntityLiving.updatePlayerActionState()V
pub fn updatePlayerActionState(self: *EntityLiving) void {
    const e = &self.base;
    self.entity_age +%= 1;
    _ = self.theWorld().getClosestPlayerToEntity(e, -1.0);
    self.despawnEntity();
    self.move_strafing = 0.0;
    self.move_forward = 0.0;
    const range: f32 = 8.0;
    if (e.rand.nextFloat() < 0.02) {
        if (self.theWorld().getClosestPlayerToEntity(e, range)) |player| {
            self.current_target = oop.cast(Entity, player);
            self.num_ticks_to_chase_target = 10 + e.rand.nextIntBound(20);
        } else {
            self.random_yaw_velocity = (e.rand.nextFloat() - 0.5) * 20.0;
        }
    }

    if (self.current_target) |target| {
        const pitch_speed = oop.virtual(EntityLiving, "getVerticalFaceSpeed", self, .{});
        self.faceEntity(target, 10.0, @floatFromInt(pitch_speed));
        const ticks = self.num_ticks_to_chase_target;
        self.num_ticks_to_chase_target -%= 1;
        if (ticks <= 0 or target.is_dead or target.getDistanceSqToEntity(e) > @as(f64, range * range)) {
            self.current_target = null;
        }
    } else {
        if (e.rand.nextFloat() < 0.05) {
            self.random_yaw_velocity = (e.rand.nextFloat() - 0.5) * 20.0;
        }

        e.rotation_yaw += self.random_yaw_velocity;
        e.rotation_pitch = self.default_pitch;
    }

    const in_water = self.isInWater();
    const in_lava = self.handleLavaMovement();
    if (in_water or in_lava) {
        self.is_jumping = e.rand.nextFloat() < 0.8;
    }
}

/// java: EntityLiving.func_25026_x()I
pub fn getVerticalFaceSpeed(_: *EntityLiving) i32 {
    return 40;
}

/// java: EntityLiving.faceEntity(LEntity;FF)V
pub fn faceEntity(self: *EntityLiving, target: *Entity, yaw_speed: f32, pitch_speed: f32) void {
    const e = &self.base;
    const dx = target.pos_x - e.pos_x;
    const dz = target.pos_z - e.pos_z;
    var dy: f64 = undefined;
    if (oop.instanceOf(EntityLiving, target)) {
        const living = oop.cast(EntityLiving, target);
        dy = e.pos_y + @as(f64, self.eyeHeight()) - (living.base.pos_y + @as(f64, living.eyeHeight()));
    } else {
        dy = (target.bounding_box.min_y + target.bounding_box.max_y) / 2.0 - (e.pos_y + @as(f64, self.eyeHeight()));
    }

    const flat: f64 = MathHelper.sqrtDouble(dx * dx + dz * dz);
    const yaw = @as(f32, @floatCast(java.Math.atan2(dz, dx) * 180.0 / @as(f64, pi_f))) - 90.0;
    const pitch: f32 = @floatCast(-(java.Math.atan2(dy, flat) * 180.0 / @as(f64, pi_f)));
    e.rotation_pitch = -self.updateRotation(e.rotation_pitch, pitch, pitch_speed);
    e.rotation_yaw = self.updateRotation(e.rotation_yaw, yaw, yaw_speed);
}

/// java: EntityLiving.hasCurrentTarget()Z
pub fn hasCurrentTarget(self: *EntityLiving) bool {
    return self.current_target != null;
}

/// java: EntityLiving.getCurrentTarget()LEntity;
pub fn getCurrentTarget(self: *EntityLiving) ?*Entity {
    return self.current_target;
}

/// java: EntityLiving.updateRotation(FFF)F
fn updateRotation(_: *EntityLiving, from: f32, to: f32, limit: f32) f32 {
    var turn = to - from;
    while (turn < -180.0) : (turn += 360.0) {}
    while (turn >= 180.0) turn -= 360.0;

    if (turn > limit) {
        turn = limit;
    }

    if (turn < -limit) {
        turn = -limit;
    }

    return from + turn;
}

/// java: EntityLiving.onEntityDeath()V
pub fn onEntityDeath(_: *EntityLiving) void {}

/// java: EntityLiving.getCanSpawnHere()Z
pub fn getCanSpawnHere(self: *EntityLiving) bool {
    const e = &self.base;
    return self.theWorld().checkIfAABBIsClear(&e.bounding_box) and self.theWorld().getCollidingBoundingBoxes(e, &e.bounding_box).len == 0 and !self.theWorld().getIsAnyLiquid(&e.bounding_box);
}

/// java: EntityLiving.kill()V
pub fn kill(self: *EntityLiving) void {
    _ = self.attack(null, 4);
}

/// java: EntityLiving.getSwingProgress(F)F (client only)
pub fn getSwingProgress(self: *EntityLiving, partial: f32) f32 {
    var delta = self.swing_progress - self.prev_swing_progress;
    if (delta < 0.0) {
        delta += 1.0;
    }

    return self.prev_swing_progress + delta * partial;
}

/// java: EntityLiving.getPosition(F)LVec3D; (client only)
pub fn getPosition(self: *EntityLiving, partial: f32) Vec3D {
    const e = &self.base;
    if (partial == 1.0) {
        return Vec3D.createVector(e.pos_x, e.pos_y, e.pos_z);
    } else {
        const x = e.prev_pos_x + (e.pos_x - e.prev_pos_x) * @as(f64, partial);
        const y = e.prev_pos_y + (e.pos_y - e.prev_pos_y) * @as(f64, partial);
        const z = e.prev_pos_z + (e.pos_z - e.prev_pos_z) * @as(f64, partial);
        return Vec3D.createVector(x, y, z);
    }
}

/// java: EntityLiving.getLookVec()LVec3D;
pub fn getLookVec(self: *EntityLiving) ?Vec3D {
    return oop.virtual(EntityLiving, "getLook", self, .{1.0});
}

/// java: EntityLiving.getLook(F)LVec3D;
pub fn getLook(self: *EntityLiving, partial: f32) Vec3D {
    const e = &self.base;
    var yaw = e.rotation_yaw;
    var pitch = e.rotation_pitch;
    if (partial != 1.0) {
        pitch = e.prev_rotation_pitch + (e.rotation_pitch - e.prev_rotation_pitch) * partial;
        yaw = e.prev_rotation_yaw + (e.rotation_yaw - e.prev_rotation_yaw) * partial;
    }

    const to_radians: f32 = pi_f / 180.0;
    const cos_yaw = MathHelper.cos(-yaw * to_radians - pi_f);
    const sin_yaw = MathHelper.sin(-yaw * to_radians - pi_f);
    const flat = -MathHelper.cos(-pitch * to_radians);
    const up = MathHelper.sin(-pitch * to_radians);
    return Vec3D.createVector(sin_yaw * flat, up, cos_yaw * flat);
}

/// java: EntityLiving.rayTrace(DF)LMovingObjectPosition; (client only)
pub fn rayTrace(self: *EntityLiving, reach: f64, partial: f32) ?MovingObjectPosition {
    const from = self.getPosition(partial);
    const look = oop.virtual(EntityLiving, "getLook", self, .{partial});
    const to = from.addVector(look.x_coord * reach, look.y_coord * reach, look.z_coord * reach);
    return self.theWorld().rayTraceBlocks(from, to);
}

/// java: EntityLiving.getMaxSpawnedInChunk()I
pub fn getMaxSpawnedInChunk(_: *EntityLiving) i32 {
    return 4;
}

/// java: EntityLiving.getHeldItem()LItemStack; (client only)
pub fn getHeldItem(self: *EntityLiving) ?*ItemStack {
    return self.held_item_hook;
}

/// java: EntityLiving.handleHealthUpdate(B)V (client only)
pub fn handleHealthUpdate(self: *EntityLiving, status: i8) void {
    if (status == 2) {
        self.field_704_r = 1.5;
        self.base.hearts_life = self.hearts_halves_life;
        self.max_hurt_time = 10;
        self.hurt_time = 10;
        self.attacked_at_yaw = 0.0;
        self.playMobSound(oop.virtual(EntityLiving, "getHurtSound", self, .{}));
        _ = self.attack(null, 0);
    } else if (status == 3) {
        self.playMobSound(oop.virtual(EntityLiving, "getDeathSound", self, .{}));
        self.health = 0;
        oop.virtual(EntityLiving, "onDeath", self, .{null});
    } else {
        oop.super(EntityLiving, "handleHealthUpdate", self, .{status});
    }
}

/// java: EntityLiving.isPlayerSleeping()Z
pub fn isPlayerSleeping(_: *EntityLiving) bool {
    return false;
}

/// java: EntityLiving.getItemIcon(LItemStack;)I (client only)
pub fn getItemIcon(_: *EntityLiving, stack: *ItemStack) i32 {
    return stack.getIconIndex();
}
