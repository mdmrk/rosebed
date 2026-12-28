const java = @import("java");
const oop = java.oop;

const Items = @import("../item/Items.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const DataWatcher = @import("../util/DataWatcher.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityLightningBolt = @import("EntityLightningBolt.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityMob = @import("EntityMob.zig");
const EntitySkeleton = @import("EntitySkeleton.zig");

const EntityCreeper = @This();

pub const Base = EntityMob;

base: EntityMob = .{},
time_since_ignited: i32 = 0,
last_active_time: i32 = 0,

/// java: EntityCreeper.<init>(LWorld;)V
pub fn init(world: *World) *EntityCreeper {
    const self = world.gpa.create(EntityCreeper) catch @panic("OOM");
    self.* = .{};
    self.base.initSuper(.creeper, world);
    oop.cast(Entity, self).kind = .creeper;
    self.asLiving().texture = "/mob/creeper.png";
    return self;
}

pub fn destroy(self: *EntityCreeper) void {
    const gpa = self.asEntity().gpa;
    self.base.base.deinit();
    gpa.destroy(self);
}

fn asLiving(self: *EntityCreeper) *EntityLiving {
    return oop.cast(EntityLiving, self);
}

fn asEntity(self: *EntityCreeper) *Entity {
    return oop.cast(Entity, self);
}

fn theWorld(self: *EntityCreeper) *World {
    return self.asEntity().world_obj.?;
}

fn addObject(self: *EntityCreeper, id: i32, object: DataWatcher.Object) void {
    const e = self.asEntity();
    e.data_watcher.addObject(e.gpa, id, object) catch @panic("OOM");
}

fn updateObject(self: *EntityCreeper, id: i32, object: DataWatcher.Object) void {
    const e = self.asEntity();
    e.data_watcher.updateObject(e.gpa, id, object) catch @panic("OOM");
}

/// java: EntityCreeper.entityInit()V
pub fn entityInit(self: *EntityCreeper) void {
    oop.super(EntityCreeper, "entityInit", self, .{});
    self.addObject(16, .{ .byte = -1 });
    self.addObject(17, .{ .byte = 0 });
}

/// java: EntityCreeper.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityCreeper, tag: *NBTTagCompound) void {
    oop.super(EntityCreeper, "writeEntityToNBT", self, .{tag});
    if (self.asEntity().data_watcher.getWatchableObjectByte(17) == 1) {
        tag.setBoolean("powered", true) catch @panic("OOM");
    }
}

/// java: EntityCreeper.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityCreeper, tag: *NBTTagCompound) void {
    oop.super(EntityCreeper, "readEntityFromNBT", self, .{tag});
    self.updateObject(17, .{ .byte = if (tag.getBoolean("powered")) 1 else 0 });
}

/// java: EntityCreeper.attackBlockedEntity(LEntity;F)V
pub fn attackBlockedEntity(self: *EntityCreeper, _: *Entity, _: f32) void {
    if (!self.theWorld().multiplayer_world) {
        if (self.time_since_ignited > 0) {
            self.setCreeperState(-1);
            self.time_since_ignited -%= 1;
            if (self.time_since_ignited < 0) {
                self.time_since_ignited = 0;
            }
        }
    }
}

/// java: EntityCreeper.onUpdate()V
pub fn onUpdate(self: *EntityCreeper) void {
    self.last_active_time = self.time_since_ignited;
    if (self.theWorld().multiplayer_world) {
        const state = self.getCreeperState();
        if (state > 0 and self.time_since_ignited == 0) {
            self.theWorld().playSoundAtEntity(self.asEntity(), "random.fuse", 1.0, 0.5);
        }

        self.time_since_ignited +%= state;
        if (self.time_since_ignited < 0) {
            self.time_since_ignited = 0;
        }

        if (self.time_since_ignited >= 30) {
            self.time_since_ignited = 30;
        }
    }

    oop.super(EntityCreeper, "onUpdate", self, .{});
    if (self.base.base.player_to_attack == null and self.time_since_ignited > 0) {
        self.setCreeperState(-1);
        self.time_since_ignited -%= 1;
        if (self.time_since_ignited < 0) {
            self.time_since_ignited = 0;
        }
    }
}

/// java: EntityCreeper.getHurtSound()Ljava/lang/String;
pub fn getHurtSound(_: *EntityCreeper) ?[]const u8 {
    return "mob.creeper";
}

/// java: EntityCreeper.getDeathSound()Ljava/lang/String;
pub fn getDeathSound(_: *EntityCreeper) ?[]const u8 {
    return "mob.creeperdeath";
}

/// java: EntityCreeper.onDeath(LEntity;)V
pub fn onDeath(self: *EntityCreeper, killer: ?*Entity) void {
    oop.super(EntityCreeper, "onDeath", self, .{killer});
    if (killer) |by| {
        if (oop.instanceOf(EntitySkeleton, by)) {
            const e = self.asEntity();
            _ = e.dropItem(Items.id.record13 +% e.rand.nextIntBound(2), 1);
        }
    }
}

/// java: EntityCreeper.attackEntity(LEntity;F)V
pub fn attackEntity(self: *EntityCreeper, _: *Entity, distance: f32) void {
    if (!self.theWorld().multiplayer_world) {
        const state = self.getCreeperState();
        if (state <= 0 and distance < 3.0 or state > 0 and distance < 7.0) {
            if (self.time_since_ignited == 0) {
                self.theWorld().playSoundAtEntity(self.asEntity(), "random.fuse", 1.0, 0.5);
            }

            self.setCreeperState(1);
            self.time_since_ignited +%= 1;
            if (self.time_since_ignited >= 30) {
                const e = self.asEntity();
                if (self.getPowered()) {
                    self.theWorld().createExplosion(e, e.pos_x, e.pos_y, e.pos_z, 6.0);
                } else {
                    self.theWorld().createExplosion(e, e.pos_x, e.pos_y, e.pos_z, 3.0);
                }

                oop.virtual(Entity, "setEntityDead", e, .{});
            }

            self.base.base.has_attacked = true;
        } else {
            self.setCreeperState(-1);
            self.time_since_ignited -%= 1;
            if (self.time_since_ignited < 0) {
                self.time_since_ignited = 0;
            }
        }
    }
}

/// java: EntityCreeper.getPowered()Z
pub fn getPowered(self: *EntityCreeper) bool {
    return self.asEntity().data_watcher.getWatchableObjectByte(17) == 1;
}

/// java: EntityCreeper.setCreeperFlashTime(F)F
pub fn setCreeperFlashTime(self: *EntityCreeper, partial: f32) f32 {
    return (@as(f32, @floatFromInt(self.last_active_time)) + @as(f32, @floatFromInt(self.time_since_ignited -% self.last_active_time)) * partial) / 28.0;
}

/// java: EntityCreeper.getDropItemId()I
pub fn getDropItemId(_: *EntityCreeper) i32 {
    return Items.id.gunpowder;
}

/// java: EntityCreeper.getCreeperState()I
pub fn getCreeperState(self: *EntityCreeper) i32 {
    return self.asEntity().data_watcher.getWatchableObjectByte(16);
}

/// java: EntityCreeper.setCreeperState(I)V
pub fn setCreeperState(self: *EntityCreeper, state: i32) void {
    self.updateObject(16, .{ .byte = java.int.i2b(state) });
}

/// java: EntityCreeper.onStruckByLightning(LEntityLightningBolt;)V
pub fn onStruckByLightning(self: *EntityCreeper, bolt: ?*EntityLightningBolt) void {
    oop.super(EntityCreeper, "onStruckByLightning", self, .{bolt});
    self.updateObject(17, .{ .byte = 1 });
}
