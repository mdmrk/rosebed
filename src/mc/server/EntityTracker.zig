const std = @import("std");

const java = @import("java");

const Entity = @import("../entity/Entity.zig");
const EntityAnimal = @import("../entity/EntityAnimal.zig");
const EntityArrow = @import("../entity/EntityArrow.zig");
const EntityBoat = @import("../entity/EntityBoat.zig");
const EntityEgg = @import("../entity/EntityEgg.zig");
const EntityFallingSand = @import("../entity/EntityFallingSand.zig");
const EntityFireball = @import("../entity/EntityFireball.zig");
const EntityFish = @import("../entity/EntityFish.zig");
const EntityGhast = @import("../entity/EntityGhast.zig");
const EntityItem = @import("../entity/EntityItem.zig");
const EntityMinecart = @import("../entity/EntityMinecart.zig");
const EntityMob = @import("../entity/EntityMob.zig");
const EntityPainting = @import("../entity/EntityPainting.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const EntitySlime = @import("../entity/EntitySlime.zig");
const EntitySnowball = @import("../entity/EntitySnowball.zig");
const EntitySquid = @import("../entity/EntitySquid.zig");
const EntityTNTPrimed = @import("../entity/EntityTNTPrimed.zig");
const EntityWaterMob = @import("../entity/EntityWaterMob.zig");
const Packet = @import("../net/Packet.zig");
const MCHash = @import("../util/MCHash.zig");
const ItemInWorldManager = @import("../world/ItemInWorldManager.zig");
const EntityTrackerEntry = @import("EntityTrackerEntry.zig");
const ServerConfigurationManager = @import("ServerConfigurationManager.zig");

const EntityTracker = @This();

const oop = java.oop;
const EntityPlayerMP = ItemInWorldManager.EntityPlayerMP;
const MinecraftServer = ServerConfigurationManager.MinecraftServer;
pub const EntrySet = java.HashSet(*EntityTrackerEntry, EntryContext);

pub const EntryContext = struct {
    pub fn hashCode(k: *EntityTrackerEntry) i32 {
        return k.hashCode();
    }

    pub fn equals(a: *EntityTrackerEntry, b: *EntityTrackerEntry) bool {
        return a.equals(b);
    }
};

gpa: std.mem.Allocator,
tracked_entity_set: EntrySet = .empty,
tracked_entity_hash_table: MCHash,
mc_server: *MinecraftServer,
max_tracking_distance_threshold: i32,
field_28113_e: i32,

/// java: EntityTracker.<init>(LMinecraftServer;I)V
pub fn init(gpa: std.mem.Allocator, mc_server: *MinecraftServer, dimension: i32) !*EntityTracker {
    const self = try gpa.create(EntityTracker);
    errdefer gpa.destroy(self);
    var table: MCHash = try .init(gpa);
    errdefer table.deinit(gpa);
    self.* = .{
        .gpa = gpa,
        .tracked_entity_hash_table = table,
        .mc_server = mc_server,
        .field_28113_e = dimension,
        .max_tracking_distance_threshold = mc_server.config_manager.?.getMaxTrackingDistance(),
    };
    return self;
}

pub fn deinit(self: *EntityTracker) void {
    const gpa = self.gpa;
    var it = self.tracked_entity_set.iterator();
    while (it.next()) |node| node.key.destroy();
    self.tracked_entity_set.deinit(gpa);
    self.tracked_entity_hash_table.deinit(gpa);
    gpa.destroy(self);
}

// The classes that implement IAnimals, directly or through IMob.
pub fn isAnimals(entity: *Entity) bool {
    return oop.instanceOf(EntityAnimal, entity) or oop.instanceOf(EntityWaterMob, entity) or
        oop.instanceOf(EntityMob, entity) or oop.instanceOf(EntityGhast, entity) or oop.instanceOf(EntitySlime, entity);
}

// Every EntityPlayer of a server world is an EntityPlayerMP.
pub fn playerMP(player: *EntityPlayer) *EntityPlayerMP {
    return @alignCast(@fieldParentPtr("base", player));
}

/// java: EntityTracker.trackEntity(LEntity;)V
pub fn trackEntity(self: *EntityTracker, var1: *Entity) !void {
    if (oop.instanceOf(EntityPlayer, var1)) {
        try self.trackEntityRange(var1, 512, 2);
        const var2 = playerMP(oop.cast(EntityPlayer, var1));
        var var3 = self.tracked_entity_set.iterator();

        while (var3.next()) |node| {
            const var4 = node.key;
            if (var4.tracked_entity != oop.cast(Entity, &var2.base)) {
                try var4.updatePlayerEntity(var2);
            }
        }
    } else if (oop.instanceOf(EntityFish, var1)) {
        try self.trackEntityMotion(var1, 64, 5, true);
    } else if (oop.instanceOf(EntityArrow, var1)) {
        try self.trackEntityMotion(var1, 64, 20, false);
    } else if (oop.instanceOf(EntityFireball, var1)) {
        try self.trackEntityMotion(var1, 64, 10, false);
    } else if (oop.instanceOf(EntitySnowball, var1)) {
        try self.trackEntityMotion(var1, 64, 10, true);
    } else if (oop.instanceOf(EntityEgg, var1)) {
        try self.trackEntityMotion(var1, 64, 10, true);
    } else if (oop.instanceOf(EntityItem, var1)) {
        try self.trackEntityMotion(var1, 64, 20, true);
    } else if (oop.instanceOf(EntityMinecart, var1)) {
        try self.trackEntityMotion(var1, 160, 5, true);
    } else if (oop.instanceOf(EntityBoat, var1)) {
        try self.trackEntityMotion(var1, 160, 5, true);
    } else if (oop.instanceOf(EntitySquid, var1)) {
        try self.trackEntityMotion(var1, 160, 3, true);
    } else if (isAnimals(var1)) {
        try self.trackEntityRange(var1, 160, 3);
    } else if (oop.instanceOf(EntityTNTPrimed, var1)) {
        try self.trackEntityMotion(var1, 160, 10, true);
    } else if (oop.instanceOf(EntityFallingSand, var1)) {
        try self.trackEntityMotion(var1, 160, 20, true);
    } else if (oop.instanceOf(EntityPainting, var1)) {
        try self.trackEntityMotion(var1, 160, std.math.maxInt(i32), false);
    }
}

/// java: EntityTracker.trackEntity(LEntity;II)V
pub fn trackEntityRange(self: *EntityTracker, var1: *Entity, var2: i32, var3: i32) !void {
    try self.trackEntityMotion(var1, var2, var3, false);
}

/// java: EntityTracker.trackEntity(LEntity;IIZ)V
pub fn trackEntityMotion(self: *EntityTracker, var1: *Entity, range: i32, var3: i32, var4: bool) !void {
    var var2 = range;
    if (var2 > self.max_tracking_distance_threshold) {
        var2 = self.max_tracking_distance_threshold;
    }

    if (self.tracked_entity_hash_table.containsItem(var1.entity_id)) {
        return error.EntityAlreadyTracked;
    } else {
        const var5 = try EntityTrackerEntry.init(self.gpa, var1, var2, var3, var4);
        {
            errdefer var5.destroy();
            _ = try self.tracked_entity_set.add(self.gpa, var5);
        }
        try self.tracked_entity_hash_table.addKey(self.gpa, var1.entity_id, var5);
        try var5.updatePlayerEntities(self.mc_server.getWorldManager(self.field_28113_e).base.player_entities.items);
    }
}

/// java: EntityTracker.untrackEntity(LEntity;)V
pub fn untrackEntity(self: *EntityTracker, var1: *Entity) !void {
    if (oop.instanceOf(EntityPlayer, var1)) {
        const var2 = playerMP(oop.cast(EntityPlayer, var1));
        var var3 = self.tracked_entity_set.iterator();

        while (var3.next()) |node| {
            node.key.removeFromTrackedPlayers(var2);
        }
    }

    // removeObject, but the MCHash entry has to be freed here.
    if (self.tracked_entity_hash_table.removeEntry(var1.entity_id)) |removed| {
        const value = removed.value_entry;
        self.gpa.destroy(removed);
        const var5: *EntityTrackerEntry = @ptrCast(@alignCast(value orelse return));
        _ = self.tracked_entity_set.remove(self.gpa, var5);
        defer var5.destroy();
        try var5.sendDestroyEntityPacketToTrackedPlayers();
    }
}

/// java: EntityTracker.updateTrackedEntities()V
pub fn updateTrackedEntities(self: *EntityTracker) !void {
    var var1: std.ArrayList(*EntityPlayerMP) = .empty;
    defer var1.deinit(self.gpa);
    var var2 = self.tracked_entity_set.iterator();

    while (var2.next()) |node| {
        const var3 = node.key;
        try var3.updatePlayerList(self.mc_server.getWorldManager(self.field_28113_e).base.player_entities.items);
        if (var3.player_entities_updated and oop.instanceOf(EntityPlayer, var3.tracked_entity)) {
            try var1.append(self.gpa, playerMP(oop.cast(EntityPlayer, var3.tracked_entity)));
        }
    }

    var var6: usize = 0;
    while (var6 < var1.items.len) : (var6 += 1) {
        const var7 = var1.items[var6];
        var var4 = self.tracked_entity_set.iterator();

        while (var4.next()) |node| {
            const var5 = node.key;
            if (var5.tracked_entity != oop.cast(Entity, &var7.base)) {
                try var5.updatePlayerEntity(var7);
            }
        }
    }
}

fn lookupTracked(self: *EntityTracker, entity: *Entity) ?*EntityTrackerEntry {
    return @ptrCast(@alignCast(self.tracked_entity_hash_table.lookup(entity.entity_id)));
}

/// java: EntityTracker.sendPacketToTrackedPlayers(LEntity;LPacket;)V
pub fn sendPacketToTrackedPlayers(self: *EntityTracker, var1: *Entity, var2: *Packet) !void {
    if (self.lookupTracked(var1)) |var3| {
        try var3.sendPacketToTrackedPlayers(var2);
    }
}

/// java: EntityTracker.sendPacketToTrackedPlayersAndTrackedEntity(LEntity;LPacket;)V
pub fn sendPacketToTrackedPlayersAndTrackedEntity(self: *EntityTracker, var1: *Entity, var2: *Packet) !void {
    if (self.lookupTracked(var1)) |var3| {
        try var3.sendPacketToTrackedPlayersAndTrackedEntity(var2);
    }
}

/// java: EntityTracker.removeTrackedPlayerSymmetric(LEntityPlayerMP;)V
pub fn removeTrackedPlayerSymmetric(self: *EntityTracker, var1: *EntityPlayerMP) !void {
    var var2 = self.tracked_entity_set.iterator();

    while (var2.next()) |node| {
        try node.key.removeTrackedPlayerSymmetric(var1);
    }
}
