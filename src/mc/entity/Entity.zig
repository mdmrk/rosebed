const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const BlockFluid = @import("../block/BlockFluid.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const StepSound = @import("../block/StepSound.zig");
const ItemStack = @import("../item/ItemStack.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const NBTTagDouble = @import("../nbt/NBTTagDouble.zig");
const NBTTagFloat = @import("../nbt/NBTTagFloat.zig");
const NBTTagList = @import("../nbt/NBTTagList.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const DataWatcher = @import("../util/DataWatcher.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Vec3D = @import("../util/Vec3D.zig");
const World = @import("../world/World.zig");
const EntityItem = @import("EntityItem.zig");
const EntityLightningBolt = @import("EntityLightningBolt.zig");
const EntityList = @import("EntityList.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityPlayer = @import("EntityPlayer.zig");

const Entity = @This();

pub const Kind = enum {
    plain,
    item,
    falling_sand,
    tnt_primed,
    player,
    player_mp,
    player_sp,
    player_client_mp,
    other_player_mp,
    boat,
    fish,
    living,
    fireball,
    arrow,
    snowball,
    egg,
    minecart,
    painting,
    creature,
    flying,
    slime,
    lightning_bolt,
    mob,
    giant_zombie,
    ghast,
    chicken,
    cow,
    sheep,
    wolf,
    creeper,
    skeleton,
    spider,
    squid,
    pig,
    pig_zombie,
    zombie,
    fx,
    bubble_fx,
    digging_fx,
    explode_fx,
    flame_fx,
    footstep_fx,
    heart_fx,
    lava_fx,
    note_fx,
    pickup_fx,
    portal_fx,
    rain_fx,
    reddust_fx,
    slime_fx,
    smoke_fx,
    snow_shovel_fx,
    splash_fx,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .boat => @import("EntityBoat.zig"),
            .fish => @import("EntityFish.zig"),
            .living => @import("EntityLiving.zig"),
            .plain => Entity,
            .item => @import("EntityItem.zig"),
            .falling_sand => @import("EntityFallingSand.zig"),
            .tnt_primed => @import("EntityTNTPrimed.zig"),
            .player => @import("EntityPlayer.zig"),
            .player_mp => @import("EntityPlayerMP.zig"),
            .player_sp => @import("EntityPlayerSP.zig"),
            .player_client_mp => @import("EntityClientPlayerMP.zig"),
            .other_player_mp => @import("EntityOtherPlayerMP.zig"),
            .fireball => @import("EntityFireball.zig"),
            .arrow => @import("EntityArrow.zig"),
            .snowball => @import("EntitySnowball.zig"),
            .egg => @import("EntityEgg.zig"),
            .minecart => @import("EntityMinecart.zig"),
            .painting => @import("EntityPainting.zig"),
            .creature => @import("EntityCreature.zig"),
            .flying => @import("EntityFlying.zig"),
            .slime => @import("EntitySlime.zig"),
            .lightning_bolt => @import("EntityLightningBolt.zig"),
            .mob => @import("EntityMob.zig"),
            .giant_zombie => @import("EntityGiantZombie.zig"),
            .ghast => @import("EntityGhast.zig"),
            .chicken => @import("EntityChicken.zig"),
            .cow => @import("EntityCow.zig"),
            .sheep => @import("EntitySheep.zig"),
            .wolf => @import("EntityWolf.zig"),
            .creeper => @import("EntityCreeper.zig"),
            .skeleton => @import("EntitySkeleton.zig"),
            .spider => @import("EntitySpider.zig"),
            .squid => @import("EntitySquid.zig"),
            .pig => @import("EntityPig.zig"),
            .pig_zombie => @import("EntityPigZombie.zig"),
            .zombie => @import("EntityZombie.zig"),
            .fx => @import("EntityFX.zig"),
            .bubble_fx => @import("EntityBubbleFX.zig"),
            .digging_fx => @import("EntityDiggingFX.zig"),
            .explode_fx => @import("EntityExplodeFX.zig"),
            .flame_fx => @import("EntityFlameFX.zig"),
            .footstep_fx => @import("EntityFootStepFX.zig"),
            .heart_fx => @import("EntityHeartFX.zig"),
            .lava_fx => @import("EntityLavaFX.zig"),
            .note_fx => @import("EntityNoteFX.zig"),
            .pickup_fx => @import("EntityPickupFX.zig"),
            .portal_fx => @import("EntityPortalFX.zig"),
            .rain_fx => @import("EntityRainFX.zig"),
            .reddust_fx => @import("EntityReddustFX.zig"),
            .slime_fx => @import("EntitySlimeFX.zig"),
            .smoke_fx => @import("EntitySmokeFX.zig"),
            .snow_shovel_fx => @import("EntitySnowShovelFX.zig"),
            .splash_fx => @import("EntitySplashFX.zig"),
        };
    }
};

/// java: Entity.<clinit>()V
pub var next_entity_id: i32 = 0;

kind: Kind = .plain,
gpa: std.mem.Allocator = std.heap.smp_allocator,
entity_id: i32 = 0,
render_distance_weight: f64 = 1.0,
prevent_entity_spawning: bool = false,
ridden_by_entity: ?*Entity = null,
riding_entity: ?*Entity = null,
world_obj: ?*World = null,
prev_pos_x: f64 = 0,
prev_pos_y: f64 = 0,
prev_pos_z: f64 = 0,
pos_x: f64 = 0,
pos_y: f64 = 0,
pos_z: f64 = 0,
motion_x: f64 = 0,
motion_y: f64 = 0,
motion_z: f64 = 0,
rotation_yaw: f32 = 0,
rotation_pitch: f32 = 0,
prev_rotation_yaw: f32 = 0,
prev_rotation_pitch: f32 = 0,
bounding_box: AxisAlignedBB = .{ .min_x = 0, .min_y = 0, .min_z = 0, .max_x = 0, .max_y = 0, .max_z = 0 },
on_ground: bool = false,
is_collided_horizontally: bool = false,
is_collided_vertically: bool = false,
is_collided: bool = false,
been_attacked: bool = false,
is_in_web: bool = false,
field_9293_a_m: bool = true,
is_dead: bool = false,
y_offset: f32 = 0,
width: f32 = 0.6,
height: f32 = 1.8,
prev_distance_walked_modified: f32 = 0,
distance_walked_modified: f32 = 0,
fall_distance: f32 = 0,
next_step_distance: i32 = 1,
last_tick_pos_x: f64 = 0,
last_tick_pos_y: f64 = 0,
last_tick_pos_z: f64 = 0,
y_size: f32 = 0,
step_height: f32 = 0,
no_clip: bool = false,
entity_collision_reduction: f32 = 0,
rand: java.Random = .init(0),
ticks_existed: i32 = 0,
fire_resistance: i32 = 1,
fire: i32 = 0,
max_air: i32 = 300,
in_water: bool = false,
hearts_life: i32 = 0,
air: i32 = 300,
is_first_update: bool = true,
skin_url: ?[]const u8 = null,
cloak_url: ?[]const u8 = null,
is_immune_to_fire: bool = false,
data_watcher: DataWatcher = .empty,
entity_brightness: f32 = 0,
entity_rider_pitch_delta: f64 = 0,
entity_rider_yaw_delta: f64 = 0,
added_to_chunk: bool = false,
chunk_coord_x: i32 = 0,
chunk_coord_y: i32 = 0,
chunk_coord_z: i32 = 0,
server_pos_x: i32 = 0,
server_pos_y: i32 = 0,
server_pos_z: i32 = 0,
ignore_frustum_check: bool = false,

// Stand for the overrides of the probe entities of the parity tests.
attack_hook: ?*const fn (*Entity, ?*Entity, i32) bool = null,
update_hook: ?*const fn (*Entity) void = null,

/// java: Entity.<init>(LWorld;)V
pub fn init(self: *Entity, kind: Kind, world: ?*World) void {
    self.* = .{ .kind = kind, .gpa = if (world) |w| w.gpa else std.heap.smp_allocator };
    self.entity_id = next_entity_id;
    next_entity_id +%= 1;
    self.rand = java.Random.initUnseeded();
    self.world_obj = world;
    self.setPosition(0.0, 0.0, 0.0);
    self.data_watcher.addObject(self.gpa, 0, .{ .byte = 0 }) catch @panic("OOM");
    oop.virtual(Entity, "entityInit", self, .{});
}

pub fn deinit(self: *Entity) void {
    self.data_watcher.deinit(self.gpa);
}

fn theWorld(self: *Entity) *World {
    return self.world_obj.?;
}

/// java: Entity.entityInit()V
pub fn entityInit(_: *Entity) void {}

/// java: Entity.getDataWatcher()LDataWatcher;
pub fn getDataWatcher(self: *Entity) *DataWatcher {
    return &self.data_watcher;
}

/// java: Entity.equals(Ljava/lang/Object;)Z
pub fn equals(self: *const Entity, other: ?*const Entity) bool {
    return if (other) |o| o.entity_id == self.entity_id else false;
}

/// java: Entity.hashCode()I
pub fn hashCode(self: *const Entity) i32 {
    return self.entity_id;
}

/// java: Entity.preparePlayerToSpawn()V
pub fn preparePlayerToSpawn(self: *Entity) void {
    if (self.world_obj != null) {
        while (self.pos_y > 0.0) {
            self.setPosition(self.pos_x, self.pos_y, self.pos_z);
            if (!self.collides(&self.bounding_box)) {
                break;
            }

            self.pos_y += 1.0;
        }

        self.motion_z = 0.0;
        self.motion_y = 0.0;
        self.motion_x = 0.0;
        self.rotation_pitch = 0.0;
    }
}

/// java: Entity.setEntityDead()V
pub fn setEntityDead(self: *Entity) void {
    self.is_dead = true;
}

/// java: Entity.setSize(FF)V
pub fn setSize(self: *Entity, width: f32, height: f32) void {
    self.width = width;
    self.height = height;
}

/// java: Entity.setRotation(FF)V
pub fn setRotation(self: *Entity, yaw: f32, pitch: f32) void {
    self.rotation_yaw = @rem(yaw, @as(f32, 360.0));
    self.rotation_pitch = @rem(pitch, @as(f32, 360.0));
}

/// java: Entity.setPosition(DDD)V
pub fn setPosition(self: *Entity, x: f64, y: f64, z: f64) void {
    self.pos_x = x;
    self.pos_y = y;
    self.pos_z = z;
    const half: f32 = self.width / 2.0;
    const tall: f32 = self.height;
    const bottom = y - @as(f64, self.y_offset) + @as(f64, self.y_size);
    _ = self.bounding_box.setBounds(x - @as(f64, half), bottom, z - @as(f64, half), x + @as(f64, half), bottom + @as(f64, tall), z + @as(f64, half));
}

/// java: Entity.func_346_d(FF)V
pub fn func_346_d(self: *Entity, yaw: f32, pitch: f32) void {
    const old_pitch = self.rotation_pitch;
    const old_yaw = self.rotation_yaw;
    self.rotation_yaw = @floatCast(@as(f64, self.rotation_yaw) + @as(f64, yaw) * 0.15);
    self.rotation_pitch = @floatCast(@as(f64, self.rotation_pitch) - @as(f64, pitch) * 0.15);
    if (self.rotation_pitch < -90.0) {
        self.rotation_pitch = -90.0;
    }

    if (self.rotation_pitch > 90.0) {
        self.rotation_pitch = 90.0;
    }

    self.prev_rotation_pitch += self.rotation_pitch - old_pitch;
    self.prev_rotation_yaw += self.rotation_yaw - old_yaw;
}

/// java: Entity.onUpdate()V
pub fn onUpdate(self: *Entity) void {
    if (self.update_hook) |update| return update(self);
    oop.virtual(Entity, "onEntityUpdate", self, .{});
}

/// java: Entity.onEntityUpdate()V
pub fn onEntityUpdate(self: *Entity) void {
    if (self.riding_entity != null and self.riding_entity.?.is_dead) {
        self.riding_entity = null;
    }

    self.ticks_existed +%= 1;
    self.prev_distance_walked_modified = self.distance_walked_modified;
    self.prev_pos_x = self.pos_x;
    self.prev_pos_y = self.pos_y;
    self.prev_pos_z = self.pos_z;
    self.prev_rotation_pitch = self.rotation_pitch;
    self.prev_rotation_yaw = self.rotation_yaw;
    if (oop.virtual(Entity, "handleWaterMovement", self, .{})) {
        if (!self.in_water and !self.is_first_update) {
            const slow: f64 = @as(f32, 0.2);
            var volume: f32 = MathHelper.sqrtDouble(self.motion_x * self.motion_x * slow + self.motion_y * self.motion_y + self.motion_z * self.motion_z * slow) * 0.2;
            if (volume > 1.0) {
                volume = 1.0;
            }

            const first = self.rand.nextFloat();
            const second = self.rand.nextFloat();
            self.theWorld().playSoundAtEntity(self, "random.splash", volume, 1.0 + (first - second) * 0.4);
            const surface: f32 = @floatFromInt(MathHelper.floorDouble(self.bounding_box.min_y));

            var i: i32 = 0;
            while (@as(f32, @floatFromInt(i)) < 1.0 + self.width * 20.0) : (i +%= 1) {
                const dx = (self.rand.nextFloat() * 2.0 - 1.0) * self.width;
                const dz = (self.rand.nextFloat() * 2.0 - 1.0) * self.width;
                const sink = self.rand.nextFloat() * 0.2;
                self.theWorld().spawnParticle("bubble", self.pos_x + @as(f64, dx), @as(f64, surface + 1.0), self.pos_z + @as(f64, dz), self.motion_x, self.motion_y - @as(f64, sink), self.motion_z);
            }

            i = 0;
            while (@as(f32, @floatFromInt(i)) < 1.0 + self.width * 20.0) : (i +%= 1) {
                const dx = (self.rand.nextFloat() * 2.0 - 1.0) * self.width;
                const dz = (self.rand.nextFloat() * 2.0 - 1.0) * self.width;
                self.theWorld().spawnParticle("splash", self.pos_x + @as(f64, dx), @as(f64, surface + 1.0), self.pos_z + @as(f64, dz), self.motion_x, self.motion_y, self.motion_z);
            }
        }

        self.fall_distance = 0.0;
        self.in_water = true;
        self.fire = 0;
    } else {
        self.in_water = false;
    }

    if (self.theWorld().isMultiplayerWorld()) {
        self.fire = 0;
    } else if (self.fire > 0) {
        if (self.is_immune_to_fire) {
            self.fire -%= 4;
            if (self.fire < 0) {
                self.fire = 0;
            }
        } else {
            if (java.int.irem(self.fire, 20) == 0) {
                _ = oop.virtual(Entity, "attackEntityFrom", self, .{ null, 1 });
            }

            self.fire -%= 1;
        }
    }

    if (self.handleLavaMovement()) {
        self.setOnFireFromLava();
    }

    if (self.pos_y < -64.0) {
        oop.virtual(Entity, "kill", self, .{});
    }

    if (!self.theWorld().isMultiplayerWorld()) {
        self.setEntityFlag(0, self.fire > 0);
        self.setEntityFlag(2, self.riding_entity != null);
    }

    self.is_first_update = false;
}

/// java: Entity.setOnFireFromLava()V
pub fn setOnFireFromLava(self: *Entity) void {
    if (!self.is_immune_to_fire) {
        _ = oop.virtual(Entity, "attackEntityFrom", self, .{ null, 4 });
        self.fire = 600;
    }
}

/// java: Entity.kill()V
pub fn kill(self: *Entity) void {
    oop.virtual(Entity, "setEntityDead", self, .{});
}

/// java: Entity.isOffsetPositionInLiquid(DDD)Z
pub fn isOffsetPositionInLiquid(self: *Entity, x: f64, y: f64, z: f64) bool {
    const box = self.bounding_box.getOffsetBoundingBox(x, y, z);
    return if (self.collides(box)) false else !self.theWorld().getIsAnyLiquid(box);
}

fn collides(self: *Entity, box: *AxisAlignedBB) bool {
    return self.theWorld().getCollidingBoundingBoxes(self, box).len != 0;
}

/// java: Entity.moveEntity(DDD)V
pub fn moveEntity(self: *Entity, x_in: f64, y_in: f64, z_in: f64) void {
    var dx = x_in;
    var dy = y_in;
    var dz = z_in;
    if (self.no_clip) {
        _ = self.bounding_box.offset(dx, dy, dz);
        self.pos_x = (self.bounding_box.min_x + self.bounding_box.max_x) / 2.0;
        self.pos_y = self.bounding_box.min_y + @as(f64, self.y_offset) - @as(f64, self.y_size);
        self.pos_z = (self.bounding_box.min_z + self.bounding_box.max_z) / 2.0;
    } else {
        self.y_size *= 0.4;
        const start_x = self.pos_x;
        const start_z = self.pos_z;
        if (self.is_in_web) {
            self.is_in_web = false;
            dx *= 0.25;
            dy *= @as(f64, @as(f32, 0.05));
            dz *= 0.25;
            self.motion_x = 0.0;
            self.motion_y = 0.0;
            self.motion_z = 0.0;
        }

        var want_x = dx;
        const want_y = dy;
        var want_z = dz;
        const start_box = self.bounding_box.copy();
        const sneaking = self.on_ground and oop.virtual(Entity, "isSneaking", self, .{});
        if (sneaking) {
            const step: f64 = 0.05;
            while (dx != 0.0 and !self.collides(self.bounding_box.getOffsetBoundingBox(dx, -1.0, 0.0))) : (want_x = dx) {
                if (dx < step and dx >= -step) {
                    dx = 0.0;
                } else if (dx > 0.0) {
                    dx -= step;
                } else {
                    dx += step;
                }
            }

            while (dz != 0.0 and !self.collides(self.bounding_box.getOffsetBoundingBox(0.0, -1.0, dz))) : (want_z = dz) {
                if (dz < step and dz >= -step) {
                    dz = 0.0;
                } else if (dz > 0.0) {
                    dz -= step;
                } else {
                    dz += step;
                }
            }
        }

        var boxes = self.theWorld().getCollidingBoundingBoxes(self, self.bounding_box.addCoord(dx, dy, dz));

        for (boxes) |box| {
            dy = box.calculateYOffset(&self.bounding_box, dy);
        }

        _ = self.bounding_box.offset(0.0, dy, 0.0);
        if (!self.field_9293_a_m and want_y != dy) {
            dz = 0.0;
            dy = dz;
            dx = dz;
        }

        const can_step = self.on_ground or (want_y != dy and want_y < 0.0);

        for (boxes) |box| {
            dx = box.calculateXOffset(&self.bounding_box, dx);
        }

        _ = self.bounding_box.offset(dx, 0.0, 0.0);
        if (!self.field_9293_a_m and want_x != dx) {
            dz = 0.0;
            dy = dz;
            dx = dz;
        }

        for (boxes) |box| {
            dz = box.calculateZOffset(&self.bounding_box, dz);
        }

        _ = self.bounding_box.offset(0.0, 0.0, dz);
        if (!self.field_9293_a_m and want_z != dz) {
            dz = 0.0;
            dy = dz;
            dx = dz;
        }

        if (self.step_height > 0.0 and can_step and (sneaking or self.y_size < 0.05) and (want_x != dx or want_z != dz)) {
            const flat_x = dx;
            const flat_y = dy;
            const flat_z = dz;
            dx = want_x;
            dy = @as(f64, self.step_height);
            dz = want_z;
            const flat_box = self.bounding_box.copy();
            self.bounding_box.setBB(start_box);
            boxes = self.theWorld().getCollidingBoundingBoxes(self, self.bounding_box.addCoord(want_x, dy, want_z));

            for (boxes) |box| {
                dy = box.calculateYOffset(&self.bounding_box, dy);
            }

            _ = self.bounding_box.offset(0.0, dy, 0.0);
            if (!self.field_9293_a_m and want_y != dy) {
                dz = 0.0;
                dy = dz;
                dx = dz;
            }

            for (boxes) |box| {
                dx = box.calculateXOffset(&self.bounding_box, dx);
            }

            _ = self.bounding_box.offset(dx, 0.0, 0.0);
            if (!self.field_9293_a_m and want_x != dx) {
                dz = 0.0;
                dy = dz;
                dx = dz;
            }

            for (boxes) |box| {
                dz = box.calculateZOffset(&self.bounding_box, dz);
            }

            _ = self.bounding_box.offset(0.0, 0.0, dz);
            if (!self.field_9293_a_m and want_z != dz) {
                dz = 0.0;
                dy = dz;
                dx = dz;
            }

            if (!self.field_9293_a_m and want_y != dy) {
                dz = 0.0;
                dy = dz;
                dx = dz;
            } else {
                dy = @as(f64, -self.step_height);

                for (boxes) |box| {
                    dy = box.calculateYOffset(&self.bounding_box, dy);
                }

                _ = self.bounding_box.offset(0.0, dy, 0.0);
            }

            if (flat_x * flat_x + flat_z * flat_z >= dx * dx + dz * dz) {
                dx = flat_x;
                dy = flat_y;
                dz = flat_z;
                self.bounding_box.setBB(flat_box);
            } else {
                const part = self.bounding_box.min_y - @as(f64, @floatFromInt(java.int.d2i(self.bounding_box.min_y)));
                if (part > 0.0) {
                    self.y_size = @floatCast(@as(f64, self.y_size) + part + 0.01);
                }
            }
        }

        self.pos_x = (self.bounding_box.min_x + self.bounding_box.max_x) / 2.0;
        self.pos_y = self.bounding_box.min_y + @as(f64, self.y_offset) - @as(f64, self.y_size);
        self.pos_z = (self.bounding_box.min_z + self.bounding_box.max_z) / 2.0;
        self.is_collided_horizontally = want_x != dx or want_z != dz;
        self.is_collided_vertically = want_y != dy;
        self.on_ground = want_y != dy and want_y < 0.0;
        self.is_collided = self.is_collided_horizontally or self.is_collided_vertically;
        oop.virtual(Entity, "updateFallState", self, .{ dy, self.on_ground });
        if (want_x != dx) {
            self.motion_x = 0.0;
        }

        if (want_y != dy) {
            self.motion_y = 0.0;
        }

        if (want_z != dz) {
            self.motion_z = 0.0;
        }

        const moved_x = self.pos_x - start_x;
        const moved_z = self.pos_z - start_z;
        if (oop.virtual(Entity, "canTriggerWalking", self, .{}) and !sneaking and self.riding_entity == null) {
            self.distance_walked_modified = @floatCast(@as(f64, self.distance_walked_modified) + @as(f64, MathHelper.sqrtDouble(moved_x * moved_x + moved_z * moved_z)) * 0.6);
            const x = MathHelper.floorDouble(self.pos_x);
            const y = MathHelper.floorDouble(self.pos_y - @as(f64, @as(f32, 0.2)) - @as(f64, self.y_offset));
            const z = MathHelper.floorDouble(self.pos_z);
            var id = self.theWorld().getBlockId(x, y, z);
            if (self.theWorld().getBlockId(x, y -% 1, z) == Blocks.id.fence) {
                id = self.theWorld().getBlockId(x, y -% 1, z);
            }

            if (self.distance_walked_modified > @as(f32, @floatFromInt(self.next_step_distance)) and id > 0) {
                self.next_step_distance +%= 1;
                var sound = Block.blocksList[@intCast(id)].?.step_sound;
                var name: [StepSound.dir_buf_len]u8 = undefined;
                if (self.theWorld().getBlockId(x, y +% 1, z) == Blocks.id.snow) {
                    sound = Block.blocksList[@intCast(Blocks.id.snow)].?.step_sound;
                    self.theWorld().playSoundAtEntity(self, sound.placeSoundDir(&name), sound.getVolume() * 0.15, sound.getPitch());
                } else if (!oop.virtual(Material, "getIsLiquid", Block.blocksList[@intCast(id)].?.block_material, .{})) {
                    self.theWorld().playSoundAtEntity(self, sound.placeSoundDir(&name), sound.getVolume() * 0.15, sound.getPitch());
                }

                oop.virtual(Block, "onEntityWalking", Block.blocksList[@intCast(id)].?, .{ self.theWorld(), x, y, z, self });
            }
        }

        const x0 = MathHelper.floorDouble(self.bounding_box.min_x + 0.001);
        const y0 = MathHelper.floorDouble(self.bounding_box.min_y + 0.001);
        const z0 = MathHelper.floorDouble(self.bounding_box.min_z + 0.001);
        const x1 = MathHelper.floorDouble(self.bounding_box.max_x - 0.001);
        const y1 = MathHelper.floorDouble(self.bounding_box.max_y - 0.001);
        const z1 = MathHelper.floorDouble(self.bounding_box.max_z - 0.001);
        if (self.theWorld().checkChunksExist(x0, y0, z0, x1, y1, z1)) {
            var x = x0;
            while (x <= x1) : (x +%= 1) {
                var y = y0;
                while (y <= y1) : (y +%= 1) {
                    var z = z0;
                    while (z <= z1) : (z +%= 1) {
                        const id = self.theWorld().getBlockId(x, y, z);
                        if (id > 0) {
                            oop.virtual(Block, "onEntityCollidedWithBlock", Block.blocksList[@intCast(id)].?, .{ self.theWorld(), x, y, z, self });
                        }
                    }
                }
            }
        }

        const wet = self.isWet();
        if (self.theWorld().isBoundingBoxBurning(self.bounding_box.getInsetBoundingBox(0.001, 0.001, 0.001))) {
            oop.virtual(Entity, "dealFireDamage", self, .{1});
            if (!wet) {
                self.fire +%= 1;
                if (self.fire == 0) {
                    self.fire = 300;
                }
            }
        } else if (self.fire <= 0) {
            self.fire = 0 -% self.fire_resistance;
        }

        if (wet and self.fire > 0) {
            const first = self.rand.nextFloat();
            const second = self.rand.nextFloat();
            self.theWorld().playSoundAtEntity(self, "random.fizz", 0.7, 1.6 + (first - second) * 0.4);
            self.fire = 0 -% self.fire_resistance;
        }
    }
}

/// java: Entity.canTriggerWalking()Z
pub fn canTriggerWalking(_: *Entity) bool {
    return true;
}

/// java: Entity.updateFallState(DZ)V
pub fn updateFallState(self: *Entity, dy: f64, on_ground: bool) void {
    if (on_ground) {
        if (self.fall_distance > 0.0) {
            oop.virtual(Entity, "fall", self, .{self.fall_distance});
            self.fall_distance = 0.0;
        }
    } else if (dy < 0.0) {
        self.fall_distance = @floatCast(@as(f64, self.fall_distance) - dy);
    }
}

/// java: Entity.getBoundingBox()LAxisAlignedBB;
pub fn getBoundingBox(_: *Entity) ?*AxisAlignedBB {
    return null;
}

/// java: Entity.dealFireDamage(I)V
pub fn dealFireDamage(self: *Entity, damage: i32) void {
    if (!self.is_immune_to_fire) {
        _ = oop.virtual(Entity, "attackEntityFrom", self, .{ null, damage });
    }
}

/// java: Entity.fall(F)V
pub fn fall(self: *Entity, distance: f32) void {
    if (self.ridden_by_entity) |rider| {
        oop.virtual(Entity, "fall", rider, .{distance});
    }
}

/// java: Entity.isWet()Z
pub fn isWet(self: *Entity) bool {
    return self.in_water or self.theWorld().canBlockBeRainedOn(MathHelper.floorDouble(self.pos_x), MathHelper.floorDouble(self.pos_y), MathHelper.floorDouble(self.pos_z));
}

/// java: Entity.isInWater()Z
pub fn isInWater(self: *Entity) bool {
    return self.in_water;
}

/// java: Entity.handleWaterMovement()Z
pub fn handleWaterMovement(self: *Entity) bool {
    return self.theWorld().handleMaterialAcceleration(self.bounding_box.expand(0.0, @as(f64, @as(f32, -0.4)), 0.0).getInsetBoundingBox(0.001, 0.001, 0.001), Material.water, self);
}

/// java: Entity.isInsideOfMaterial(LMaterial;)Z
pub fn isInsideOfMaterial(self: *Entity, material: *Material) bool {
    const eye = self.pos_y + @as(f64, oop.virtual(Entity, "getEyeHeight", self, .{}));
    const x = MathHelper.floorDouble(self.pos_x);
    const y = MathHelper.floorFloat(@floatFromInt(MathHelper.floorDouble(eye)));
    const z = MathHelper.floorDouble(self.pos_z);
    const id = self.theWorld().getBlockId(x, y, z);
    if (id != 0 and Block.blocksList[@intCast(id)].?.block_material == material) {
        const air = BlockFluid.getPercentAir(self.theWorld().getBlockMetadata(x, y, z)) - @as(f32, 1.0) / 9.0;
        const surface = @as(f32, @floatFromInt(y +% 1)) - air;
        return eye < @as(f64, surface);
    } else {
        return false;
    }
}

/// java: Entity.getEyeHeight()F
pub fn getEyeHeight(_: *Entity) f32 {
    return 0.0;
}

/// java: Entity.handleLavaMovement()Z
pub fn handleLavaMovement(self: *Entity) bool {
    return self.theWorld().isMaterialInBB(self.bounding_box.expand(@as(f64, @as(f32, -0.1)), @as(f64, @as(f32, -0.4)), @as(f64, @as(f32, -0.1))), Material.lava);
}

/// java: Entity.moveFlying(FFF)V
pub fn moveFlying(self: *Entity, strafe_in: f32, forward_in: f32, speed: f32) void {
    var strafe = strafe_in;
    var forward = forward_in;
    var length = MathHelper.sqrtFloat(strafe * strafe + forward * forward);
    if (!(length < 0.01)) {
        if (length < 1.0) {
            length = 1.0;
        }

        length = speed / length;
        strafe *= length;
        forward *= length;
        const pi: f32 = @floatCast(@as(f64, std.math.pi));
        const sin = MathHelper.sin(self.rotation_yaw * pi / 180.0);
        const cos = MathHelper.cos(self.rotation_yaw * pi / 180.0);
        self.motion_x += @as(f64, strafe * cos - forward * sin);
        self.motion_z += @as(f64, forward * cos + strafe * sin);
    }
}

/// java: Entity.getEntityBrightness(F)F
pub fn getEntityBrightness(self: *Entity, _: f32) f32 {
    const x = MathHelper.floorDouble(self.pos_x);
    const rise = (self.bounding_box.max_y - self.bounding_box.min_y) * 0.66;
    const y = MathHelper.floorDouble(self.pos_y - @as(f64, self.y_offset) + rise);
    const z = MathHelper.floorDouble(self.pos_z);
    if (self.theWorld().checkChunksExist(MathHelper.floorDouble(self.bounding_box.min_x), MathHelper.floorDouble(self.bounding_box.min_y), MathHelper.floorDouble(self.bounding_box.min_z), MathHelper.floorDouble(self.bounding_box.max_x), MathHelper.floorDouble(self.bounding_box.max_y), MathHelper.floorDouble(self.bounding_box.max_z))) {
        var light = self.theWorld().getLightBrightness(x, y, z);
        if (light < self.entity_brightness) {
            light = self.entity_brightness;
        }

        return light;
    } else {
        return self.entity_brightness;
    }
}

/// java: Entity.setWorld(LWorld;)V
pub fn setWorld(self: *Entity, world: *World) void {
    self.world_obj = world;
}

/// java: Entity.setPositionAndRotation(DDDFF)V
pub fn setPositionAndRotation(self: *Entity, x: f64, y: f64, z: f64, yaw: f32, pitch: f32) void {
    self.pos_x = x;
    self.prev_pos_x = x;
    self.pos_y = y;
    self.prev_pos_y = y;
    self.pos_z = z;
    self.prev_pos_z = z;
    self.rotation_yaw = yaw;
    self.prev_rotation_yaw = yaw;
    self.rotation_pitch = pitch;
    self.prev_rotation_pitch = pitch;
    self.y_size = 0.0;
    const turn: f64 = self.prev_rotation_yaw - yaw;
    if (turn < -180.0) {
        self.prev_rotation_yaw += 360.0;
    }

    if (turn >= 180.0) {
        self.prev_rotation_yaw -= 360.0;
    }

    self.setPosition(self.pos_x, self.pos_y, self.pos_z);
    self.setRotation(yaw, pitch);
}

/// java: Entity.setLocationAndAngles(DDDFF)V
pub fn setLocationAndAngles(self: *Entity, x: f64, y: f64, z: f64, yaw: f32, pitch: f32) void {
    self.pos_x = x;
    self.prev_pos_x = x;
    self.last_tick_pos_x = x;
    self.pos_y = y + @as(f64, self.y_offset);
    self.prev_pos_y = self.pos_y;
    self.last_tick_pos_y = self.pos_y;
    self.pos_z = z;
    self.prev_pos_z = z;
    self.last_tick_pos_z = z;
    self.rotation_yaw = yaw;
    self.rotation_pitch = pitch;
    self.setPosition(self.pos_x, self.pos_y, self.pos_z);
}

/// java: Entity.getDistanceToEntity(LEntity;)F
pub fn getDistanceToEntity(self: *Entity, other: *const Entity) f32 {
    const dx: f32 = @floatCast(self.pos_x - other.pos_x);
    const dy: f32 = @floatCast(self.pos_y - other.pos_y);
    const dz: f32 = @floatCast(self.pos_z - other.pos_z);
    return MathHelper.sqrtFloat(dx * dx + dy * dy + dz * dz);
}

/// java: Entity.getDistanceSq(DDD)D
pub fn getDistanceSq(self: *Entity, x: f64, y: f64, z: f64) f64 {
    const dx = self.pos_x - x;
    const dy = self.pos_y - y;
    const dz = self.pos_z - z;
    return dx * dx + dy * dy + dz * dz;
}

/// java: Entity.getDistance(DDD)D
pub fn getDistance(self: *Entity, x: f64, y: f64, z: f64) f64 {
    const dx = self.pos_x - x;
    const dy = self.pos_y - y;
    const dz = self.pos_z - z;
    return MathHelper.sqrtDouble(dx * dx + dy * dy + dz * dz);
}

/// java: Entity.getDistanceSqToEntity(LEntity;)D
pub fn getDistanceSqToEntity(self: *Entity, other: *const Entity) f64 {
    const dx = self.pos_x - other.pos_x;
    const dy = self.pos_y - other.pos_y;
    const dz = self.pos_z - other.pos_z;
    return dx * dx + dy * dy + dz * dz;
}

/// java: Entity.onCollideWithPlayer(LEntityPlayer;)V
pub fn onCollideWithPlayer(_: *Entity, _: *EntityPlayer) void {}

/// java: Entity.applyEntityCollision(LEntity;)V
pub fn applyEntityCollision(self: *Entity, other: *Entity) void {
    if (other.ridden_by_entity != self and other.riding_entity != self) {
        var dx = other.pos_x - self.pos_x;
        var dz = other.pos_z - self.pos_z;
        var far = MathHelper.absMax(dx, dz);
        if (far >= @as(f64, @as(f32, 0.01))) {
            far = @as(f64, MathHelper.sqrtDouble(far));
            dx /= far;
            dz /= far;
            var scale = 1.0 / far;
            if (scale > 1.0) {
                scale = 1.0;
            }

            dx *= scale;
            dz *= scale;
            dx *= @as(f64, @as(f32, 0.05));
            dz *= @as(f64, @as(f32, 0.05));
            dx *= @as(f64, 1.0 - self.entity_collision_reduction);
            dz *= @as(f64, 1.0 - self.entity_collision_reduction);
            oop.virtual(Entity, "addVelocity", self, .{ -dx, 0.0, -dz });
            oop.virtual(Entity, "addVelocity", other, .{ dx, 0.0, dz });
        }
    }
}

/// java: Entity.addVelocity(DDD)V
pub fn addVelocity(self: *Entity, x: f64, y: f64, z: f64) void {
    self.motion_x += x;
    self.motion_y += y;
    self.motion_z += z;
}

/// java: Entity.setBeenAttacked()V
pub fn setBeenAttacked(self: *Entity) void {
    self.been_attacked = true;
}

/// java: Entity.attackEntityFrom(LEntity;I)Z
pub fn attackEntityFrom(self: *Entity, attacker: ?*Entity, damage: i32) bool {
    if (self.attack_hook) |attack| return attack(self, attacker, damage);
    self.setBeenAttacked();
    return false;
}

/// java: Entity.canBeCollidedWith()Z
pub fn canBeCollidedWith(_: *Entity) bool {
    return false;
}

/// java: Entity.canBePushed()Z
pub fn canBePushed(_: *Entity) bool {
    return false;
}

/// java: Entity.addToPlayerScore(LEntity;I)V
pub fn addToPlayerScore(_: *Entity, _: *Entity, _: i32) void {}

/// java: Entity.isInRangeToRenderVec3D(LVec3D;)Z
pub fn isInRangeToRenderVec3D(self: *Entity, from: Vec3D) bool {
    const dx = self.pos_x - from.x_coord;
    const dy = self.pos_y - from.y_coord;
    const dz = self.pos_z - from.z_coord;
    const distance = dx * dx + dy * dy + dz * dz;
    return oop.virtual(Entity, "isInRangeToRenderDist", self, .{distance});
}

/// java: Entity.isInRangeToRenderDist(D)Z
pub fn isInRangeToRenderDist(self: *Entity, distance: f64) bool {
    var range = self.bounding_box.getAverageEdgeLength();
    range *= 64.0 * self.render_distance_weight;
    return distance < range * range;
}

/// java: Entity.getEntityTexture()Ljava/lang/String;
pub fn getEntityTexture(_: *Entity) ?[]const u8 {
    return null;
}

/// java: Entity.addEntityID(LNBTTagCompound;)Z
pub fn addEntityID(self: *Entity, tag: *NBTTagCompound) bool {
    const name = self.getEntityString();
    if (!self.is_dead and name != null) {
        tag.setString("id", name.?) catch @panic("OOM");
        self.writeToNBT(tag);
        return true;
    } else {
        return false;
    }
}

/// java: Entity.writeToNBT(LNBTTagCompound;)V
pub fn writeToNBT(self: *Entity, tag: *NBTTagCompound) void {
    const gpa = tag.base.gpa;
    tag.setTag("Pos", &newDoubleNBTList(gpa, &.{ self.pos_x, self.pos_y + @as(f64, self.y_size), self.pos_z }).base) catch @panic("OOM");
    tag.setTag("Motion", &newDoubleNBTList(gpa, &.{ self.motion_x, self.motion_y, self.motion_z }).base) catch @panic("OOM");
    tag.setTag("Rotation", &newFloatNBTList(gpa, &.{ self.rotation_yaw, self.rotation_pitch }).base) catch @panic("OOM");
    tag.setFloat("FallDistance", self.fall_distance) catch @panic("OOM");
    tag.setShort("Fire", java.int.i2s(self.fire)) catch @panic("OOM");
    tag.setShort("Air", java.int.i2s(self.air)) catch @panic("OOM");
    tag.setBoolean("OnGround", self.on_ground) catch @panic("OOM");
    oop.virtual(Entity, "writeEntityToNBT", self, .{tag});
}

fn doubleAt(list: *const NBTTagList, index: i32) f64 {
    return oop.cast(NBTTagDouble, list.tagAt(index)).double_value;
}

fn floatAt(list: *const NBTTagList, index: i32) f32 {
    return oop.cast(NBTTagFloat, list.tagAt(index)).float_value;
}

/// java: Entity.readFromNBT(LNBTTagCompound;)V
pub fn readFromNBT(self: *Entity, tag: *NBTTagCompound) void {
    const pos = tag.getTagList("Pos") catch @panic("OOM");
    const motion = tag.getTagList("Motion") catch @panic("OOM");
    const rotation = tag.getTagList("Rotation") catch @panic("OOM");
    self.motion_x = doubleAt(motion, 0);
    self.motion_y = doubleAt(motion, 1);
    self.motion_z = doubleAt(motion, 2);
    if (@abs(self.motion_x) > 10.0) {
        self.motion_x = 0.0;
    }

    if (@abs(self.motion_y) > 10.0) {
        self.motion_y = 0.0;
    }

    if (@abs(self.motion_z) > 10.0) {
        self.motion_z = 0.0;
    }

    self.pos_x = doubleAt(pos, 0);
    self.last_tick_pos_x = self.pos_x;
    self.prev_pos_x = self.pos_x;
    self.pos_y = doubleAt(pos, 1);
    self.last_tick_pos_y = self.pos_y;
    self.prev_pos_y = self.pos_y;
    self.pos_z = doubleAt(pos, 2);
    self.last_tick_pos_z = self.pos_z;
    self.prev_pos_z = self.pos_z;
    self.rotation_yaw = floatAt(rotation, 0);
    self.prev_rotation_yaw = self.rotation_yaw;
    self.rotation_pitch = floatAt(rotation, 1);
    self.prev_rotation_pitch = self.rotation_pitch;
    self.fall_distance = tag.getFloat("FallDistance");
    self.fire = tag.getShort("Fire");
    self.air = tag.getShort("Air");
    self.on_ground = tag.getBoolean("OnGround");
    self.setPosition(self.pos_x, self.pos_y, self.pos_z);
    self.setRotation(self.rotation_yaw, self.rotation_pitch);
    oop.virtual(Entity, "readEntityFromNBT", self, .{tag});
}

/// java: Entity.getEntityString()Ljava/lang/String;
pub fn getEntityString(self: *Entity) ?[]const u8 {
    return EntityList.getEntityString(self);
}

/// java: Entity.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(_: *Entity, _: *NBTTagCompound) void {}

/// java: Entity.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(_: *Entity, _: *NBTTagCompound) void {}

/// java: Entity.newDoubleNBTList([D)LNBTTagList;
pub fn newDoubleNBTList(gpa: std.mem.Allocator, values: []const f64) *NBTTagList {
    const list = NBTTagList.init(gpa) catch @panic("OOM");
    for (values) |value| {
        const item = NBTTagDouble.initValue(gpa, value) catch @panic("OOM");
        list.setTag(&item.base) catch @panic("OOM");
    }
    return list;
}

/// java: Entity.newFloatNBTList([F)LNBTTagList;
pub fn newFloatNBTList(gpa: std.mem.Allocator, values: []const f32) *NBTTagList {
    const list = NBTTagList.init(gpa) catch @panic("OOM");
    for (values) |value| {
        const item = NBTTagFloat.initValue(gpa, value) catch @panic("OOM");
        list.setTag(&item.base) catch @panic("OOM");
    }
    return list;
}

/// java: Entity.getShadowSize()F
pub fn getShadowSize(self: *Entity) f32 {
    return self.height / 2.0;
}

/// java: Entity.dropItem(II)LEntityItem;
pub fn dropItem(self: *Entity, id: i32, count: i32) *EntityItem {
    return self.dropItemWithOffset(id, count, 0.0);
}

/// java: Entity.dropItemWithOffset(IIF)LEntityItem;
pub fn dropItemWithOffset(self: *Entity, id: i32, count: i32, rise: f32) *EntityItem {
    return self.entityDropItem(.init(id, count, 0), rise);
}

/// java: Entity.entityDropItem(LItemStack;F)LEntityItem;
pub fn entityDropItem(self: *Entity, stack: ItemStack, rise: f32) *EntityItem {
    const item = EntityItem.create(self.theWorld(), self.pos_x, self.pos_y + @as(f64, rise), self.pos_z, stack);
    item.delay_before_can_pickup = 10;
    _ = self.theWorld().entityJoinedWorld(oop.cast(Entity, item));
    return item;
}

/// java: Entity.isEntityAlive()Z
pub fn isEntityAlive(self: *Entity) bool {
    return !self.is_dead;
}

/// java: Entity.isEntityInsideOpaqueBlock()Z
pub fn isEntityInsideOpaqueBlock(self: *Entity) bool {
    var i: i32 = 0;
    while (i < 8) : (i += 1) {
        const off_x = (@as(f32, @floatFromInt(java.int.irem(i, 2))) - 0.5) * self.width * 0.9;
        const off_y = (@as(f32, @floatFromInt(java.int.irem(i >> 1, 2))) - 0.5) * 0.1;
        const off_z = (@as(f32, @floatFromInt(java.int.irem(i >> 2, 2))) - 0.5) * self.width * 0.9;
        const x = MathHelper.floorDouble(self.pos_x + @as(f64, off_x));
        const y = MathHelper.floorDouble(self.pos_y + @as(f64, oop.virtual(Entity, "getEyeHeight", self, .{})) + @as(f64, off_y));
        const z = MathHelper.floorDouble(self.pos_z + @as(f64, off_z));
        if (self.theWorld().isBlockNormalCube(x, y, z)) {
            return true;
        }
    }

    return false;
}

/// java: Entity.interact(LEntityPlayer;)Z
pub fn interact(_: *Entity, _: *EntityPlayer) bool {
    return false;
}

/// java: Entity.getCollisionBox(LEntity;)LAxisAlignedBB;
pub fn getCollisionBox(_: *Entity, _: *Entity) ?*AxisAlignedBB {
    return null;
}

/// java: Entity.updateRidden()V
pub fn updateRidden(self: *Entity) void {
    if (self.update_hook) |update| return update(self);
    if (self.riding_entity.?.is_dead) {
        self.riding_entity = null;
    } else {
        self.motion_x = 0.0;
        self.motion_y = 0.0;
        self.motion_z = 0.0;
        oop.virtual(Entity, "onUpdate", self, .{});
        if (self.riding_entity) |mount| {
            oop.virtual(Entity, "updateRiderPosition", mount, .{});
            self.entity_rider_yaw_delta += @as(f64, mount.rotation_yaw - mount.prev_rotation_yaw);
            self.entity_rider_pitch_delta += @as(f64, mount.rotation_pitch - mount.prev_rotation_pitch);
            while (self.entity_rider_yaw_delta >= 180.0) {
                self.entity_rider_yaw_delta -= 360.0;
            }

            while (self.entity_rider_yaw_delta < -180.0) {
                self.entity_rider_yaw_delta += 360.0;
            }

            while (self.entity_rider_pitch_delta >= 180.0) {
                self.entity_rider_pitch_delta -= 360.0;
            }

            while (self.entity_rider_pitch_delta < -180.0) {
                self.entity_rider_pitch_delta += 360.0;
            }

            var yaw = self.entity_rider_yaw_delta * 0.5;
            var pitch = self.entity_rider_pitch_delta * 0.5;
            const limit: f32 = 10.0;
            if (yaw > @as(f64, limit)) {
                yaw = @as(f64, limit);
            }

            if (yaw < @as(f64, -limit)) {
                yaw = @as(f64, -limit);
            }

            if (pitch > @as(f64, limit)) {
                pitch = @as(f64, limit);
            }

            if (pitch < @as(f64, -limit)) {
                pitch = @as(f64, -limit);
            }

            self.entity_rider_yaw_delta -= yaw;
            self.entity_rider_pitch_delta -= pitch;
            self.rotation_yaw = @floatCast(@as(f64, self.rotation_yaw) + yaw);
            self.rotation_pitch = @floatCast(@as(f64, self.rotation_pitch) + pitch);
        }
    }
}

/// java: Entity.updateRiderPosition()V
pub fn updateRiderPosition(self: *Entity) void {
    const rider = self.ridden_by_entity.?;
    rider.setPosition(self.pos_x, self.pos_y + oop.virtual(Entity, "getMountedYOffset", self, .{}) + oop.virtual(Entity, "getYOffset", rider, .{}), self.pos_z);
}

/// java: Entity.getYOffset()D
pub fn getYOffset(self: *Entity) f64 {
    return @as(f64, self.y_offset);
}

/// java: Entity.getMountedYOffset()D
pub fn getMountedYOffset(self: *Entity) f64 {
    return @as(f64, self.height) * 0.75;
}

/// java: Entity.mountEntity(LEntity;)V
pub fn mountEntity(self: *Entity, target: ?*Entity) void {
    self.entity_rider_pitch_delta = 0.0;
    self.entity_rider_yaw_delta = 0.0;
    if (target == null) {
        if (self.riding_entity) |mount| {
            self.setLocationAndAngles(mount.pos_x, mount.bounding_box.min_y + @as(f64, mount.height), mount.pos_z, self.rotation_yaw, self.rotation_pitch);
            mount.ridden_by_entity = null;
        }

        self.riding_entity = null;
    } else if (self.riding_entity == target) {
        const mount = target.?;
        mount.ridden_by_entity = null;
        self.riding_entity = null;
        self.setLocationAndAngles(mount.pos_x, mount.bounding_box.min_y + @as(f64, mount.height), mount.pos_z, self.rotation_yaw, self.rotation_pitch);
    } else {
        const mount = target.?;
        if (self.riding_entity) |old| {
            old.ridden_by_entity = null;
        }

        if (mount.ridden_by_entity) |other| {
            other.riding_entity = null;
        }

        self.riding_entity = mount;
        mount.ridden_by_entity = self;
    }
}

/// java: Entity.setPositionAndRotation2(DDDFFI)V
pub fn setPositionAndRotation2(self: *Entity, x: f64, y_in: f64, z: f64, yaw: f32, pitch: f32, _: i32) void {
    var y = y_in;
    self.setPosition(x, y, z);
    self.setRotation(yaw, pitch);
    const boxes = self.theWorld().getCollidingBoundingBoxes(self, self.bounding_box.getInsetBoundingBox(1.0 / 32.0, 0.0, 1.0 / 32.0));
    if (boxes.len > 0) {
        var top: f64 = 0.0;

        for (boxes) |box| {
            if (box.max_y > top) {
                top = box.max_y;
            }
        }

        y += top - self.bounding_box.min_y;
        self.setPosition(x, y, z);
    }
}

/// java: Entity.getCollisionBorderSize()F
pub fn getCollisionBorderSize(_: *Entity) f32 {
    return 0.1;
}

/// java: Entity.getLookVec()LVec3D;
pub fn getLookVec(_: *Entity) ?Vec3D {
    return null;
}

/// java: Entity.setInPortal()V
pub fn setInPortal(_: *Entity) void {}

/// java: Entity.setVelocity(DDD)V
pub fn setVelocity(self: *Entity, x: f64, y: f64, z: f64) void {
    self.motion_x = x;
    self.motion_y = y;
    self.motion_z = z;
}

/// java: Entity.handleHealthUpdate(B)V
pub fn handleHealthUpdate(_: *Entity, _: i8) void {}

/// java: Entity.performHurtAnimation()V
pub fn performHurtAnimation(_: *Entity) void {}

/// java: Entity.updateCloak()V
pub fn updateCloak(_: *Entity) void {}

/// java: Entity.outfitWithItem(III)V
pub fn outfitWithItem(_: *Entity, _: i32, _: i32, _: i32) void {}

/// java: Entity.isBurning()Z
pub fn isBurning(self: *Entity) bool {
    return self.fire > 0 or self.getEntityFlag(0);
}

/// java: Entity.isRiding()Z
pub fn isRiding(self: *Entity) bool {
    return self.riding_entity != null or self.getEntityFlag(2);
}

/// java: Entity.isSneaking()Z
pub fn isSneaking(self: *Entity) bool {
    return self.getEntityFlag(1);
}

/// java: Entity.getEntityFlag(I)Z
pub fn getEntityFlag(self: *Entity, flag: i32) bool {
    return (@as(i32, self.data_watcher.getWatchableObjectByte(0)) & java.int.ishl(1, flag)) != 0;
}

/// java: Entity.setEntityFlag(IZ)V
pub fn setEntityFlag(self: *Entity, flag: i32, value: bool) void {
    const flags: i32 = self.data_watcher.getWatchableObjectByte(0);
    const next = if (value) flags | java.int.ishl(1, flag) else flags & ~java.int.ishl(1, flag);
    self.data_watcher.updateObject(self.gpa, 0, .{ .byte = java.int.i2b(next) }) catch @panic("OOM");
}

/// java: Entity.setSneaking(Z)V
pub fn setSneaking(self: *Entity, value: bool) void {
    self.setEntityFlag(1, value);
}

/// java: Entity.getInventory()[LItemStack;
pub fn getInventory(_: *Entity) ?[]?*ItemStack {
    return null;
}

/// java: Entity.onStruckByLightning(LEntityLightningBolt;)V
pub fn onStruckByLightning(self: *Entity, _: ?*EntityLightningBolt) void {
    oop.virtual(Entity, "dealFireDamage", self, .{5});
    self.fire +%= 1;
    if (self.fire == 0) {
        self.fire = 300;
    }
}

/// java: Entity.onKillEntity(LEntityLiving;)V
pub fn onKillEntity(_: *Entity, _: *EntityLiving) void {}

/// java: Entity.pushOutOfBlocks(DDD)Z
pub fn pushOutOfBlocks(self: *Entity, px: f64, py: f64, pz: f64) bool {
    const x = MathHelper.floorDouble(px);
    const y = MathHelper.floorDouble(py);
    const z = MathHelper.floorDouble(pz);
    const fx = px - @as(f64, @floatFromInt(x));
    const fy = py - @as(f64, @floatFromInt(y));
    const fz = pz - @as(f64, @floatFromInt(z));
    const world = self.theWorld();
    if (world.isBlockNormalCube(x, y, z)) {
        const west = !world.isBlockNormalCube(x -% 1, y, z);
        const east = !world.isBlockNormalCube(x +% 1, y, z);
        const down = !world.isBlockNormalCube(x, y -% 1, z);
        const up = !world.isBlockNormalCube(x, y +% 1, z);
        const north = !world.isBlockNormalCube(x, y, z -% 1);
        const south = !world.isBlockNormalCube(x, y, z +% 1);
        var side: i8 = -1;
        var best: f64 = 9999.0;
        if (west and fx < best) {
            best = fx;
            side = 0;
        }

        if (east and 1.0 - fx < best) {
            best = 1.0 - fx;
            side = 1;
        }

        if (down and fy < best) {
            best = fy;
            side = 2;
        }

        if (up and 1.0 - fy < best) {
            best = 1.0 - fy;
            side = 3;
        }

        if (north and fz < best) {
            best = fz;
            side = 4;
        }

        if (south and 1.0 - fz < best) {
            best = 1.0 - fz;
            side = 5;
        }

        const speed: f32 = self.rand.nextFloat() * 0.2 + 0.1;
        if (side == 0) self.motion_x = @as(f64, -speed);
        if (side == 1) self.motion_x = @as(f64, speed);
        if (side == 2) self.motion_y = @as(f64, -speed);
        if (side == 3) self.motion_y = @as(f64, speed);
        if (side == 4) self.motion_z = @as(f64, -speed);
        if (side == 5) self.motion_z = @as(f64, speed);
    }

    return false;
}

pub fn ridingEntity(self: *Entity) ?*Entity {
    return self.riding_entity;
}

pub fn riddenByEntity(self: *Entity) ?*Entity {
    return self.ridden_by_entity;
}
