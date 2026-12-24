const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Item = @import("../item/Item.zig");
const ItemFood = @import("../item/ItemFood.zig");
const Items = @import("../item/Items.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityAnimal = @import("EntityAnimal.zig");
const EntityArrow = @import("EntityArrow.zig");
const EntityCreature = @import("EntityCreature.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityPlayer = @import("EntityPlayer.zig");
const EntitySheep = @import("EntitySheep.zig");

const EntityWolf = @This();

pub const Base = EntityAnimal;

const pi_f: f32 = @floatCast(java.Math.PI);

base: EntityAnimal = .{},
looks_with_interest: bool = false,
field_25048_b: f32 = 0,
field_25054_c: f32 = 0,
is_wolf_shaking: bool = false,
field_25052_g: bool = false,
time_wolf_is_shaking: f32 = 0,
prev_time_wolf_is_shaking: f32 = 0,

/// java: EntityWolf.<init>(LWorld;)V
pub fn init(world: *World) *EntityWolf {
    const self = world.gpa.create(EntityWolf) catch @panic("OOM");
    self.* = .{};
    self.base.init(.wolf, world);
    const living = self.asLiving();
    living.texture = "/mob/wolf.png";
    oop.virtual(Entity, "setSize", &living.base, .{ 0.8, 0.8 });
    living.move_speed = 1.1;
    living.health = 8;
    return self;
}

pub fn destroy(self: *EntityWolf) void {
    const gpa = self.asEntity().gpa;
    self.base.base.deinit();
    gpa.destroy(self);
}

fn asCreature(self: *EntityWolf) *EntityCreature {
    return &self.base.base;
}

fn asLiving(self: *EntityWolf) *EntityLiving {
    return &self.base.base.base;
}

fn asEntity(self: *EntityWolf) *Entity {
    return &self.base.base.base.base;
}

fn theWorld(self: *EntityWolf) *World {
    return self.asEntity().world_obj.?;
}

fn addObject(self: *EntityWolf, id: i32, object: @import("../util/DataWatcher.zig").Object) void {
    const e = self.asEntity();
    e.data_watcher.addObject(e.gpa, id, object) catch @panic("OOM");
}

fn updateObject(self: *EntityWolf, id: i32, object: @import("../util/DataWatcher.zig").Object) void {
    const e = self.asEntity();
    e.data_watcher.updateObject(e.gpa, id, object) catch @panic("OOM");
}

/// java: EntityWolf.entityInit()V
pub fn entityInit(self: *EntityWolf) void {
    oop.super(EntityWolf, "entityInit", self, .{});
    self.addObject(16, .{ .byte = 0 });
    self.addObject(17, .{ .string = "" });
    // Java runs this from Entity's constructor, before `health = 10` is assigned.
    self.addObject(18, .{ .int = 0 });
}

/// java: EntityWolf.canTriggerWalking()Z
pub fn canTriggerWalking(_: *EntityWolf) bool {
    return false;
}

/// java: EntityWolf.getEntityTexture()Ljava/lang/String; (client only)
pub fn getEntityTexture(self: *EntityWolf) ?[]const u8 {
    return if (self.isWolfTamed()) "/mob/wolf_tame.png" else if (self.isWolfAngry()) "/mob/wolf_angry.png" else oop.super(EntityWolf, "getEntityTexture", self, .{});
}

/// java: EntityWolf.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityWolf, tag: *NBTTagCompound) void {
    oop.super(EntityWolf, "writeEntityToNBT", self, .{tag});
    tag.setBoolean("Angry", self.isWolfAngry()) catch @panic("OOM");
    tag.setBoolean("Sitting", self.isWolfSitting()) catch @panic("OOM");
    tag.setString("Owner", self.getWolfOwner()) catch @panic("OOM");
}

/// java: EntityWolf.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityWolf, tag: *NBTTagCompound) void {
    oop.super(EntityWolf, "readEntityFromNBT", self, .{tag});
    self.setWolfAngry(tag.getBoolean("Angry"));
    self.setWolfSitting(tag.getBoolean("Sitting"));
    const owner = tag.getString("Owner");
    if (owner.len > 0) {
        self.setWolfOwner(owner);
        self.setWolfTamed(true);
    }
}

/// java: EntityWolf.canDespawn()Z
pub fn canDespawn(self: *EntityWolf) bool {
    return !self.isWolfTamed();
}

/// java: EntityWolf.getLivingSound()Ljava/lang/String;
pub fn getLivingSound(self: *EntityWolf) ?[]const u8 {
    if (self.isWolfAngry()) return "mob.wolf.growl";
    if (self.asEntity().rand.nextIntBound(3) != 0) return "mob.wolf.bark";
    return if (self.isWolfTamed() and self.asEntity().data_watcher.getWatchableObjectInt(18) < 10) "mob.wolf.whine" else "mob.wolf.panting";
}

/// java: EntityWolf.getHurtSound()Ljava/lang/String;
pub fn getHurtSound(_: *EntityWolf) ?[]const u8 {
    return "mob.wolf.hurt";
}

/// java: EntityWolf.getDeathSound()Ljava/lang/String;
pub fn getDeathSound(_: *EntityWolf) ?[]const u8 {
    return "mob.wolf.death";
}

/// java: EntityWolf.getSoundVolume()F
pub fn getSoundVolume(_: *EntityWolf) f32 {
    return 0.4;
}

/// java: EntityWolf.getDropItemId()I
pub fn getDropItemId(_: *EntityWolf) i32 {
    return -1;
}

/// java: EntityWolf.updatePlayerActionState()V
pub fn updatePlayerActionState(self: *EntityWolf) void {
    oop.super(EntityWolf, "updatePlayerActionState", self, .{});
    const creature = self.asCreature();
    const e = self.asEntity();
    const world = self.theWorld();
    if (!creature.has_attacked and !creature.hasPath() and self.isWolfTamed() and e.riding_entity == null) {
        if (world.getPlayerEntityByName(self.getWolfOwner())) |player| {
            const owner = oop.cast(Entity, player);
            const distance = owner.getDistanceToEntity(e);
            if (distance > 5.0) {
                self.getPathOrWalkableBlock(owner, distance);
            }
        } else if (!oop.virtual(Entity, "isInWater", e, .{})) {
            self.setWolfSitting(true);
        }
    } else if (creature.player_to_attack == null and !creature.hasPath() and !self.isWolfTamed() and world.rand.nextIntBound(100) == 0) {
        const sheep = world.getEntitiesWithinAABB(EntitySheep, self.searchBox());
        defer world.gpa.free(sheep);
        if (sheep.len != 0) {
            creature.setTarget(sheep[@intCast(world.rand.nextIntBound(@intCast(sheep.len)))]);
        }
    }

    if (oop.virtual(Entity, "isInWater", e, .{})) {
        self.setWolfSitting(false);
    }

    if (!world.multiplayer_world) {
        self.updateObject(18, .{ .int = self.asLiving().health });
    }
}

fn searchBox(self: *EntityWolf) *AxisAlignedBB {
    const e = self.asEntity();
    return AxisAlignedBB.getBoundingBoxFromPool(e.pos_x, e.pos_y, e.pos_z, e.pos_x + 1.0, e.pos_y + 1.0, e.pos_z + 1.0).expand(16.0, 4.0, 16.0);
}

/// java: EntityWolf.onLivingUpdate()V
pub fn onLivingUpdate(self: *EntityWolf) void {
    oop.super(EntityWolf, "onLivingUpdate", self, .{});
    self.looks_with_interest = false;
    const creature = self.asCreature();
    const living = self.asLiving();
    if (living.hasCurrentTarget() and !creature.hasPath() and !self.isWolfAngry()) {
        const target = living.getCurrentTarget().?;
        if (oop.instanceOf(EntityPlayer, target)) {
            const player = oop.cast(EntityPlayer, target);
            if (player.inventory.getCurrentItem()) |held| {
                if (!self.isWolfTamed() and held.item_id == Items.id.bone) {
                    self.looks_with_interest = true;
                } else if (self.isWolfTamed()) {
                    if (asFood(held.item_id)) |food| {
                        self.looks_with_interest = food.getIsWolfsFavoriteMeat();
                    }
                }
            }
        }
    }

    const e = self.asEntity();
    if (!living.is_multiplayer_entity and self.is_wolf_shaking and !self.field_25052_g and !creature.hasPath() and e.on_ground) {
        self.field_25052_g = true;
        self.time_wolf_is_shaking = 0.0;
        self.prev_time_wolf_is_shaking = 0.0;
        oop.virtual(World, "func_9425_a", self.theWorld(), .{ e, 8 });
    }
}

// `Item.itemsList[id] instanceof ItemFood`
fn asFood(id: i32) ?*ItemFood {
    const item = Item.itemsList[@intCast(id)] orelse return null;
    return if (oop.instanceOf(ItemFood, item)) oop.cast(ItemFood, item) else null;
}

/// java: EntityWolf.onUpdate()V
pub fn onUpdate(self: *EntityWolf) void {
    oop.super(EntityWolf, "onUpdate", self, .{});
    self.field_25054_c = self.field_25048_b;
    if (self.looks_with_interest) {
        self.field_25048_b += (1.0 - self.field_25048_b) * 0.4;
    } else {
        self.field_25048_b += (0.0 - self.field_25048_b) * 0.4;
    }

    if (self.looks_with_interest) {
        self.asLiving().num_ticks_to_chase_target = 10;
    }

    const e = self.asEntity();
    if (oop.virtual(Entity, "isWet", e, .{})) {
        self.is_wolf_shaking = true;
        self.field_25052_g = false;
        self.time_wolf_is_shaking = 0.0;
        self.prev_time_wolf_is_shaking = 0.0;
    } else if ((self.is_wolf_shaking or self.field_25052_g) and self.field_25052_g) {
        if (self.time_wolf_is_shaking == 0.0) {
            const volume = oop.virtual(EntityLiving, "getSoundVolume", self.asLiving(), .{});
            const first = e.rand.nextFloat();
            const second = e.rand.nextFloat();
            self.theWorld().playSoundAtEntity(e, "mob.wolf.shake", volume, (first - second) * 0.2 + 1.0);
        }

        self.prev_time_wolf_is_shaking = self.time_wolf_is_shaking;
        self.time_wolf_is_shaking += 0.05;
        if (self.prev_time_wolf_is_shaking >= 2.0) {
            self.is_wolf_shaking = false;
            self.field_25052_g = false;
            self.prev_time_wolf_is_shaking = 0.0;
            self.time_wolf_is_shaking = 0.0;
        }

        if (self.time_wolf_is_shaking > 0.4) {
            const floor: f32 = @floatCast(e.bounding_box.min_y);
            const count = java.int.f2i(MathHelper.sin((self.time_wolf_is_shaking - 0.4) * pi_f) * 7.0);

            var i: i32 = 0;
            while (i < count) : (i += 1) {
                const dx = (e.rand.nextFloat() * 2.0 - 1.0) * e.width * 0.5;
                const dz = (e.rand.nextFloat() * 2.0 - 1.0) * e.width * 0.5;
                self.theWorld().spawnParticle("splash", e.pos_x + @as(f64, dx), @as(f64, floor + 0.8), e.pos_z + @as(f64, dz), e.motion_x, e.motion_y, e.motion_z);
            }
        }
    }
}

/// java: EntityWolf.getWolfShaking()Z (client only)
pub fn getWolfShaking(self: *EntityWolf) bool {
    return self.is_wolf_shaking;
}

/// java: EntityWolf.getShadingWhileShaking(F)F (client only)
pub fn getShadingWhileShaking(self: *EntityWolf, partial: f32) f32 {
    return @as(f32, 12.0 / 16.0) + (self.prev_time_wolf_is_shaking + (self.time_wolf_is_shaking - self.prev_time_wolf_is_shaking) * partial) / 2.0 * 0.25;
}

/// java: EntityWolf.getShakeAngle(FF)F (client only)
pub fn getShakeAngle(self: *EntityWolf, partial: f32, offset: f32) f32 {
    var progress = (self.prev_time_wolf_is_shaking + (self.time_wolf_is_shaking - self.prev_time_wolf_is_shaking) * partial + offset) / 1.8;
    if (progress < 0.0) {
        progress = 0.0;
    } else if (progress > 1.0) {
        progress = 1.0;
    }

    return MathHelper.sin(progress * pi_f) * MathHelper.sin(progress * pi_f * 11.0) * 0.15 * pi_f;
}

/// java: EntityWolf.getInterestedAngle(F)F (client only)
pub fn getInterestedAngle(self: *EntityWolf, partial: f32) f32 {
    return (self.field_25054_c + (self.field_25048_b - self.field_25054_c) * partial) * 0.15 * pi_f;
}

/// java: EntityWolf.getEyeHeight()F
pub fn getEyeHeight(self: *EntityWolf) f32 {
    return self.asEntity().height * 0.8;
}

/// java: EntityWolf.func_25026_x()I
pub fn getVerticalFaceSpeed(self: *EntityWolf) i32 {
    return if (self.isWolfSitting()) 20 else oop.super(EntityWolf, "getVerticalFaceSpeed", self, .{});
}

/// java: EntityWolf.getPathOrWalkableBlock(LEntity;F)V
pub fn getPathOrWalkableBlock(self: *EntityWolf, target: *Entity, distance: f32) void {
    const e = self.asEntity();
    const world = self.theWorld();
    const path = world.getPathToEntity(e, target, 16.0);
    if (path == null and distance > 12.0) {
        const x = MathHelper.floorDouble(target.pos_x) -% 2;
        const z = MathHelper.floorDouble(target.pos_z) -% 2;
        const y = MathHelper.floorDouble(target.bounding_box.min_y);

        var i: i32 = 0;
        while (i <= 4) : (i += 1) {
            var k: i32 = 0;
            while (k <= 4) : (k += 1) {
                if ((i < 1 or k < 1 or i > 3 or k > 3) and world.isBlockNormalCube(x +% i, y -% 1, z +% k) and !world.isBlockNormalCube(x +% i, y, z +% k) and !world.isBlockNormalCube(x +% i, y +% 1, z +% k)) {
                    e.setLocationAndAngles(@as(f64, @as(f32, @floatFromInt(x +% i)) + 0.5), @floatFromInt(y), @as(f64, @as(f32, @floatFromInt(z +% k)) + 0.5), e.rotation_yaw, e.rotation_pitch);
                    return;
                }
            }
        }
    } else {
        self.asCreature().setPathToEntity(path);
    }
}

/// java: EntityWolf.isMovementCeased()Z
pub fn isMovementCeased(self: *EntityWolf) bool {
    return self.isWolfSitting() or self.field_25052_g;
}

/// java: EntityWolf.attackEntityFrom(LEntity;I)Z
pub fn attackEntityFrom(self: *EntityWolf, attacker: ?*Entity, damage_in: i32) bool {
    var by = attacker;
    var damage = damage_in;
    self.setWolfSitting(false);
    if (by) |a| {
        if (!oop.instanceOf(EntityPlayer, a) and !oop.instanceOf(EntityArrow, a)) {
            damage = java.int.idiv(damage +% 1, 2);
        }
    }

    if (!oop.super(EntityWolf, "attackEntityFrom", self, .{ by, damage })) return false;

    const creature = self.asCreature();
    if (!self.isWolfTamed() and !self.isWolfAngry()) {
        if (by) |a| {
            if (oop.instanceOf(EntityPlayer, a)) {
                self.setWolfAngry(true);
                creature.player_to_attack = a;
            }

            if (oop.instanceOf(EntityArrow, a)) {
                if (oop.cast(EntityArrow, a).owner) |owner| by = oop.cast(Entity, owner);
            }
        }

        if (by) |a| {
            if (oop.instanceOf(EntityLiving, a)) {
                const world = self.theWorld();
                const wolves = world.getEntitiesWithinAABB(EntityWolf, self.searchBox());
                defer world.gpa.free(wolves);
                for (wolves) |entity| {
                    const wolf = oop.cast(EntityWolf, entity);
                    if (!wolf.isWolfTamed() and wolf.asCreature().player_to_attack == null) {
                        wolf.asCreature().player_to_attack = a;
                        if (oop.instanceOf(EntityPlayer, a)) {
                            wolf.setWolfAngry(true);
                        }
                    }
                }
            }
        }
    } else if (by) |a| {
        if (a != self.asEntity()) {
            // User names are ASCII, where this matches String.equalsIgnoreCase.
            if (self.isWolfTamed() and oop.instanceOf(EntityPlayer, a) and std.ascii.eqlIgnoreCase(oop.cast(EntityPlayer, a).username, self.getWolfOwner())) {
                return true;
            }

            creature.player_to_attack = a;
        }
    }

    return true;
}

/// java: EntityWolf.findPlayerToAttack()LEntity;
pub fn findPlayerToAttack(self: *EntityWolf) ?*Entity {
    if (!self.isWolfAngry()) return null;
    const player = self.theWorld().getClosestPlayerToEntity(self.asEntity(), 16.0) orelse return null;
    return oop.cast(Entity, player);
}

/// java: EntityWolf.attackEntity(LEntity;F)V
pub fn attackEntity(self: *EntityWolf, target: *Entity, distance: f32) void {
    const e = self.asEntity();
    if (distance > 2.0 and distance < 6.0 and e.rand.nextIntBound(10) == 0) {
        if (e.on_ground) {
            const dx = target.pos_x - e.pos_x;
            const dz = target.pos_z - e.pos_z;
            const flat = MathHelper.sqrtDouble(dx * dx + dz * dz);
            e.motion_x = dx / @as(f64, flat) * 0.5 * @as(f64, @as(f32, 0.8)) + e.motion_x * @as(f64, @as(f32, 0.2));
            e.motion_z = dz / @as(f64, flat) * 0.5 * @as(f64, @as(f32, 0.8)) + e.motion_z * @as(f64, @as(f32, 0.2));
            e.motion_y = @as(f32, 0.4);
        }
    } else if (@as(f64, distance) < 1.5 and target.bounding_box.max_y > e.bounding_box.min_y and target.bounding_box.min_y < e.bounding_box.max_y) {
        self.asLiving().attack_time = 20;
        var damage: i32 = 2;
        if (self.isWolfTamed()) {
            damage = 4;
        }

        _ = oop.virtual(Entity, "attackEntityFrom", target, .{ e, damage });
    }
}

/// java: EntityWolf.interact(LEntityPlayer;)Z
pub fn interact(self: *EntityWolf, player: *EntityPlayer) bool {
    const held = player.inventory.getCurrentItem();
    const e = self.asEntity();
    const creature = self.asCreature();
    const living = self.asLiving();
    if (!self.isWolfTamed()) {
        if (held != null and held.?.item_id == Items.id.bone and !self.isWolfAngry()) {
            const stack = held.?;
            stack.stack_size -%= 1;
            if (stack.stack_size <= 0) {
                player.inventory.setInventorySlotContents(player.inventory.current_item, null);
            }

            const world = self.theWorld();
            if (!world.multiplayer_world) {
                if (e.rand.nextIntBound(3) == 0) {
                    self.setWolfTamed(true);
                    creature.setPathToEntity(null);
                    self.setWolfSitting(true);
                    living.health = 20;
                    self.setWolfOwner(player.username);
                    self.showHeartsOrSmokeFX(true);
                    oop.virtual(World, "func_9425_a", world, .{ e, 7 });
                } else {
                    self.showHeartsOrSmokeFX(false);
                    oop.virtual(World, "func_9425_a", world, .{ e, 6 });
                }
            }

            return true;
        }
    } else {
        if (held) |stack| {
            if (asFood(stack.item_id)) |food| {
                if (food.getIsWolfsFavoriteMeat() and e.data_watcher.getWatchableObjectInt(18) < 20) {
                    stack.stack_size -%= 1;
                    if (stack.stack_size <= 0) {
                        player.inventory.setInventorySlotContents(player.inventory.current_item, null);
                    }

                    const pork = oop.cast(ItemFood, Item.itemsList[@intCast(Items.id.porkRaw)].?);
                    oop.virtual(EntityLiving, "heal", living, .{pork.getHealAmount()});
                    return true;
                }
            }
        }

        if (std.ascii.eqlIgnoreCase(player.username, self.getWolfOwner())) {
            if (!self.theWorld().multiplayer_world) {
                self.setWolfSitting(!self.isWolfSitting());
                living.is_jumping = false;
                creature.setPathToEntity(null);
            }

            return true;
        }
    }

    return false;
}

/// java: EntityWolf.showHeartsOrSmokeFX(Z)V
pub fn showHeartsOrSmokeFX(self: *EntityWolf, hearts: bool) void {
    var name: []const u8 = "heart";
    if (!hearts) {
        name = "smoke";
    }

    const e = self.asEntity();
    for (0..7) |_| {
        const dx = e.rand.nextGaussian() * 0.02;
        const dy = e.rand.nextGaussian() * 0.02;
        const dz = e.rand.nextGaussian() * 0.02;
        const x = e.pos_x + @as(f64, e.rand.nextFloat() * e.width * 2.0) - @as(f64, e.width);
        const y = e.pos_y + 0.5 + @as(f64, e.rand.nextFloat() * e.height);
        const z = e.pos_z + @as(f64, e.rand.nextFloat() * e.width * 2.0) - @as(f64, e.width);
        self.theWorld().spawnParticle(name, x, y, z, dx, dy, dz);
    }
}

/// java: EntityWolf.handleHealthUpdate(B)V (client only)
pub fn handleHealthUpdate(self: *EntityWolf, status: i8) void {
    if (status == 7) {
        self.showHeartsOrSmokeFX(true);
    } else if (status == 6) {
        self.showHeartsOrSmokeFX(false);
    } else if (status == 8) {
        self.field_25052_g = true;
        self.time_wolf_is_shaking = 0.0;
        self.prev_time_wolf_is_shaking = 0.0;
    } else {
        oop.super(EntityWolf, "handleHealthUpdate", self, .{status});
    }
}

/// java: EntityWolf.setTailRotation()F (client only)
pub fn setTailRotation(self: *EntityWolf) f32 {
    if (self.isWolfAngry()) return pi_f * 0.49;
    if (!self.isWolfTamed()) return pi_f * 0.2;
    const missing: f32 = @floatFromInt(20 -% self.asEntity().data_watcher.getWatchableObjectInt(18));
    return (@as(f32, 0.55) - missing * 0.02) * pi_f;
}

/// java: EntityWolf.getMaxSpawnedInChunk()I
pub fn getMaxSpawnedInChunk(_: *EntityWolf) i32 {
    return 8;
}

/// java: EntityWolf.getWolfOwner()Ljava/lang/String;
pub fn getWolfOwner(self: *EntityWolf) []const u8 {
    return self.asEntity().data_watcher.getWatchableObjectString(17);
}

/// java: EntityWolf.setWolfOwner(Ljava/lang/String;)V
pub fn setWolfOwner(self: *EntityWolf, owner: []const u8) void {
    self.updateObject(17, .{ .string = owner });
}

fn flags(self: *EntityWolf) i8 {
    return self.asEntity().data_watcher.getWatchableObjectByte(16);
}

fn setFlag(self: *EntityWolf, bit: i8, value: bool) void {
    const old = self.flags();
    if (value) {
        self.updateObject(16, .{ .byte = old | bit });
    } else {
        self.updateObject(16, .{ .byte = old & ~bit });
    }
}

/// java: EntityWolf.isWolfSitting()Z
pub fn isWolfSitting(self: *EntityWolf) bool {
    return (self.flags() & 1) != 0;
}

/// java: EntityWolf.setWolfSitting(Z)V
pub fn setWolfSitting(self: *EntityWolf, value: bool) void {
    self.setFlag(1, value);
}

/// java: EntityWolf.isWolfAngry()Z
pub fn isWolfAngry(self: *EntityWolf) bool {
    return (self.flags() & 2) != 0;
}

/// java: EntityWolf.setWolfAngry(Z)V
pub fn setWolfAngry(self: *EntityWolf, value: bool) void {
    self.setFlag(2, value);
}

/// java: EntityWolf.isWolfTamed()Z
pub fn isWolfTamed(self: *EntityWolf) bool {
    return (self.flags() & 4) != 0;
}

/// java: EntityWolf.setWolfTamed(Z)V
pub fn setWolfTamed(self: *EntityWolf, value: bool) void {
    self.setFlag(4, value);
}
