const java = @import("java");
const oop = java.oop;

const Items = @import("../item/Items.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityMob = @import("EntityMob.zig");

const EntityZombie = @This();

pub const Base = EntityMob;

base: EntityMob = .{},

pub fn initSuper(self: *EntityZombie, kind: Entity.Kind, world: ?*World) void {
    self.base.initSuper(kind, world);
    const living = oop.cast(EntityLiving, self);
    living.texture = "/mob/zombie.png";
    living.move_speed = 0.5;
    self.base.attack_strength = 5;
}

/// java: EntityZombie.<init>(LWorld;)V
pub fn init(world: *World) *EntityZombie {
    const self = world.gpa.create(EntityZombie) catch @panic("OOM");
    self.* = .{};
    self.initSuper(.zombie, world);
    oop.cast(Entity, self).kind = .zombie;
    return self;
}

pub fn destroy(self: *EntityZombie) void {
    const gpa = oop.cast(Entity, self).gpa;
    self.base.base.deinit();
    gpa.destroy(self);
}

/// java: EntityZombie.onLivingUpdate()V
pub fn onLivingUpdate(self: *EntityZombie) void {
    const e = oop.cast(Entity, self);
    const world = e.world_obj.?;
    if (world.isDaytime()) {
        const brightness = oop.virtual(Entity, "getEntityBrightness", e, .{1.0});
        if (brightness > 0.5 and world.canBlockSeeTheSky(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y), MathHelper.floorDouble(e.pos_z)) and e.rand.nextFloat() * 30.0 < (brightness - 0.4) * 2.0) {
            e.fire = 300;
        }
    }

    oop.super(EntityZombie, "onLivingUpdate", self, .{});
}

/// java: EntityZombie.getLivingSound()Ljava/lang/String;
pub fn getLivingSound(_: *EntityZombie) ?[]const u8 {
    return "mob.zombie";
}

/// java: EntityZombie.getHurtSound()Ljava/lang/String;
pub fn getHurtSound(_: *EntityZombie) ?[]const u8 {
    return "mob.zombiehurt";
}

/// java: EntityZombie.getDeathSound()Ljava/lang/String;
pub fn getDeathSound(_: *EntityZombie) ?[]const u8 {
    return "mob.zombiedeath";
}

/// java: EntityZombie.getDropItemId()I
pub fn getDropItemId(_: *EntityZombie) i32 {
    return Items.id.feather;
}
