const java = @import("java");
const oop = java.oop;

const Blocks = @import("../block/Blocks.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityCreature = @import("EntityCreature.zig");

const EntityAnimal = @This();

pub const Base = EntityCreature;

base: EntityCreature = .{},

/// java: EntityAnimal.<init>(LWorld;)V
pub fn init(self: *EntityAnimal, kind: Entity.Kind, world: ?*World) void {
    self.base.init(kind, world);
}

/// java: EntityAnimal.getBlockPathWeight(III)F
pub fn getBlockPathWeight(self: *EntityAnimal, x: i32, y: i32, z: i32) f32 {
    const world = oop.cast(Entity, self).world_obj.?;
    return if (world.getBlockId(x, y -% 1, z) == Blocks.id.grass) 10.0 else world.getLightBrightness(x, y, z) - 0.5;
}

/// java: EntityAnimal.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityAnimal, tag: *NBTTagCompound) void {
    oop.super(EntityAnimal, "writeEntityToNBT", self, .{tag});
}

/// java: EntityAnimal.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityAnimal, tag: *NBTTagCompound) void {
    oop.super(EntityAnimal, "readEntityFromNBT", self, .{tag});
}

/// java: EntityAnimal.getCanSpawnHere()Z
pub fn getCanSpawnHere(self: *EntityAnimal) bool {
    const e = oop.cast(Entity, self);
    const world = e.world_obj.?;
    const x = MathHelper.floorDouble(e.pos_x);
    const y = MathHelper.floorDouble(e.bounding_box.min_y);
    const z = MathHelper.floorDouble(e.pos_z);
    return world.getBlockId(x, y -% 1, z) == Blocks.id.grass and world.getFullBlockLightValue(x, y, z) > 8 and oop.super(EntityAnimal, "getCanSpawnHere", self, .{});
}

/// java: EntityAnimal.getTalkInterval()I
pub fn getTalkInterval(_: *EntityAnimal) i32 {
    return 120;
}
