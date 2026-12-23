const java = @import("java");
const oop = java.oop;

const Items = @import("../item/Items.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityPlayer = @import("EntityPlayer.zig");

const EntitySlime = @This();

pub const Base = EntityLiving;

const pi_f: f32 = @floatCast(java.Math.PI);

base: EntityLiving = .{},
field_768_a: f32 = 0,
field_767_b: f32 = 0,
slime_jump_delay: i32 = 0,

/// java: EntitySlime.<init>(LWorld;)V
pub fn init(world: *World) *EntitySlime {
    const self = world.gpa.create(EntitySlime) catch @panic("OOM");
    self.* = .{};
    self.base.init(.slime, world);
    const e = &self.base.base;
    self.base.texture = "/mob/slime.png";
    const size = java.int.ishl(1, e.rand.nextIntBound(3));
    e.y_offset = 0.0;
    self.slime_jump_delay = e.rand.nextIntBound(20) + 10;
    self.setSlimeSize(size);
    return self;
}

pub fn destroy(self: *EntitySlime) void {
    const gpa = self.base.base.gpa;
    self.base.base.deinit();
    gpa.destroy(self);
}

/// java: EntitySlime.entityInit()V
pub fn entityInit(self: *EntitySlime) void {
    oop.super(EntitySlime, "entityInit", self, .{});
    const e = &self.base.base;
    e.data_watcher.addObject(e.gpa, 16, .{ .byte = 1 }) catch @panic("OOM");
}

/// java: EntitySlime.setSlimeSize(I)V
pub fn setSlimeSize(self: *EntitySlime, size: i32) void {
    const e = &self.base.base;
    e.data_watcher.updateObject(e.gpa, 16, .{ .byte = java.int.i2b(size) }) catch @panic("OOM");
    const side = @as(f32, 0.6) * @as(f32, @floatFromInt(size));
    oop.virtual(Entity, "setSize", e, .{ side, side });
    self.base.health = size *% size;
    oop.virtual(Entity, "setPosition", e, .{ e.pos_x, e.pos_y, e.pos_z });
}

/// java: EntitySlime.getSlimeSize()I
pub fn getSlimeSize(self: *EntitySlime) i32 {
    return self.base.base.data_watcher.getWatchableObjectByte(16);
}

/// java: EntitySlime.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntitySlime, tag: *NBTTagCompound) void {
    oop.super(EntitySlime, "writeEntityToNBT", self, .{tag});
    tag.setInteger("Size", self.getSlimeSize() - 1) catch @panic("OOM");
}

/// java: EntitySlime.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntitySlime, tag: *NBTTagCompound) void {
    oop.super(EntitySlime, "readEntityFromNBT", self, .{tag});
    self.setSlimeSize(tag.getInteger("Size") +% 1);
}

// The volume is evaluated by the caller, before the two floats of the pitch.
fn playSlimeSound(self: *EntitySlime, name: []const u8, volume: f32, scale: f32) void {
    const e = &self.base.base;
    const first = e.rand.nextFloat();
    const second = e.rand.nextFloat();
    e.world_obj.?.playSoundAtEntity(e, name, volume, ((first - second) * 0.2 + 1.0) * scale);
}

/// java: EntitySlime.onUpdate()V
pub fn onUpdate(self: *EntitySlime) void {
    const e = &self.base.base;
    self.field_767_b = self.field_768_a;
    const was_on_ground = e.on_ground;
    oop.super(EntitySlime, "onUpdate", self, .{});
    if (e.on_ground and !was_on_ground) {
        const size = self.getSlimeSize();

        var i: i32 = 0;
        while (i < size *% 8) : (i += 1) {
            const angle = e.rand.nextFloat() * pi_f * 2.0;
            const spread = e.rand.nextFloat() * 0.5 + 0.5;
            const dx = MathHelper.sin(angle) * @as(f32, @floatFromInt(size)) * 0.5 * spread;
            const dz = MathHelper.cos(angle) * @as(f32, @floatFromInt(size)) * 0.5 * spread;
            e.world_obj.?.spawnParticle("slime", e.pos_x + @as(f64, dx), e.bounding_box.min_y, e.pos_z + @as(f64, dz), 0.0, 0.0, 0.0);
        }

        if (size > 2) {
            const volume = oop.virtual(EntityLiving, "getSoundVolume", &self.base, .{});
            const first = e.rand.nextFloat();
            const second = e.rand.nextFloat();
            e.world_obj.?.playSoundAtEntity(e, "mob.slime", volume, ((first - second) * 0.2 + 1.0) / 0.8);
        }

        self.field_768_a = -0.5;
    }

    self.field_768_a *= 0.6;
}

/// java: EntitySlime.updatePlayerActionState()V
pub fn updatePlayerActionState(self: *EntitySlime) void {
    const living = &self.base;
    const e = &living.base;
    living.despawnEntity();
    const player = e.world_obj.?.getClosestPlayerToEntity(e, 16.0);
    if (player) |p| {
        living.faceEntity(oop.cast(Entity, p), 10.0, 20.0);
    }

    // The delay only counts down on the ground.
    var jump = false;
    if (e.on_ground) {
        const delay = self.slime_jump_delay;
        self.slime_jump_delay -%= 1;
        jump = delay <= 0;
    }

    if (jump) {
        self.slime_jump_delay = e.rand.nextIntBound(20) + 10;
        if (player != null) {
            self.slime_jump_delay = @divTrunc(self.slime_jump_delay, 3);
        }

        living.is_jumping = true;
        if (self.getSlimeSize() > 1) {
            const volume = oop.virtual(EntityLiving, "getSoundVolume", living, .{});
            self.playSlimeSound("mob.slime", volume, 0.8);
        }

        self.field_768_a = 1.0;
        living.move_strafing = 1.0 - e.rand.nextFloat() * 2.0;
        living.move_forward = @floatFromInt(self.getSlimeSize());
    } else {
        living.is_jumping = false;
        if (e.on_ground) {
            living.move_forward = 0.0;
            living.move_strafing = 0.0;
        }
    }
}

/// java: EntitySlime.setEntityDead()V
pub fn setEntityDead(self: *EntitySlime) void {
    const e = &self.base.base;
    const size = self.getSlimeSize();
    if (!e.world_obj.?.multiplayer_world and size > 1 and self.base.health == 0) {
        for (0..4) |i| {
            const n: i32 = @intCast(i);
            const dx = (@as(f32, @floatFromInt(@rem(n, 2))) - 0.5) * @as(f32, @floatFromInt(size)) / 4.0;
            const dz = (@as(f32, @floatFromInt(@divTrunc(n, 2))) - 0.5) * @as(f32, @floatFromInt(size)) / 4.0;
            const child = EntitySlime.init(e.world_obj.?);
            child.setSlimeSize(@divTrunc(size, 2));
            child.base.base.setLocationAndAngles(e.pos_x + @as(f64, dx), e.pos_y + 0.5, e.pos_z + @as(f64, dz), e.rand.nextFloat() * 360.0, 0.0);
            _ = e.world_obj.?.entityJoinedWorld(&child.base.base);
        }
    }

    oop.super(EntitySlime, "setEntityDead", self, .{});
}

/// java: EntitySlime.onCollideWithPlayer(LEntityPlayer;)V
pub fn onCollideWithPlayer(self: *EntitySlime, player: *EntityPlayer) void {
    const e = &self.base.base;
    const size = self.getSlimeSize();
    const other = oop.cast(Entity, player);
    if (size > 1 and self.base.canEntityBeSeen(other) and @as(f64, e.getDistanceToEntity(other)) < 0.6 * @as(f64, @floatFromInt(size)) and oop.virtual(Entity, "attackEntityFrom", other, .{ e, size })) {
        self.playSlimeSound("mob.slimeattack", 1.0, 1.0);
    }
}

/// java: EntitySlime.getHurtSound()Ljava/lang/String;
pub fn getHurtSound(_: *EntitySlime) ?[]const u8 {
    return "mob.slime";
}

/// java: EntitySlime.getDeathSound()Ljava/lang/String;
pub fn getDeathSound(_: *EntitySlime) ?[]const u8 {
    return "mob.slime";
}

/// java: EntitySlime.getDropItemId()I
pub fn getDropItemId(self: *EntitySlime) i32 {
    return if (self.getSlimeSize() == 1) Items.id.slimeBall else 0;
}

/// java: EntitySlime.getCanSpawnHere()Z
pub fn getCanSpawnHere(self: *EntitySlime) bool {
    const e = &self.base.base;
    const world = e.world_obj.?;
    const chunk = world.getChunkFromBlockCoords(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_z));
    if (!((self.getSlimeSize() == 1 or world.difficulty_setting > 0) and e.rand.nextIntBound(10) == 0)) return false;
    var spawn_rand = chunk.getRandomWithSeed(987234911);
    return spawn_rand.nextIntBound(10) == 0 and e.pos_y < 16.0;
}

/// java: EntitySlime.getSoundVolume()F
pub fn getSoundVolume(_: *EntitySlime) f32 {
    return 0.6;
}
