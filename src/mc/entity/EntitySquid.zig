const java = @import("java");
const oop = java.oop;

const Material = @import("../block/Material.zig");
const Items = @import("../item/Items.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityPlayer = @import("EntityPlayer.zig");
const EntityWaterMob = @import("EntityWaterMob.zig");

const EntitySquid = @This();

pub const Base = EntityWaterMob;

const pi_f: f32 = @floatCast(java.Math.PI);

base: EntityWaterMob = .{},
field_21089_a: f32 = 0.0,
field_21088_b: f32 = 0.0,
field_21087_c: f32 = 0.0,
field_21086_f: f32 = 0.0,
field_21085_g: f32 = 0.0,
field_21084_h: f32 = 0.0,
field_21083_i: f32 = 0.0,
field_21082_j: f32 = 0.0,
random_motion_speed: f32 = 0.0,
field_21080_l: f32 = 0.0,
field_21079_m: f32 = 0.0,
random_motion_vec_x: f32 = 0.0,
random_motion_vec_y: f32 = 0.0,
random_motion_vec_z: f32 = 0.0,

/// java: EntitySquid.<init>(LWorld;)V
pub fn init(world: *World) *EntitySquid {
    const self = world.gpa.create(EntitySquid) catch @panic("OOM");
    self.* = .{};
    self.base.init(.squid, world);
    const living = self.asLiving();
    living.texture = "/mob/squid.png";
    oop.virtual(Entity, "setSize", &living.base, .{ 0.95, 0.95 });
    self.field_21080_l = 1.0 / (living.base.rand.nextFloat() + 1.0) * 0.2;
    return self;
}

pub fn destroy(self: *EntitySquid) void {
    const gpa = self.asEntity().gpa;
    self.base.base.deinit();
    gpa.destroy(self);
}

fn asLiving(self: *EntitySquid) *EntityLiving {
    return oop.cast(EntityLiving, self);
}

fn asEntity(self: *EntitySquid) *Entity {
    return oop.cast(Entity, self);
}

/// java: EntitySquid.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntitySquid, tag: *NBTTagCompound) void {
    oop.super(EntitySquid, "writeEntityToNBT", self, .{tag});
}

/// java: EntitySquid.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntitySquid, tag: *NBTTagCompound) void {
    oop.super(EntitySquid, "readEntityFromNBT", self, .{tag});
}

/// java: EntitySquid.getLivingSound()Ljava/lang/String;
pub fn getLivingSound(_: *EntitySquid) ?[]const u8 {
    return null;
}

/// java: EntitySquid.getHurtSound()Ljava/lang/String;
pub fn getHurtSound(_: *EntitySquid) ?[]const u8 {
    return null;
}

/// java: EntitySquid.getDeathSound()Ljava/lang/String;
pub fn getDeathSound(_: *EntitySquid) ?[]const u8 {
    return null;
}

/// java: EntitySquid.getSoundVolume()F
pub fn getSoundVolume(_: *EntitySquid) f32 {
    return 0.4;
}

/// java: EntitySquid.getDropItemId()I
pub fn getDropItemId(_: *EntitySquid) i32 {
    return 0;
}

/// java: EntitySquid.dropFewItems()V
pub fn dropFewItems(self: *EntitySquid) void {
    const e = self.asEntity();
    const count = e.rand.nextIntBound(3) + 1;

    var i: i32 = 0;
    while (i < count) : (i += 1) {
        _ = e.entityDropItem(.init(Items.id.dyePowder, 1, 0), 0.0);
    }
}

/// java: EntitySquid.interact(LEntityPlayer;)Z
pub fn interact(_: *EntitySquid, _: *EntityPlayer) bool {
    return false;
}

/// java: EntitySquid.isInWater()Z
pub fn isInWater(self: *EntitySquid) bool {
    const e = self.asEntity();
    return e.world_obj.?.handleMaterialAcceleration(e.bounding_box.expand(0.0, @as(f64, @as(f32, -0.6)), 0.0), Material.water, e);
}

/// java: EntitySquid.onLivingUpdate()V
pub fn onLivingUpdate(self: *EntitySquid) void {
    oop.super(EntitySquid, "onLivingUpdate", self, .{});
    const living = self.asLiving();
    const e = self.asEntity();
    self.field_21088_b = self.field_21089_a;
    self.field_21086_f = self.field_21087_c;
    self.field_21084_h = self.field_21085_g;
    self.field_21082_j = self.field_21083_i;
    self.field_21085_g += self.field_21080_l;
    if (self.field_21085_g > pi_f * 2.0) {
        self.field_21085_g -= pi_f * 2.0;
        if (e.rand.nextIntBound(10) == 0) {
            self.field_21080_l = 1.0 / (e.rand.nextFloat() + 1.0) * 0.2;
        }
    }

    if (oop.virtual(Entity, "isInWater", e, .{})) {
        var value: f32 = undefined;
        if (self.field_21085_g < pi_f) {
            value = self.field_21085_g / pi_f;
            self.field_21083_i = MathHelper.sin(value * value * pi_f) * pi_f * 0.25;
            if (@as(f64, value) > 0.75) {
                self.random_motion_speed = 1.0;
                self.field_21079_m = 1.0;
            } else {
                self.field_21079_m *= 0.8;
            }
        } else {
            self.field_21083_i = 0.0;
            self.random_motion_speed *= 0.9;
            self.field_21079_m *= 0.99;
        }

        if (!living.is_multiplayer_entity) {
            e.motion_x = @as(f64, self.random_motion_vec_x * self.random_motion_speed);
            e.motion_y = @as(f64, self.random_motion_vec_y * self.random_motion_speed);
            e.motion_z = @as(f64, self.random_motion_vec_z * self.random_motion_speed);
        }

        value = MathHelper.sqrtDouble(e.motion_x * e.motion_x + e.motion_z * e.motion_z);
        living.render_yaw_offset += (-@as(f32, @floatCast(java.Math.atan2(e.motion_x, e.motion_z))) * 180.0 / pi_f - living.render_yaw_offset) * 0.1;
        e.rotation_yaw = living.render_yaw_offset;
        self.field_21087_c += pi_f * self.field_21079_m * 1.5;
        self.field_21089_a += (-@as(f32, @floatCast(java.Math.atan2(@as(f64, value), e.motion_y))) * 180.0 / pi_f - self.field_21089_a) * 0.1;
    } else {
        self.field_21083_i = MathHelper.abs(MathHelper.sin(self.field_21085_g)) * pi_f * 0.25;
        if (!living.is_multiplayer_entity) {
            e.motion_x = 0.0;
            e.motion_y -= 0.08;
            e.motion_y *= @as(f64, @as(f32, 0.98));
            e.motion_z = 0.0;
        }

        self.field_21089_a = @floatCast(@as(f64, self.field_21089_a) + @as(f64, -90.0 - self.field_21089_a) * 0.02);
    }
}

/// java: EntitySquid.moveEntityWithHeading(FF)V
pub fn moveEntityWithHeading(self: *EntitySquid, _: f32, _: f32) void {
    const e = self.asEntity();
    e.moveEntity(e.motion_x, e.motion_y, e.motion_z);
}

/// java: EntitySquid.updatePlayerActionState()V
pub fn updatePlayerActionState(self: *EntitySquid) void {
    const e = self.asEntity();
    if (e.rand.nextIntBound(50) == 0 or !e.in_water or self.random_motion_vec_x == 0.0 and self.random_motion_vec_y == 0.0 and self.random_motion_vec_z == 0.0) {
        const angle = e.rand.nextFloat() * pi_f * 2.0;
        self.random_motion_vec_x = MathHelper.cos(angle) * 0.2;
        self.random_motion_vec_y = -0.1 + e.rand.nextFloat() * 0.2;
        self.random_motion_vec_z = MathHelper.sin(angle) * 0.2;
    }

    self.asLiving().despawnEntity();
}
