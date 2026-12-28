const java = @import("java");
const oop = java.oop;

const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityMob = @import("EntityMob.zig");

const EntityGiantZombie = @This();

pub const Base = EntityMob;

base: EntityMob = .{},

/// java: EntityGiantZombie.<init>(LWorld;)V
pub fn init(world: *World) *EntityGiantZombie {
    const self = world.gpa.create(EntityGiantZombie) catch @panic("OOM");
    self.* = .{};
    self.base.initSuper(.giant_zombie, world);
    oop.cast(Entity, self).kind = .giant_zombie;
    const living = oop.cast(EntityLiving, self);
    const e = &living.base;
    living.texture = "/mob/zombie.png";
    living.move_speed = 0.5;
    self.base.attack_strength = 50;
    living.health *%= 10;
    e.y_offset *= 6.0;
    oop.virtual(Entity, "setSize", e, .{ e.width * 6.0, e.height * 6.0 });
    return self;
}

pub fn destroy(self: *EntityGiantZombie) void {
    const gpa = oop.cast(Entity, self).gpa;
    self.base.base.deinit();
    gpa.destroy(self);
}

/// java: EntityGiantZombie.getBlockPathWeight(III)F
pub fn getBlockPathWeight(self: *EntityGiantZombie, x: i32, y: i32, z: i32) f32 {
    return oop.cast(Entity, self).world_obj.?.getLightBrightness(x, y, z) - 0.5;
}
