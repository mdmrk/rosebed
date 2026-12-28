const java = @import("java");
const oop = java.oop;

const Items = @import("../item/Items.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityAnimal = @import("EntityAnimal.zig");
const EntityLiving = @import("EntityLiving.zig");

const EntityChicken = @This();

pub const Base = EntityAnimal;

base: EntityAnimal = .{},
field_753_a: bool = false,
field_752_b: f32 = 0.0,
dest_pos: f32 = 0.0,
field_757_d: f32 = 0,
field_756_e: f32 = 0,
field_755_h: f32 = 1.0,
time_until_next_egg: i32 = 0,

/// java: EntityChicken.<init>(LWorld;)V
pub fn init(world: *World) *EntityChicken {
    const self = world.gpa.create(EntityChicken) catch @panic("OOM");
    self.* = .{};
    self.base.init(.chicken, world);
    const living = oop.cast(EntityLiving, self);
    const e = &living.base;
    living.texture = "/mob/chicken.png";
    oop.virtual(Entity, "setSize", e, .{ 0.3, 0.4 });
    living.health = 4;
    self.time_until_next_egg = e.rand.nextIntBound(6000) + 6000;
    return self;
}

pub fn destroy(self: *EntityChicken) void {
    const gpa = oop.cast(Entity, self).gpa;
    self.base.base.deinit();
    gpa.destroy(self);
}

/// java: EntityChicken.onLivingUpdate()V
pub fn onLivingUpdate(self: *EntityChicken) void {
    oop.super(EntityChicken, "onLivingUpdate", self, .{});
    const e = oop.cast(Entity, self);
    self.field_756_e = self.field_752_b;
    self.field_757_d = self.dest_pos;
    self.dest_pos = @floatCast(@as(f64, self.dest_pos) + @as(f64, if (e.on_ground) -1.0 else 4.0) * 0.3);
    if (self.dest_pos < 0.0) {
        self.dest_pos = 0.0;
    }

    if (self.dest_pos > 1.0) {
        self.dest_pos = 1.0;
    }

    if (!e.on_ground and self.field_755_h < 1.0) {
        self.field_755_h = 1.0;
    }

    self.field_755_h = @floatCast(@as(f64, self.field_755_h) * 0.9);
    if (!e.on_ground and e.motion_y < 0.0) {
        e.motion_y *= 0.6;
    }

    self.field_752_b += self.field_755_h * 2.0;
    const world = e.world_obj.?;
    if (world.multiplayer_world) return;
    self.time_until_next_egg -%= 1;
    if (self.time_until_next_egg <= 0) {
        const first = e.rand.nextFloat();
        const second = e.rand.nextFloat();
        world.playSoundAtEntity(e, "mob.chickenplop", 1.0, (first - second) * 0.2 + 1.0);
        _ = e.dropItem(Items.id.egg, 1);
        self.time_until_next_egg = e.rand.nextIntBound(6000) + 6000;
    }
}

/// java: EntityChicken.fall(F)V
pub fn fall(_: *EntityChicken, _: f32) void {}

/// java: EntityChicken.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityChicken, tag: *NBTTagCompound) void {
    oop.super(EntityChicken, "writeEntityToNBT", self, .{tag});
}

/// java: EntityChicken.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityChicken, tag: *NBTTagCompound) void {
    oop.super(EntityChicken, "readEntityFromNBT", self, .{tag});
}

/// java: EntityChicken.getLivingSound()Ljava/lang/String;
pub fn getLivingSound(_: *EntityChicken) ?[]const u8 {
    return "mob.chicken";
}

/// java: EntityChicken.getHurtSound()Ljava/lang/String;
pub fn getHurtSound(_: *EntityChicken) ?[]const u8 {
    return "mob.chickenhurt";
}

/// java: EntityChicken.getDeathSound()Ljava/lang/String;
pub fn getDeathSound(_: *EntityChicken) ?[]const u8 {
    return "mob.chickenhurt";
}

/// java: EntityChicken.getDropItemId()I
pub fn getDropItemId(_: *EntityChicken) i32 {
    return Items.id.feather;
}
