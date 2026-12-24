const std = @import("std");

const java = @import("java");

const Blocks = @import("../block/Blocks.zig");
const Entity = @import("../entity/Entity.zig");
const EntityArrow = @import("../entity/EntityArrow.zig");
const EntityBoat = @import("../entity/EntityBoat.zig");
const EntityEgg = @import("../entity/EntityEgg.zig");
const EntityFallingSand = @import("../entity/EntityFallingSand.zig");
const EntityFireball = @import("../entity/EntityFireball.zig");
const EntityFish = @import("../entity/EntityFish.zig");
const EntityItem = @import("../entity/EntityItem.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityMinecart = @import("../entity/EntityMinecart.zig");
const EntityPainting = @import("../entity/EntityPainting.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const EntitySnowball = @import("../entity/EntitySnowball.zig");
const EntityTNTPrimed = @import("../entity/EntityTNTPrimed.zig");
const ItemStack = @import("../item/ItemStack.zig");
const Packet = @import("../net/Packet.zig");
const Packet17Sleep = @import("../net/Packet17Sleep.zig");
const Packet20NamedEntitySpawn = @import("../net/Packet20NamedEntitySpawn.zig");
const Packet21PickupSpawn = @import("../net/Packet21PickupSpawn.zig");
const Packet23VehicleSpawn = @import("../net/Packet23VehicleSpawn.zig");
const Packet24MobSpawn = @import("../net/Packet24MobSpawn.zig");
const Packet25EntityPainting = @import("../net/Packet25EntityPainting.zig");
const Packet28EntityVelocity = @import("../net/Packet28EntityVelocity.zig");
const Packet29DestroyEntity = @import("../net/Packet29DestroyEntity.zig");
const Packet31RelEntityMove = @import("../net/Packet31RelEntityMove.zig");
const Packet32EntityLook = @import("../net/Packet32EntityLook.zig");
const Packet33RelEntityMoveLook = @import("../net/Packet33RelEntityMoveLook.zig");
const Packet34EntityTeleport = @import("../net/Packet34EntityTeleport.zig");
const Packet40EntityMetadata = @import("../net/Packet40EntityMetadata.zig");
const Packet5PlayerInventory = @import("../net/Packet5PlayerInventory.zig");
const MathHelper = @import("../util/MathHelper.zig");
const ItemInWorldManager = @import("../world/ItemInWorldManager.zig");
const EntityTracker = @import("EntityTracker.zig");

const EntityTrackerEntry = @This();

const oop = java.oop;
const EntityPlayerMP = ItemInWorldManager.EntityPlayerMP;
pub const PlayerSet = java.HashSet(*EntityPlayerMP, PlayerContext);

pub const PlayerContext = struct {
    pub fn hashCode(k: *EntityPlayerMP) i32 {
        return oop.cast(Entity, &k.base).hashCode();
    }

    pub fn equals(a: *EntityPlayerMP, b: *EntityPlayerMP) bool {
        return oop.cast(Entity, &a.base).equals(oop.cast(Entity, &b.base));
    }
};

gpa: std.mem.Allocator,
tracked_entity: *Entity,
tracking_distance_threshold: i32,
field_9234_e: i32,
encoded_pos_x: i32 = 0,
encoded_pos_y: i32 = 0,
encoded_pos_z: i32 = 0,
encoded_rotation_yaw: i32 = 0,
encoded_rotation_pitch: i32 = 0,
last_tracked_entity_motion_x: f64 = 0,
last_tracked_entity_motion_y: f64 = 0,
last_tracked_entity_motion_z: f64 = 0,
update_counter: i32 = 0,
last_tracked_entity_pos_x: f64 = 0,
last_tracked_entity_pos_y: f64 = 0,
last_tracked_entity_pos_z: f64 = 0,
first_update_done: bool = false,
should_send_motion_updates: bool,
field_28165_t: i32 = 0,
player_entities_updated: bool = false,
tracked_players: PlayerSet = .empty,

/// java: EntityTrackerEntry.<init>(LEntity;IIZ)V
pub fn init(gpa: std.mem.Allocator, var1: *Entity, var2: i32, var3: i32, var4: bool) !*EntityTrackerEntry {
    const self = try gpa.create(EntityTrackerEntry);
    self.* = .{
        .gpa = gpa,
        .tracked_entity = var1,
        .tracking_distance_threshold = var2,
        .field_9234_e = var3,
        .should_send_motion_updates = var4,
    };
    self.encoded_pos_x = MathHelper.floorDouble(var1.pos_x * 32.0);
    self.encoded_pos_y = MathHelper.floorDouble(var1.pos_y * 32.0);
    self.encoded_pos_z = MathHelper.floorDouble(var1.pos_z * 32.0);
    self.encoded_rotation_yaw = MathHelper.floorFloat(var1.rotation_yaw * 256.0 / 360.0);
    self.encoded_rotation_pitch = MathHelper.floorFloat(var1.rotation_pitch * 256.0 / 360.0);
    return self;
}

pub fn destroy(self: *EntityTrackerEntry) void {
    const gpa = self.gpa;
    self.tracked_players.deinit(gpa);
    gpa.destroy(self);
}

/// java: EntityTrackerEntry.equals(Ljava/lang/Object;)Z
pub fn equals(self: *const EntityTrackerEntry, other: *const EntityTrackerEntry) bool {
    return other.tracked_entity.entity_id == self.tracked_entity.entity_id;
}

/// java: EntityTrackerEntry.hashCode()I
pub fn hashCode(self: *const EntityTrackerEntry) i32 {
    return self.tracked_entity.entity_id;
}

/// java: EntityTrackerEntry.updatePlayerList(Ljava/util/List;)V
pub fn updatePlayerList(self: *EntityTrackerEntry, var1: []const *EntityPlayer) !void {
    const entity = self.tracked_entity;
    self.player_entities_updated = false;
    if (!self.first_update_done or entity.getDistanceSq(self.last_tracked_entity_pos_x, self.last_tracked_entity_pos_y, self.last_tracked_entity_pos_z) > 16.0) {
        self.last_tracked_entity_pos_x = entity.pos_x;
        self.last_tracked_entity_pos_y = entity.pos_y;
        self.last_tracked_entity_pos_z = entity.pos_z;
        self.first_update_done = true;
        self.player_entities_updated = true;
        try self.updatePlayerEntities(var1);
    }

    self.field_28165_t +%= 1;
    self.update_counter +%= 1;
    if (java.int.irem(self.update_counter, self.field_9234_e) == 0) {
        const var2 = MathHelper.floorDouble(entity.pos_x * 32.0);
        const var3 = MathHelper.floorDouble(entity.pos_y * 32.0);
        const var4 = MathHelper.floorDouble(entity.pos_z * 32.0);
        const var5 = MathHelper.floorFloat(entity.rotation_yaw * 256.0 / 360.0);
        const var6 = MathHelper.floorFloat(entity.rotation_pitch * 256.0 / 360.0);
        const var7 = var2 -% self.encoded_pos_x;
        const var8 = var3 -% self.encoded_pos_y;
        const var9 = var4 -% self.encoded_pos_z;
        var var10: ?*Packet = null;
        defer if (var10) |packet| packet.release();
        // The position itself, not the difference: a b1.7.3 bug.
        const var11 = java.Math.abs(var2) >= 8 or java.Math.abs(var3) >= 8 or java.Math.abs(var4) >= 8;
        const var12 = java.Math.abs(var5 -% self.encoded_rotation_yaw) >= 8 or java.Math.abs(var6 -% self.encoded_rotation_pitch) >= 8;
        const id = entity.entity_id;
        if (var7 >= -128 and var7 < 128 and var8 >= -128 and var8 < 128 and var9 >= -128 and var9 < 128 and self.field_28165_t <= 400) {
            if (var11 and var12) {
                var10 = &(try Packet33RelEntityMoveLook.initMoveLook(self.gpa, id, java.int.i2b(var7), java.int.i2b(var8), java.int.i2b(var9), java.int.i2b(var5), java.int.i2b(var6))).base.base;
            } else if (var11) {
                var10 = &(try Packet31RelEntityMove.initMove(self.gpa, id, java.int.i2b(var7), java.int.i2b(var8), java.int.i2b(var9))).base.base;
            } else if (var12) {
                var10 = &(try Packet32EntityLook.initLook(self.gpa, id, java.int.i2b(var5), java.int.i2b(var6))).base.base;
            }
        } else {
            self.field_28165_t = 0;
            entity.pos_x = @as(f64, @floatFromInt(var2)) / 32.0;
            entity.pos_y = @as(f64, @floatFromInt(var3)) / 32.0;
            entity.pos_z = @as(f64, @floatFromInt(var4)) / 32.0;
            var10 = &(try Packet34EntityTeleport.initPosition(self.gpa, id, var2, var3, var4, java.int.i2b(var5), java.int.i2b(var6))).base;
        }

        if (self.should_send_motion_updates) {
            const var13 = entity.motion_x - self.last_tracked_entity_motion_x;
            const var15 = entity.motion_y - self.last_tracked_entity_motion_y;
            const var17 = entity.motion_z - self.last_tracked_entity_motion_z;
            const var19: f64 = 0.02;
            const var21 = var13 * var13 + var15 * var15 + var17 * var17;
            if (var21 > var19 * var19 or var21 > 0.0 and entity.motion_x == 0.0 and entity.motion_y == 0.0 and entity.motion_z == 0.0) {
                self.last_tracked_entity_motion_x = entity.motion_x;
                self.last_tracked_entity_motion_y = entity.motion_y;
                self.last_tracked_entity_motion_z = entity.motion_z;
                const velocity = try Packet28EntityVelocity.initVelocity(self.gpa, id, self.last_tracked_entity_motion_x, self.last_tracked_entity_motion_y, self.last_tracked_entity_motion_z);
                defer velocity.base.release();
                try self.sendPacketToTrackedPlayers(&velocity.base);
            }
        }

        if (var10) |packet| {
            try self.sendPacketToTrackedPlayers(packet);
        }

        const var23 = entity.getDataWatcher();
        if (var23.hasObjectChanged()) {
            const metadata = try Packet40EntityMetadata.initWatcher(self.gpa, id, var23);
            defer metadata.base.release();
            try self.sendPacketToTrackedPlayersAndTrackedEntity(&metadata.base);
        }

        if (var11) {
            self.encoded_pos_x = var2;
            self.encoded_pos_y = var3;
            self.encoded_pos_z = var4;
        }

        if (var12) {
            self.encoded_rotation_yaw = var5;
            self.encoded_rotation_pitch = var6;
        }
    }

    if (entity.been_attacked) {
        const velocity = try Packet28EntityVelocity.initEntity(self.gpa, entity);
        defer velocity.base.release();
        try self.sendPacketToTrackedPlayersAndTrackedEntity(&velocity.base);
        entity.been_attacked = false;
    }
}

/// java: EntityTrackerEntry.sendPacketToTrackedPlayers(LPacket;)V
pub fn sendPacketToTrackedPlayers(self: *EntityTrackerEntry, var1: *Packet) !void {
    var var2 = self.tracked_players.iterator();

    while (var2.next()) |node| {
        try node.key.player_net_server_handler.sendPacket(var1);
    }
}

/// java: EntityTrackerEntry.sendPacketToTrackedPlayersAndTrackedEntity(LPacket;)V
pub fn sendPacketToTrackedPlayersAndTrackedEntity(self: *EntityTrackerEntry, var1: *Packet) !void {
    try self.sendPacketToTrackedPlayers(var1);
    if (oop.instanceOf(EntityPlayer, self.tracked_entity)) {
        try EntityTracker.playerMP(oop.cast(EntityPlayer, self.tracked_entity)).player_net_server_handler.sendPacket(var1);
    }
}

/// java: EntityTrackerEntry.sendDestroyEntityPacketToTrackedPlayers()V
pub fn sendDestroyEntityPacketToTrackedPlayers(self: *EntityTrackerEntry) !void {
    const packet = try Packet29DestroyEntity.initId(self.gpa, self.tracked_entity.entity_id);
    defer packet.base.release();
    try self.sendPacketToTrackedPlayers(&packet.base);
}

/// java: EntityTrackerEntry.removeFromTrackedPlayers(LEntityPlayerMP;)V
pub fn removeFromTrackedPlayers(self: *EntityTrackerEntry, var1: *EntityPlayerMP) void {
    if (self.tracked_players.contains(var1)) {
        _ = self.tracked_players.remove(self.gpa, var1);
    }
}

// Takes over the reference of a new packet.
fn send(player: *EntityPlayerMP, packet: *Packet) !void {
    defer packet.release();
    try player.player_net_server_handler.sendPacket(packet);
}

/// java: EntityTrackerEntry.updatePlayerEntity(LEntityPlayerMP;)V
pub fn updatePlayerEntity(self: *EntityTrackerEntry, var1: *EntityPlayerMP) !void {
    const player = oop.cast(Entity, &var1.base);
    const entity = self.tracked_entity;
    if (player != entity) {
        const var2 = player.pos_x - @as(f64, @floatFromInt(java.int.idiv(self.encoded_pos_x, 32)));
        const var4 = player.pos_z - @as(f64, @floatFromInt(java.int.idiv(self.encoded_pos_z, 32)));
        const low: f64 = @floatFromInt(0 -% self.tracking_distance_threshold);
        const high: f64 = @floatFromInt(self.tracking_distance_threshold);
        if (var2 >= low and var2 <= high and var4 >= low and var4 <= high) {
            if (!self.tracked_players.contains(var1)) {
                _ = try self.tracked_players.add(self.gpa, var1);
                try send(var1, try self.getSpawnPacket());
                if (self.should_send_motion_updates) {
                    try send(var1, &(try Packet28EntityVelocity.initVelocity(self.gpa, entity.entity_id, entity.motion_x, entity.motion_y, entity.motion_z)).base);
                }

                // getInventory, which only EntityPlayerMP overrides.
                const var6: ?[]?ItemStack = if (oop.instanceOf(EntityPlayer, entity))
                    &EntityTracker.playerMP(oop.cast(EntityPlayer, entity)).player_inventory
                else
                    oop.virtual(Entity, "getInventory", entity, .{});
                if (var6) |inventory| {
                    var var7: usize = 0;
                    while (var7 < inventory.len) : (var7 += 1) {
                        const stack = if (inventory[var7]) |*s| s else null;
                        try send(var1, &(try Packet5PlayerInventory.initItem(self.gpa, entity.entity_id, @intCast(var7), stack)).base);
                    }
                }

                if (oop.instanceOf(EntityPlayer, entity)) {
                    const var8 = oop.cast(EntityPlayer, entity);
                    if (var8.isPlayerSleeping()) {
                        try send(var1, &(try Packet17Sleep.initSleep(self.gpa, entity, 0, MathHelper.floorDouble(entity.pos_x), MathHelper.floorDouble(entity.pos_y), MathHelper.floorDouble(entity.pos_z))).base);
                    }
                }
            }
        } else if (self.tracked_players.contains(var1)) {
            _ = self.tracked_players.remove(self.gpa, var1);
            try send(var1, &(try Packet29DestroyEntity.initId(self.gpa, entity.entity_id)).base);
        }
    }
}

/// java: EntityTrackerEntry.updatePlayerEntities(Ljava/util/List;)V
pub fn updatePlayerEntities(self: *EntityTrackerEntry, var1: []const *EntityPlayer) !void {
    var var2: usize = 0;
    while (var2 < var1.len) : (var2 += 1) {
        try self.updatePlayerEntity(EntityTracker.playerMP(var1[var2]));
    }
}

fn vehicle(self: *EntityTrackerEntry, kind: i32) !*Packet {
    return &(try Packet23VehicleSpawn.initVehicle(self.gpa, self.tracked_entity, kind)).base;
}

/// java: EntityTrackerEntry.getSpawnPacket()LPacket;
fn getSpawnPacket(self: *EntityTrackerEntry) !*Packet {
    const entity = self.tracked_entity;
    if (oop.instanceOf(EntityItem, entity)) {
        const var6 = oop.cast(EntityItem, entity);
        const var7 = try Packet21PickupSpawn.initItem(self.gpa, var6);
        entity.pos_x = @as(f64, @floatFromInt(var7.x_position)) / 32.0;
        entity.pos_y = @as(f64, @floatFromInt(var7.y_position)) / 32.0;
        entity.pos_z = @as(f64, @floatFromInt(var7.z_position)) / 32.0;
        return &var7.base;
    } else if (oop.instanceOf(EntityPlayer, entity)) {
        return &(try Packet20NamedEntitySpawn.initPlayer(self.gpa, oop.cast(EntityPlayer, entity))).base;
    } else {
        if (oop.instanceOf(EntityMinecart, entity)) {
            const var1 = oop.cast(EntityMinecart, entity);
            if (var1.minecart_type == 0) {
                return self.vehicle(10);
            }

            if (var1.minecart_type == 1) {
                return self.vehicle(11);
            }

            if (var1.minecart_type == 2) {
                return self.vehicle(12);
            }
        }

        if (oop.instanceOf(EntityBoat, entity)) {
            return self.vehicle(1);
        } else if (EntityTracker.isAnimals(entity)) {
            return &(try Packet24MobSpawn.initMob(self.gpa, oop.cast(EntityLiving, entity))).base;
        } else if (oop.instanceOf(EntityFish, entity)) {
            return self.vehicle(90);
        } else if (oop.instanceOf(EntityArrow, entity)) {
            const var5 = oop.cast(EntityArrow, entity).owner;
            const thrower = if (var5) |owner| owner.base.entity_id else entity.entity_id;
            return &(try Packet23VehicleSpawn.initThrown(self.gpa, entity, 60, thrower)).base;
        } else if (oop.instanceOf(EntitySnowball, entity)) {
            return self.vehicle(61);
        } else if (oop.instanceOf(EntityFireball, entity)) {
            const var4 = oop.cast(EntityFireball, entity);
            const owner = var4.field_9397_j orelse return error.NullPointerException;
            const var2 = try Packet23VehicleSpawn.initThrown(self.gpa, entity, 63, owner.base.entity_id);
            var2.field_28047_e = java.int.d2i(var4.field_9405_b * 8000.0);
            var2.field_28046_f = java.int.d2i(var4.field_9404_c * 8000.0);
            var2.field_28045_g = java.int.d2i(var4.field_9403_d * 8000.0);
            return &var2.base;
        } else if (oop.instanceOf(EntityEgg, entity)) {
            return self.vehicle(62);
        } else if (oop.instanceOf(EntityTNTPrimed, entity)) {
            return self.vehicle(50);
        } else {
            if (oop.instanceOf(EntityFallingSand, entity)) {
                const var3 = oop.cast(EntityFallingSand, entity);
                if (var3.block_id == Blocks.id.sand) {
                    return self.vehicle(70);
                }

                if (var3.block_id == Blocks.id.gravel) {
                    return self.vehicle(71);
                }
            }

            if (oop.instanceOf(EntityPainting, entity)) {
                return &(try Packet25EntityPainting.initPainting(self.gpa, oop.cast(EntityPainting, entity))).base;
            } else {
                return error.DontKnowHowToAddEntity;
            }
        }
    }
}

/// java: EntityTrackerEntry.removeTrackedPlayerSymmetric(LEntityPlayerMP;)V
pub fn removeTrackedPlayerSymmetric(self: *EntityTrackerEntry, var1: *EntityPlayerMP) !void {
    if (self.tracked_players.contains(var1)) {
        _ = self.tracked_players.remove(self.gpa, var1);
        try send(var1, &(try Packet29DestroyEntity.initId(self.gpa, self.tracked_entity.entity_id)).base);
    }
}
