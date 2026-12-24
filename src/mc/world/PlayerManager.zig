const std = @import("std");

const java = @import("java");

const PlayerHash = @import("../util/PlayerHash.zig");
const ChunkProviderServer = @import("ChunkProviderServer.zig");
const ItemInWorldManager = @import("ItemInWorldManager.zig");
const PlayerInstance = @import("PlayerInstance.zig");

const PlayerManager = @This();

const EntityPlayerMP = ItemInWorldManager.EntityPlayerMP;
const WorldServer = ChunkProviderServer.WorldServer;

// TODO(port: MinecraftServer)
pub const MinecraftServer = struct {
    ptr: *anyopaque,
    getWorldManagerFn: *const fn (*anyopaque, i32) *WorldServer,

    pub fn getWorldManager(self: MinecraftServer, dimension: i32) *WorldServer {
        return self.getWorldManagerFn(self.ptr, dimension);
    }
};

const field_22089_e = [4][2]i32{ .{ 1, 0 }, .{ 0, 1 }, .{ -1, 0 }, .{ 0, -1 } };

// Allocates the instances, the packets and the players' chunk containers.
gpa: std.mem.Allocator,
players: std.ArrayList(*EntityPlayerMP) = .empty,
player_instances: PlayerHash,
player_instances_to_update: std.ArrayList(*PlayerInstance) = .empty,
mc_server: MinecraftServer,
field_28110_e: i32,
player_view_radius: i32,

/// java: PlayerManager.<init>(LMinecraftServer;II)V
pub fn init(gpa: std.mem.Allocator, mc_server: MinecraftServer, dimension: i32, view_radius: i32) !*PlayerManager {
    if (view_radius > 15) return error.ViewRadiusTooBig;
    if (view_radius < 3) return error.ViewRadiusTooSmall;
    var player_instances: PlayerHash = try .init(gpa);
    errdefer player_instances.deinit(gpa);
    const self = try gpa.create(PlayerManager);
    self.* = .{
        .gpa = gpa,
        .player_instances = player_instances,
        .player_view_radius = view_radius,
        .mc_server = mc_server,
        .field_28110_e = dimension,
    };
    return self;
}

pub fn deinit(self: *PlayerManager) void {
    for (self.player_instances.hash_array) |head| {
        var e = head;
        while (e) |entry| : (e = entry.next_entry) {
            const instance: *PlayerInstance = @ptrCast(@alignCast(entry.value));
            instance.deinit();
        }
    }
    self.player_instances.deinit(self.gpa);
    self.player_instances_to_update.deinit(self.gpa);
    self.players.deinit(self.gpa);
    self.gpa.destroy(self);
}

/// java: PlayerManager.getMinecraftServer()LWorldServer;
pub fn getMinecraftServer(self: *PlayerManager) *WorldServer {
    return self.mc_server.getWorldManager(self.field_28110_e);
}

/// java: PlayerManager.updatePlayerInstances()V
pub fn updatePlayerInstances(self: *PlayerManager) !void {
    var var1: usize = 0;
    while (var1 < self.player_instances_to_update.items.len) : (var1 += 1) {
        try self.player_instances_to_update.items[var1].onUpdate();
    }

    self.player_instances_to_update.clearRetainingCapacity();
}

/// java: PlayerManager.getPlayerInstance(IIZ)LPlayerInstance;
fn getPlayerInstance(self: *PlayerManager, x: i32, z: i32, create: bool) !?*PlayerInstance {
    const key = instanceKey(x, z);
    var instance: ?*PlayerInstance = @ptrCast(@alignCast(self.player_instances.getValueByKey(key)));
    if (instance == null and create) {
        const new = try PlayerInstance.init(self, x, z);
        errdefer new.deinit();
        try self.player_instances.add(self.gpa, key, new);
        instance = new;
    }

    return instance;
}

pub fn instanceKey(x: i32, z: i32) i64 {
    return (@as(i64, x) +% 2147483647) | java.int.lshl(@as(i64, z) +% 2147483647, 32);
}

/// java: PlayerManager.markBlockNeedsUpdate(III)V
pub fn markBlockNeedsUpdate(self: *PlayerManager, x: i32, y: i32, z: i32) !void {
    const var4 = x >> 4;
    const var5 = z >> 4;
    if (try self.getPlayerInstance(var4, var5, false)) |instance| {
        try instance.markBlockNeedsUpdate(x & 15, y, z & 15);
    }
}

/// java: PlayerManager.addPlayer(LEntityPlayerMP;)V
pub fn addPlayer(self: *PlayerManager, player: *EntityPlayerMP) !void {
    const entity = &player.base.base.base;
    const var2 = java.int.d2i(entity.pos_x) >> 4;
    const var3 = java.int.d2i(entity.pos_z) >> 4;
    player.field_9155_d = entity.pos_x;
    player.field_9154_e = entity.pos_z;
    var var4: usize = 0;
    const var5 = self.player_view_radius;
    var var6: i32 = 0;
    var var7: i32 = 0;
    try (try self.getPlayerInstance(var2, var3, true)).?.addPlayer(player);

    var var8: i32 = 1;
    while (var8 <= var5 * 2) : (var8 += 1) {
        for (0..2) |_| {
            const var10 = field_22089_e[var4 % 4];
            var4 += 1;

            var var11: i32 = 0;
            while (var11 < var8) : (var11 += 1) {
                var6 +%= var10[0];
                var7 +%= var10[1];
                try (try self.getPlayerInstance(var2 +% var6, var3 +% var7, true)).?.addPlayer(player);
            }
        }
    }

    var4 %= 4;

    var8 = 0;
    while (var8 < var5 * 2) : (var8 += 1) {
        var6 +%= field_22089_e[var4][0];
        var7 +%= field_22089_e[var4][1];
        try (try self.getPlayerInstance(var2 +% var6, var3 +% var7, true)).?.addPlayer(player);
    }

    try self.players.append(self.gpa, player);
}

/// java: PlayerManager.removePlayer(LEntityPlayerMP;)V
pub fn removePlayer(self: *PlayerManager, player: *EntityPlayerMP) !void {
    const var2 = java.int.d2i(player.field_9155_d) >> 4;
    const var3 = java.int.d2i(player.field_9154_e) >> 4;

    var var4 = var2 -% self.player_view_radius;
    while (var4 <= var2 +% self.player_view_radius) : (var4 +%= 1) {
        var var5 = var3 -% self.player_view_radius;
        while (var5 <= var3 +% self.player_view_radius) : (var5 +%= 1) {
            if (try self.getPlayerInstance(var4, var5, false)) |instance| {
                try instance.removePlayer(player);
            }
        }
    }

    for (self.players.items, 0..) |other, i| {
        if (other.base.base.base.equals(&player.base.base.base)) {
            _ = self.players.orderedRemove(i);
            break;
        }
    }
}

/// java: PlayerManager.func_544_a(IIII)Z
fn func_544_a(self: *PlayerManager, x: i32, z: i32, center_x: i32, center_z: i32) bool {
    const var5 = x -% center_x;
    const var6 = z -% center_z;
    return if (var5 >= -self.player_view_radius and var5 <= self.player_view_radius) var6 >= -self.player_view_radius and var6 <= self.player_view_radius else false;
}

/// java: PlayerManager.func_543_c(LEntityPlayerMP;)V
pub fn func_543_c(self: *PlayerManager, player: *EntityPlayerMP) !void {
    const entity = &player.base.base.base;
    const var2 = java.int.d2i(entity.pos_x) >> 4;
    const var3 = java.int.d2i(entity.pos_z) >> 4;
    const var4 = player.field_9155_d - entity.pos_x;
    const var6 = player.field_9154_e - entity.pos_z;
    const var8 = var4 * var4 + var6 * var6;
    if (!(var8 < 64.0)) {
        const var10 = java.int.d2i(player.field_9155_d) >> 4;
        const var11 = java.int.d2i(player.field_9154_e) >> 4;
        const var12 = var2 -% var10;
        const var13 = var3 -% var11;
        if (var12 != 0 or var13 != 0) {
            var var14 = var2 -% self.player_view_radius;
            while (var14 <= var2 +% self.player_view_radius) : (var14 +%= 1) {
                var var15 = var3 -% self.player_view_radius;
                while (var15 <= var3 +% self.player_view_radius) : (var15 +%= 1) {
                    if (!self.func_544_a(var14, var15, var10, var11)) {
                        try (try self.getPlayerInstance(var14, var15, true)).?.addPlayer(player);
                    }

                    if (!self.func_544_a(var14 -% var12, var15 -% var13, var2, var3)) {
                        if (try self.getPlayerInstance(var14 -% var12, var15 -% var13, false)) |var16| {
                            try var16.removePlayer(player);
                        }
                    }
                }
            }

            player.field_9155_d = entity.pos_x;
            player.field_9154_e = entity.pos_z;
        }
    }
}

/// java: PlayerManager.getMaxTrackingDistance()I
pub fn getMaxTrackingDistance(self: *const PlayerManager) i32 {
    return self.player_view_radius *% 16 -% 16;
}

/// java: PlayerManager.getPlayerInstances(LPlayerManager;)LPlayerHash;
pub fn getPlayerInstances(self: *PlayerManager) *PlayerHash {
    return &self.player_instances;
}

/// java: PlayerManager.getPlayerInstancesToUpdate(LPlayerManager;)Ljava/util/List;
pub fn getPlayerInstancesToUpdate(self: *PlayerManager) *std.ArrayList(*PlayerInstance) {
    return &self.player_instances_to_update;
}
