const java = @import("java");
const oop = java.oop;

const Items = @import("../item/Items.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityMob = @import("EntityMob.zig");

const EntitySpider = @This();

pub const Base = EntityMob;

base: EntityMob = .{},

/// java: EntitySpider.<init>(LWorld;)V
pub fn init(world: *World) *EntitySpider {
    const self = world.gpa.create(EntitySpider) catch @panic("OOM");
    self.* = .{};
    self.base.initSuper(.spider, world);
    oop.cast(Entity, self).kind = .spider;
    const living = self.asLiving();
    living.texture = "/mob/spider.png";
    oop.virtual(Entity, "setSize", &living.base, .{ 1.4, 0.9 });
    living.move_speed = 0.8;
    return self;
}

pub fn destroy(self: *EntitySpider) void {
    const gpa = self.asEntity().gpa;
    self.base.base.deinit();
    gpa.destroy(self);
}

fn asLiving(self: *EntitySpider) *EntityLiving {
    return oop.cast(EntityLiving, self);
}

fn asEntity(self: *EntitySpider) *Entity {
    return oop.cast(Entity, self);
}

/// java: EntitySpider.getMountedYOffset()D
pub fn getMountedYOffset(self: *EntitySpider) f64 {
    return @as(f64, self.asEntity().height) * 0.75 - 0.5;
}

/// java: EntitySpider.canTriggerWalking()Z
pub fn canTriggerWalking(_: *EntitySpider) bool {
    return false;
}

/// java: EntitySpider.findPlayerToAttack()LEntity;
pub fn findPlayerToAttack(self: *EntitySpider) ?*Entity {
    const e = self.asEntity();
    const brightness = oop.virtual(Entity, "getEntityBrightness", e, .{1.0});
    if (brightness < 0.5) {
        const range: f64 = 16.0;
        const player = e.world_obj.?.getClosestPlayerToEntity(e, range) orelse return null;
        return oop.cast(Entity, player);
    } else {
        return null;
    }
}

/// java: EntitySpider.getLivingSound()Ljava/lang/String;
pub fn getLivingSound(_: *EntitySpider) ?[]const u8 {
    return "mob.spider";
}

/// java: EntitySpider.getHurtSound()Ljava/lang/String;
pub fn getHurtSound(_: *EntitySpider) ?[]const u8 {
    return "mob.spider";
}

/// java: EntitySpider.getDeathSound()Ljava/lang/String;
pub fn getDeathSound(_: *EntitySpider) ?[]const u8 {
    return "mob.spiderdeath";
}

/// java: EntitySpider.attackEntity(LEntity;F)V
pub fn attackEntity(self: *EntitySpider, target: *Entity, distance: f32) void {
    const e = self.asEntity();
    const brightness = oop.virtual(Entity, "getEntityBrightness", e, .{1.0});
    if (brightness > 0.5 and e.rand.nextIntBound(100) == 0) {
        self.base.base.player_to_attack = null;
    } else {
        if (distance > 2.0 and distance < 6.0 and e.rand.nextIntBound(10) == 0) {
            if (e.on_ground) {
                const dx = target.pos_x - e.pos_x;
                const dz = target.pos_z - e.pos_z;
                const length = MathHelper.sqrtDouble(dx * dx + dz * dz);
                e.motion_x = dx / @as(f64, length) * 0.5 * @as(f64, @as(f32, 0.8)) + e.motion_x * @as(f64, @as(f32, 0.2));
                e.motion_z = dz / @as(f64, length) * 0.5 * @as(f64, @as(f32, 0.8)) + e.motion_z * @as(f64, @as(f32, 0.2));
                e.motion_y = @as(f64, @as(f32, 0.4));
            }
        } else {
            oop.super(EntitySpider, "attackEntity", self, .{ target, distance });
        }
    }
}

/// java: EntitySpider.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntitySpider, tag: *NBTTagCompound) void {
    oop.super(EntitySpider, "writeEntityToNBT", self, .{tag});
}

/// java: EntitySpider.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntitySpider, tag: *NBTTagCompound) void {
    oop.super(EntitySpider, "readEntityFromNBT", self, .{tag});
}

/// java: EntitySpider.getDropItemId()I
pub fn getDropItemId(_: *EntitySpider) i32 {
    return Items.id.silk;
}

/// java: EntitySpider.isOnLadder()Z
pub fn isOnLadder(self: *EntitySpider) bool {
    return self.asEntity().is_collided_horizontally;
}
