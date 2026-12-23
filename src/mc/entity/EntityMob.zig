const java = @import("java");
const oop = java.oop;

const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const EnumSkyBlock = @import("../util/EnumSkyBlock.zig").EnumSkyBlock;
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityCreature = @import("EntityCreature.zig");

const EntityMob = @This();

pub const Base = EntityCreature;

base: EntityCreature = .{},
attack_strength: i32 = 2,

// Java's `super(world)` of the subclasses.
pub fn initSuper(self: *EntityMob, kind: Entity.Kind, world: ?*World) void {
    self.* = .{};
    self.base.init(kind, world);
    self.base.base.health = 20;
}

/// java: EntityMob.<init>(LWorld;)V
pub fn init(world: *World) *EntityMob {
    const self = world.gpa.create(EntityMob) catch @panic("OOM");
    self.initSuper(.mob, world);
    self.base.base.base.kind = .mob;
    return self;
}

pub fn destroy(self: *EntityMob) void {
    const gpa = self.base.base.base.gpa;
    self.base.deinit();
    gpa.destroy(self);
}

/// java: EntityMob.onLivingUpdate()V
pub fn onLivingUpdate(self: *EntityMob) void {
    const living = &self.base.base;
    const brightness = oop.virtual(Entity, "getEntityBrightness", &living.base, .{1.0});
    if (brightness > 0.5) {
        living.entity_age +%= 2;
    }

    oop.super(EntityMob, "onLivingUpdate", self, .{});
}

/// java: EntityMob.onUpdate()V
pub fn onUpdate(self: *EntityMob) void {
    oop.super(EntityMob, "onUpdate", self, .{});
    const e = &self.base.base.base;
    const world = e.world_obj.?;
    if (!world.multiplayer_world and world.difficulty_setting == 0) {
        oop.virtual(Entity, "setEntityDead", e, .{});
    }
}

/// java: EntityMob.findPlayerToAttack()LEntity;
pub fn findPlayerToAttack(self: *EntityMob) ?*Entity {
    const living = &self.base.base;
    const e = &living.base;
    const player = e.world_obj.?.getClosestPlayerToEntity(e, 16.0) orelse return null;
    const target = oop.cast(Entity, player);
    return if (living.canEntityBeSeen(target)) target else null;
}

/// java: EntityMob.attackEntityFrom(LEntity;I)Z
pub fn attackEntityFrom(self: *EntityMob, attacker: ?*Entity, damage: i32) bool {
    if (oop.super(EntityMob, "attackEntityFrom", self, .{ attacker, damage })) {
        const e = &self.base.base.base;
        if (e.ridden_by_entity != attacker and e.riding_entity != attacker) {
            if (attacker != e) {
                self.base.player_to_attack = attacker;
            }

            return true;
        } else {
            return true;
        }
    } else {
        return false;
    }
}

/// java: EntityMob.attackEntity(LEntity;F)V
pub fn attackEntity(self: *EntityMob, target: *Entity, distance: f32) void {
    const living = &self.base.base;
    const e = &living.base;
    if (living.attack_time <= 0 and distance < 2.0 and target.bounding_box.max_y > e.bounding_box.min_y and target.bounding_box.min_y < e.bounding_box.max_y) {
        living.attack_time = 20;
        _ = oop.virtual(Entity, "attackEntityFrom", target, .{ e, self.attack_strength });
    }
}

/// java: EntityMob.getBlockPathWeight(III)F
pub fn getBlockPathWeight(self: *EntityMob, x: i32, y: i32, z: i32) f32 {
    return 0.5 - self.base.base.base.world_obj.?.getLightBrightness(x, y, z);
}

/// java: EntityMob.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityMob, tag: *NBTTagCompound) void {
    oop.super(EntityMob, "writeEntityToNBT", self, .{tag});
}

/// java: EntityMob.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityMob, tag: *NBTTagCompound) void {
    oop.super(EntityMob, "readEntityFromNBT", self, .{tag});
}

/// java: EntityMob.getCanSpawnHere()Z
pub fn getCanSpawnHere(self: *EntityMob) bool {
    const e = &self.base.base.base;
    const world = e.world_obj.?;
    const x = MathHelper.floorDouble(e.pos_x);
    const y = MathHelper.floorDouble(e.bounding_box.min_y);
    const z = MathHelper.floorDouble(e.pos_z);
    const sky = world.getSavedLightValue(EnumSkyBlock.sky, x, y, z);
    if (sky > e.rand.nextIntBound(32)) {
        return false;
    } else {
        var light = world.getBlockLightValue(x, y, z);
        if (world.func_27160_B()) {
            const subtracted = world.skylight_subtracted;
            world.skylight_subtracted = 10;
            light = world.getBlockLightValue(x, y, z);
            world.skylight_subtracted = subtracted;
        }

        return light <= e.rand.nextIntBound(8) and oop.super(EntityMob, "getCanSpawnHere", self, .{});
    }
}
