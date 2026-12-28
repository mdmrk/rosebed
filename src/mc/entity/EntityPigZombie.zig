const java = @import("java");
const oop = java.oop;

const ItemStack = @import("../item/ItemStack.zig");
const Items = @import("../item/Items.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityCreature = @import("EntityCreature.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityPlayer = @import("EntityPlayer.zig");
const EntityZombie = @import("EntityZombie.zig");

const EntityPigZombie = @This();

pub const Base = EntityZombie;

base: EntityZombie = .{},
anger_level: i32 = 0,
random_sound_delay: i32 = 0,

/// java: EntityPigZombie.<clinit>()V
var default_held_item: ItemStack = .init(Items.id.swordGold, 1, 0);

/// java: EntityPigZombie.<init>(LWorld;)V
pub fn init(world: *World) *EntityPigZombie {
    const self = world.gpa.create(EntityPigZombie) catch @panic("OOM");
    self.* = .{};
    self.base.initSuper(.pig_zombie, world);
    oop.cast(Entity, self).kind = .pig_zombie;
    const living = self.asLiving();
    living.texture = "/mob/pigzombie.png";
    living.move_speed = 0.5;
    self.base.base.attack_strength = 5;
    living.base.is_immune_to_fire = true;
    return self;
}

pub fn destroy(self: *EntityPigZombie) void {
    const gpa = self.asEntity().gpa;
    oop.cast(EntityCreature, self).deinit();
    gpa.destroy(self);
}

fn asLiving(self: *EntityPigZombie) *EntityLiving {
    return oop.cast(EntityLiving, self);
}

fn asEntity(self: *EntityPigZombie) *Entity {
    return oop.cast(Entity, self);
}

/// java: EntityPigZombie.onUpdate()V
pub fn onUpdate(self: *EntityPigZombie) void {
    const living = self.asLiving();
    const e = self.asEntity();
    living.move_speed = if (oop.cast(EntityCreature, self).player_to_attack != null) 0.95 else 0.5;
    if (self.random_sound_delay > 0) {
        self.random_sound_delay -%= 1;
        if (self.random_sound_delay == 0) {
            const volume = oop.virtual(EntityLiving, "getSoundVolume", living, .{}) * 2.0;
            const first = e.rand.nextFloat();
            const second = e.rand.nextFloat();
            e.world_obj.?.playSoundAtEntity(e, "mob.zombiepig.zpigangry", volume, ((first - second) * 0.2 + 1.0) * 1.8);
        }
    }

    oop.super(EntityPigZombie, "onUpdate", self, .{});
}

/// java: EntityPigZombie.getCanSpawnHere()Z
pub fn getCanSpawnHere(self: *EntityPigZombie) bool {
    const e = self.asEntity();
    const world = e.world_obj.?;
    return world.difficulty_setting > 0 and world.checkIfAABBIsClear(&e.bounding_box) and world.getCollidingBoundingBoxes(e, &e.bounding_box).len == 0 and !world.getIsAnyLiquid(&e.bounding_box);
}

/// java: EntityPigZombie.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityPigZombie, tag: *NBTTagCompound) void {
    oop.super(EntityPigZombie, "writeEntityToNBT", self, .{tag});
    tag.setShort("Anger", java.int.i2s(self.anger_level)) catch @panic("OOM");
}

/// java: EntityPigZombie.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityPigZombie, tag: *NBTTagCompound) void {
    oop.super(EntityPigZombie, "readEntityFromNBT", self, .{tag});
    self.anger_level = tag.getShort("Anger");
}

/// java: EntityPigZombie.findPlayerToAttack()LEntity;
pub fn findPlayerToAttack(self: *EntityPigZombie) ?*Entity {
    return if (self.anger_level == 0) null else oop.super(EntityPigZombie, "findPlayerToAttack", self, .{});
}

/// java: EntityPigZombie.onLivingUpdate()V
pub fn onLivingUpdate(self: *EntityPigZombie) void {
    oop.super(EntityPigZombie, "onLivingUpdate", self, .{});
}

/// java: EntityPigZombie.attackEntityFrom(LEntity;I)Z
pub fn attackEntityFrom(self: *EntityPigZombie, attacker: ?*Entity, damage: i32) bool {
    if (attacker) |by| {
        if (oop.instanceOf(EntityPlayer, by)) {
            const e = self.asEntity();
            const near = e.world_obj.?.getEntitiesWithinAABBExcludingEntity(e, e.bounding_box.expand(32.0, 32.0, 32.0));

            for (near) |other| {
                if (oop.instanceOf(EntityPigZombie, other)) {
                    oop.cast(EntityPigZombie, other).becomeAngryAt(by);
                }
            }

            self.becomeAngryAt(by);
        }
    }

    return oop.super(EntityPigZombie, "attackEntityFrom", self, .{ attacker, damage });
}

/// java: EntityPigZombie.becomeAngryAt(LEntity;)V
fn becomeAngryAt(self: *EntityPigZombie, target: *Entity) void {
    const e = self.asEntity();
    oop.cast(EntityCreature, self).player_to_attack = target;
    self.anger_level = 400 + e.rand.nextIntBound(400);
    self.random_sound_delay = e.rand.nextIntBound(40);
}

/// java: EntityPigZombie.getLivingSound()Ljava/lang/String;
pub fn getLivingSound(_: *EntityPigZombie) ?[]const u8 {
    return "mob.zombiepig.zpig";
}

/// java: EntityPigZombie.getHurtSound()Ljava/lang/String;
pub fn getHurtSound(_: *EntityPigZombie) ?[]const u8 {
    return "mob.zombiepig.zpighurt";
}

/// java: EntityPigZombie.getDeathSound()Ljava/lang/String;
pub fn getDeathSound(_: *EntityPigZombie) ?[]const u8 {
    return "mob.zombiepig.zpigdeath";
}

/// java: EntityPigZombie.getDropItemId()I
pub fn getDropItemId(_: *EntityPigZombie) i32 {
    return Items.id.porkCooked;
}

/// java: EntityPigZombie.getHeldItem()LItemStack;
pub fn getHeldItem(_: *EntityPigZombie) ?*ItemStack {
    return &default_held_item;
}
