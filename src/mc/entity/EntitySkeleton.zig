const java = @import("java");
const oop = java.oop;

const ItemStack = @import("../item/ItemStack.zig");
const Items = @import("../item/Items.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityArrow = @import("EntityArrow.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityMob = @import("EntityMob.zig");

const EntitySkeleton = @This();

pub const Base = EntityMob;

const pi_f: f32 = @floatCast(java.Math.PI);

base: EntityMob = .{},

/// java: EntitySkeleton.<clinit>()V
var default_held_item: ItemStack = .init(Items.id.bow, 1, 0);

/// java: EntitySkeleton.<init>(LWorld;)V
pub fn init(world: *World) *EntitySkeleton {
    const self = world.gpa.create(EntitySkeleton) catch @panic("OOM");
    self.* = .{};
    self.base.initSuper(.skeleton, world);
    oop.cast(Entity, self).kind = .skeleton;
    self.asLiving().texture = "/mob/skeleton.png";
    return self;
}

pub fn destroy(self: *EntitySkeleton) void {
    const gpa = self.asEntity().gpa;
    self.base.base.deinit();
    gpa.destroy(self);
}

fn asLiving(self: *EntitySkeleton) *EntityLiving {
    return oop.cast(EntityLiving, self);
}

fn asEntity(self: *EntitySkeleton) *Entity {
    return oop.cast(Entity, self);
}

/// java: EntitySkeleton.getLivingSound()Ljava/lang/String;
pub fn getLivingSound(_: *EntitySkeleton) ?[]const u8 {
    return "mob.skeleton";
}

/// java: EntitySkeleton.getHurtSound()Ljava/lang/String;
pub fn getHurtSound(_: *EntitySkeleton) ?[]const u8 {
    return "mob.skeletonhurt";
}

/// java: EntitySkeleton.getDeathSound()Ljava/lang/String;
pub fn getDeathSound(_: *EntitySkeleton) ?[]const u8 {
    return "mob.skeletonhurt";
}

/// java: EntitySkeleton.onLivingUpdate()V
pub fn onLivingUpdate(self: *EntitySkeleton) void {
    const e = self.asEntity();
    const world = e.world_obj.?;
    if (world.isDaytime()) {
        const brightness = oop.virtual(Entity, "getEntityBrightness", e, .{1.0});
        if (brightness > 0.5 and world.canBlockSeeTheSky(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y), MathHelper.floorDouble(e.pos_z)) and e.rand.nextFloat() * 30.0 < (brightness - 0.4) * 2.0) {
            e.fire = 300;
        }
    }

    oop.super(EntitySkeleton, "onLivingUpdate", self, .{});
}

/// java: EntitySkeleton.attackEntity(LEntity;F)V
pub fn attackEntity(self: *EntitySkeleton, target: *Entity, distance: f32) void {
    if (distance < 10.0) {
        const living = self.asLiving();
        const e = self.asEntity();
        const dx = target.pos_x - e.pos_x;
        const dz = target.pos_z - e.pos_z;
        if (living.attack_time == 0) {
            const world = e.world_obj.?;
            const arrow = EntityArrow.init(world, living);
            const a = &arrow.base;
            a.pos_y += @as(f64, @as(f32, 1.4));
            const dy = target.pos_y + @as(f64, oop.virtual(Entity, "getEyeHeight", target, .{})) - @as(f64, @as(f32, 0.2)) - a.pos_y;
            const lift = MathHelper.sqrtDouble(dx * dx + dz * dz) * 0.2;
            world.playSoundAtEntity(e, "random.bow", 1.0, 1.0 / (e.rand.nextFloat() * 0.4 + 0.8));
            _ = world.entityJoinedWorld(a);
            arrow.setArrowHeading(dx, dy + @as(f64, lift), dz, 0.6, 12.0);
            living.attack_time = 30;
        }

        e.rotation_yaw = @as(f32, @floatCast(java.Math.atan2(dz, dx) * 180.0 / @as(f64, pi_f))) - 90.0;
        self.base.base.has_attacked = true;
    }
}

/// java: EntitySkeleton.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntitySkeleton, tag: *NBTTagCompound) void {
    oop.super(EntitySkeleton, "writeEntityToNBT", self, .{tag});
}

/// java: EntitySkeleton.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntitySkeleton, tag: *NBTTagCompound) void {
    oop.super(EntitySkeleton, "readEntityFromNBT", self, .{tag});
}

/// java: EntitySkeleton.getDropItemId()I
pub fn getDropItemId(_: *EntitySkeleton) i32 {
    return Items.id.arrow;
}

/// java: EntitySkeleton.dropFewItems()V
pub fn dropFewItems(self: *EntitySkeleton) void {
    const e = self.asEntity();
    var count = e.rand.nextIntBound(3);

    var i: i32 = 0;
    while (i < count) : (i += 1) {
        _ = e.dropItem(Items.id.arrow, 1);
    }

    count = e.rand.nextIntBound(3);

    i = 0;
    while (i < count) : (i += 1) {
        _ = e.dropItem(Items.id.bone, 1);
    }
}

/// java: EntitySkeleton.getHeldItem()LItemStack;
pub fn getHeldItem(_: *EntitySkeleton) ?*ItemStack {
    return &default_held_item;
}
