const java = @import("java");
const oop = java.oop;

const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");

const EntityTNTPrimed = @This();

pub const Base = Entity;

const pi_f: f32 = @floatCast(java.Math.PI);

base: Entity,
fuse: i32 = 0,

/// java: EntityTNTPrimed.<init>(LWorld;)V
pub fn initWorld(world: *World) *EntityTNTPrimed {
    const self = world.gpa.create(EntityTNTPrimed) catch @panic("OOM");
    self.* = .{ .base = undefined };
    Entity.init(&self.base, .tnt_primed, world);
    self.fuse = 0;
    self.base.prevent_entity_spawning = true;
    self.base.setSize(0.98, 0.98);
    self.base.y_offset = self.base.height / 2.0;
    return self;
}

/// java: EntityTNTPrimed.<init>(LWorld;DDD)V
pub fn initAt(world: *World, x: f64, y: f64, z: f64) *EntityTNTPrimed {
    const self = initWorld(world);
    const e = &self.base;
    e.setPosition(x, y, z);
    const angle: f32 = @floatCast(java.Math.random() * @as(f64, pi_f) * 2.0);
    e.motion_x = -MathHelper.sin(angle * pi_f / 180.0) * 0.02;
    e.motion_y = @as(f32, 0.2);
    e.motion_z = -MathHelper.cos(angle * pi_f / 180.0) * 0.02;
    self.fuse = 80;
    e.prev_pos_x = x;
    e.prev_pos_y = y;
    e.prev_pos_z = z;
    return self;
}

pub fn destroy(self: *EntityTNTPrimed) void {
    const gpa = self.base.gpa;
    self.base.deinit();
    gpa.destroy(self);
}

/// java: EntityTNTPrimed.entityInit()V
pub fn entityInit(_: *EntityTNTPrimed) void {}

/// java: EntityTNTPrimed.canTriggerWalking()Z
pub fn canTriggerWalking(_: *EntityTNTPrimed) bool {
    return false;
}

/// java: EntityTNTPrimed.canBeCollidedWith()Z
pub fn canBeCollidedWith(self: *EntityTNTPrimed) bool {
    return !self.base.is_dead;
}

/// java: EntityTNTPrimed.onUpdate()V
pub fn onUpdate(self: *EntityTNTPrimed) void {
    const e = &self.base;
    e.prev_pos_x = e.pos_x;
    e.prev_pos_y = e.pos_y;
    e.prev_pos_z = e.pos_z;
    e.motion_y -= @as(f64, @as(f32, 0.04));
    oop.virtual(Entity, "moveEntity", e, .{ e.motion_x, e.motion_y, e.motion_z });
    e.motion_x *= @as(f64, @as(f32, 0.98));
    e.motion_y *= @as(f64, @as(f32, 0.98));
    e.motion_z *= @as(f64, @as(f32, 0.98));
    if (e.on_ground) {
        e.motion_x *= @as(f64, @as(f32, 0.7));
        e.motion_z *= @as(f64, @as(f32, 0.7));
        e.motion_y *= -0.5;
    }

    const fuse = self.fuse;
    self.fuse -%= 1;
    if (fuse <= 0) {
        if (!e.world_obj.?.multiplayer_world) {
            oop.virtual(Entity, "setEntityDead", e, .{});
            self.explode();
        } else {
            oop.virtual(Entity, "setEntityDead", e, .{});
        }
    } else {
        e.world_obj.?.spawnParticle("smoke", e.pos_x, e.pos_y + 0.5, e.pos_z, 0.0, 0.0, 0.0);
    }
}

/// java: EntityTNTPrimed.explode()V
fn explode(self: *EntityTNTPrimed) void {
    const power: f32 = 4.0;
    self.base.world_obj.?.createExplosion(null, self.base.pos_x, self.base.pos_y, self.base.pos_z, power);
}

/// java: EntityTNTPrimed.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityTNTPrimed, tag: *NBTTagCompound) void {
    tag.setByte("Fuse", java.int.i2b(self.fuse)) catch @panic("OOM");
}

/// java: EntityTNTPrimed.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityTNTPrimed, tag: *NBTTagCompound) void {
    self.fuse = tag.getByte("Fuse");
}

/// java: EntityTNTPrimed.getShadowSize()F (client only)
pub fn getShadowSize(_: *EntityTNTPrimed) f32 {
    return 0.0;
}
