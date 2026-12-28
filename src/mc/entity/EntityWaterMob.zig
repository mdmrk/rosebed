const java = @import("java");
const oop = java.oop;

const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityCreature = @import("EntityCreature.zig");

const EntityWaterMob = @This();

pub const Base = EntityCreature;

base: EntityCreature = .{},

/// java: EntityWaterMob.<init>(LWorld;)V
pub fn init(self: *EntityWaterMob, kind: Entity.Kind, world: ?*World) void {
    self.base.init(kind, world);
}

/// java: EntityWaterMob.canBreatheUnderwater()Z
pub fn canBreatheUnderwater(_: *EntityWaterMob) bool {
    return true;
}

/// java: EntityWaterMob.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityWaterMob, tag: *NBTTagCompound) void {
    oop.super(EntityWaterMob, "writeEntityToNBT", self, .{tag});
}

/// java: EntityWaterMob.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityWaterMob, tag: *NBTTagCompound) void {
    oop.super(EntityWaterMob, "readEntityFromNBT", self, .{tag});
}

/// java: EntityWaterMob.getCanSpawnHere()Z
pub fn getCanSpawnHere(self: *EntityWaterMob) bool {
    const e = oop.cast(Entity, self);
    return e.world_obj.?.checkIfAABBIsClear(&e.bounding_box);
}

/// java: EntityWaterMob.getTalkInterval()I
pub fn getTalkInterval(_: *EntityWaterMob) i32 {
    return 120;
}
