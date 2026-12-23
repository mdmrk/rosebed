const java = @import("java");
const oop = java.oop;

const Items = @import("../item/Items.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const StatBase = @import("../stats/StatBase.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityAnimal = @import("EntityAnimal.zig");
const EntityLightningBolt = @import("EntityLightningBolt.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityPigZombie = @import("EntityPigZombie.zig");
const EntityPlayer = @import("EntityPlayer.zig");

const EntityPig = @This();

pub const Base = EntityAnimal;

// TODO(port: stats)
const AchievementList = struct {
    var flyPig: ?*StatBase = null;
};

base: EntityAnimal = .{},

/// java: EntityPig.<init>(LWorld;)V
pub fn init(world: *World) *EntityPig {
    const self = world.gpa.create(EntityPig) catch @panic("OOM");
    self.* = .{};
    self.base.init(.pig, world);
    const living = self.asLiving();
    living.texture = "/mob/pig.png";
    oop.virtual(Entity, "setSize", &living.base, .{ 0.9, 0.9 });
    return self;
}

pub fn destroy(self: *EntityPig) void {
    const gpa = self.asEntity().gpa;
    self.base.base.deinit();
    gpa.destroy(self);
}

fn asLiving(self: *EntityPig) *EntityLiving {
    return &self.base.base.base;
}

fn asEntity(self: *EntityPig) *Entity {
    return &self.base.base.base.base;
}

/// java: EntityPig.entityInit()V
pub fn entityInit(self: *EntityPig) void {
    const e = self.asEntity();
    e.data_watcher.addObject(e.gpa, 16, .{ .byte = 0 }) catch @panic("OOM");
}

/// java: EntityPig.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityPig, tag: *NBTTagCompound) void {
    oop.super(EntityPig, "writeEntityToNBT", self, .{tag});
    tag.setBoolean("Saddle", self.getSaddled()) catch @panic("OOM");
}

/// java: EntityPig.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityPig, tag: *NBTTagCompound) void {
    oop.super(EntityPig, "readEntityFromNBT", self, .{tag});
    self.setSaddled(tag.getBoolean("Saddle"));
}

/// java: EntityPig.getLivingSound()Ljava/lang/String;
pub fn getLivingSound(_: *EntityPig) ?[]const u8 {
    return "mob.pig";
}

/// java: EntityPig.getHurtSound()Ljava/lang/String;
pub fn getHurtSound(_: *EntityPig) ?[]const u8 {
    return "mob.pig";
}

/// java: EntityPig.getDeathSound()Ljava/lang/String;
pub fn getDeathSound(_: *EntityPig) ?[]const u8 {
    return "mob.pigdeath";
}

/// java: EntityPig.interact(LEntityPlayer;)Z
pub fn interact(self: *EntityPig, player: *EntityPlayer) bool {
    const e = self.asEntity();
    const rider = oop.cast(Entity, player);
    if (!self.getSaddled() or e.world_obj.?.multiplayer_world or e.ridden_by_entity != null and e.ridden_by_entity != rider) {
        return false;
    } else {
        oop.virtual(Entity, "mountEntity", rider, .{e});
        return true;
    }
}

/// java: EntityPig.getDropItemId()I
pub fn getDropItemId(self: *EntityPig) i32 {
    return if (self.asEntity().fire > 0) Items.id.porkCooked else Items.id.porkRaw;
}

/// java: EntityPig.getSaddled()Z
pub fn getSaddled(self: *EntityPig) bool {
    return (self.asEntity().data_watcher.getWatchableObjectByte(16) & 1) != 0;
}

/// java: EntityPig.setSaddled(Z)V
pub fn setSaddled(self: *EntityPig, saddled: bool) void {
    const e = self.asEntity();
    if (saddled) {
        e.data_watcher.updateObject(e.gpa, 16, .{ .byte = 1 }) catch @panic("OOM");
    } else {
        e.data_watcher.updateObject(e.gpa, 16, .{ .byte = 0 }) catch @panic("OOM");
    }
}

/// java: EntityPig.onStruckByLightning(LEntityLightningBolt;)V
pub fn onStruckByLightning(self: *EntityPig, _: ?*EntityLightningBolt) void {
    const e = self.asEntity();
    const world = e.world_obj.?;
    if (!world.multiplayer_world) {
        const zombie = oop.cast(Entity, EntityPigZombie.init(world));
        zombie.setLocationAndAngles(e.pos_x, e.pos_y, e.pos_z, e.rotation_yaw, e.rotation_pitch);
        _ = world.entityJoinedWorld(zombie);
        oop.virtual(Entity, "setEntityDead", e, .{});
    }
}

/// java: EntityPig.fall(F)V
pub fn fall(self: *EntityPig, distance: f32) void {
    oop.super(EntityPig, "fall", self, .{distance});
    if (distance > 5.0) {
        if (self.asEntity().ridden_by_entity) |rider| {
            if (oop.instanceOf(EntityPlayer, rider)) {
                oop.virtual(EntityPlayer, "triggerAchievement", oop.cast(EntityPlayer, rider), .{AchievementList.flyPig});
            }
        }
    }
}
