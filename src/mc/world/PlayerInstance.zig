const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const TileEntity = @import("../block/TileEntity.zig");
const Packet = @import("../net/Packet.zig");
const Packet50PreChunk = @import("../net/Packet50PreChunk.zig");
const Packet51MapChunk = @import("../net/Packet51MapChunk.zig");
const Packet52MultiBlockChange = @import("../net/Packet52MultiBlockChange.zig");
const Packet53BlockChange = @import("../net/Packet53BlockChange.zig");
const ChunkCoordIntPair = @import("../util/ChunkCoordIntPair.zig");
const ItemInWorldManager = @import("ItemInWorldManager.zig");
const PlayerManager = @import("PlayerManager.zig");

const PlayerInstance = @This();

const EntityPlayerMP = ItemInWorldManager.EntityPlayerMP;

players: std.ArrayList(*EntityPlayerMP) = .empty,
chunk_x: i32,
chunk_z: i32,
current_chunk: ChunkCoordIntPair,
blocks_to_update: [10]i16 = @splat(0),
num_blocks_to_update: i32 = 0,
min_x: i32 = 0,
max_x: i32 = 0,
min_y: i32 = 0,
max_y: i32 = 0,
min_z: i32 = 0,
max_z: i32 = 0,
player_manager: *PlayerManager,

/// java: PlayerInstance.<init>(LPlayerManager;II)V
pub fn init(player_manager: *PlayerManager, x: i32, z: i32) !*PlayerInstance {
    const gpa = player_manager.gpa;
    const self = try gpa.create(PlayerInstance);
    errdefer gpa.destroy(self);
    self.* = .{ .player_manager = player_manager, .chunk_x = x, .chunk_z = z, .current_chunk = .init(x, z) };
    const chunks = player_manager.getMinecraftServer().chunk_provider_server.?;
    _ = try chunks.loadChunk(chunks.gpa, x, z);
    return self;
}

pub fn deinit(self: *PlayerInstance) void {
    const gpa = self.player_manager.gpa;
    self.players.deinit(gpa);
    gpa.destroy(self);
}

fn indexOf(self: *const PlayerInstance, player: *const EntityPlayerMP) ?usize {
    for (self.players.items, 0..) |other, i| {
        if (player.base.base.base.equals(&other.base.base.base)) return i;
    }
    return null;
}

/// java: PlayerInstance.addPlayer(LEntityPlayerMP;)V
pub fn addPlayer(self: *PlayerInstance, player: *EntityPlayerMP) !void {
    if (self.indexOf(player) != null) return error.PlayerAlreadyInChunk;
    const gpa = self.player_manager.gpa;
    _ = try player.field_420_ah.add(gpa, self.current_chunk);
    const packet = try Packet50PreChunk.initPreChunk(gpa, self.current_chunk.chunk_x_pos, self.current_chunk.chunk_z_pos, true);
    defer packet.base.release();
    try player.player_net_server_handler.sendPacket(&packet.base);
    try self.players.append(gpa, player);
    try player.loaded_chunks.append(gpa, self.current_chunk);
}

/// java: PlayerInstance.removePlayer(LEntityPlayerMP;)V
pub fn removePlayer(self: *PlayerInstance, player: *EntityPlayerMP) !void {
    const index = self.indexOf(player) orelse return;
    _ = self.players.orderedRemove(index);
    const empty = self.players.items.len == 0;
    // The garbage collector's part: the instance outlives its last use below.
    defer if (empty) self.deinit();
    const gpa = self.player_manager.gpa;
    if (empty) {
        // PlayerHash.remove would drop the entry without freeing it.
        if (self.player_manager.getPlayerInstances().removeKey(PlayerManager.instanceKey(self.chunk_x, self.chunk_z))) |entry| gpa.destroy(entry);
        if (self.num_blocks_to_update > 0) {
            const to_update = self.player_manager.getPlayerInstancesToUpdate();
            if (std.mem.indexOfScalar(*PlayerInstance, to_update.items, self)) |i| _ = to_update.orderedRemove(i);
        }

        try self.player_manager.getMinecraftServer().chunk_provider_server.?.func_374_c(self.chunk_x, self.chunk_z);
    }

    for (player.loaded_chunks.items, 0..) |chunk, i| {
        if (self.current_chunk.equals(chunk)) {
            _ = player.loaded_chunks.orderedRemove(i);
            break;
        }
    }
    if (player.field_420_ah.contains(self.current_chunk)) {
        const packet = try Packet50PreChunk.initPreChunk(gpa, self.chunk_x, self.chunk_z, false);
        defer packet.base.release();
        try player.player_net_server_handler.sendPacket(&packet.base);
    }
}

/// java: PlayerInstance.markBlockNeedsUpdate(III)V
pub fn markBlockNeedsUpdate(self: *PlayerInstance, x: i32, y: i32, z: i32) !void {
    if (self.num_blocks_to_update == 0) {
        try self.player_manager.getPlayerInstancesToUpdate().append(self.player_manager.gpa, self);
        self.max_x = x;
        self.min_x = x;
        self.max_y = y;
        self.min_y = y;
        self.max_z = z;
        self.min_z = z;
    }

    if (self.min_x > x) {
        self.min_x = x;
    }

    if (self.max_x < x) {
        self.max_x = x;
    }

    if (self.min_y > y) {
        self.min_y = y;
    }

    if (self.max_y < y) {
        self.max_y = y;
    }

    if (self.min_z > z) {
        self.min_z = z;
    }

    if (self.max_z < z) {
        self.max_z = z;
    }

    if (self.num_blocks_to_update < 10) {
        const var4: i16 = java.int.i2s(java.int.ishl(x, 12) | java.int.ishl(z, 8) | y);

        var var5: usize = 0;
        while (var5 < self.num_blocks_to_update) : (var5 += 1) {
            if (self.blocks_to_update[var5] == var4) {
                return;
            }
        }

        self.blocks_to_update[@intCast(self.num_blocks_to_update)] = var4;
        self.num_blocks_to_update += 1;
    }
}

/// java: PlayerInstance.sendPacketToPlayersInInstance(LPacket;)V
pub fn sendPacketToPlayersInInstance(self: *PlayerInstance, packet: *Packet) !void {
    var var2: usize = 0;
    while (var2 < self.players.items.len) : (var2 += 1) {
        const var3 = self.players.items[var2];
        if (var3.field_420_ah.contains(self.current_chunk)) {
            try var3.player_net_server_handler.sendPacket(packet);
        }
    }
}

/// java: PlayerInstance.onUpdate()V
pub fn onUpdate(self: *PlayerInstance) !void {
    const var1 = self.player_manager.getMinecraftServer();
    const world = &var1.base;
    const gpa = self.player_manager.gpa;
    if (self.num_blocks_to_update != 0) {
        if (self.num_blocks_to_update == 1) {
            const var2 = self.chunk_x *% 16 +% self.min_x;
            const var3 = self.min_y;
            const var4 = self.chunk_z *% 16 +% self.min_z;
            const packet = try Packet53BlockChange.initBlock(gpa, var2, var3, var4, world);
            defer packet.base.release();
            try self.sendPacketToPlayersInInstance(&packet.base);
            if (Block.isBlockContainer[@intCast(world.getBlockId(var2, var3, var4))]) {
                try self.updateTileEntity(world.getBlockTileEntity(var2, var3, var4));
            }
        } else if (self.num_blocks_to_update == 10) {
            self.min_y = java.int.idiv(self.min_y, 2) *% 2;
            self.max_y = (java.int.idiv(self.max_y, 2) +% 1) *% 2;
            const var2 = self.min_x +% self.chunk_x *% 16;
            const var3 = self.min_y;
            const var4 = self.min_z +% self.chunk_z *% 16;
            const var5 = self.max_x -% self.min_x +% 1;
            const var6 = self.max_y -% self.min_y +% 2;
            const var7 = self.max_z -% self.min_z +% 1;
            const packet = try Packet51MapChunk.initRegion(gpa, var2, var3, var4, var5, var6, var7, world);
            defer packet.base.release();
            try self.sendPacketToPlayersInInstance(&packet.base);
            var var8 = try var1.getTileEntityList(gpa, var2, var3, var4, var2 +% var5, var3 +% var6, var4 +% var7);
            defer var8.deinit(gpa);

            for (var8.items) |tile| {
                try self.updateTileEntity(tile);
            }
        } else {
            const packet = try Packet52MultiBlockChange.initChanges(gpa, self.chunk_x, self.chunk_z, &self.blocks_to_update, self.num_blocks_to_update, world);
            defer packet.base.release();
            try self.sendPacketToPlayersInInstance(&packet.base);

            var var2: i32 = 0;
            while (var2 < self.num_blocks_to_update) : (var2 += 1) {
                // The count, not the changed block's coordinates: a b1.7.3 bug.
                const var3 = self.chunk_x *% 16 +% ((self.num_blocks_to_update >> 12) & 15);
                const var4 = self.num_blocks_to_update & 255;
                const var5 = self.chunk_z *% 16 +% ((self.num_blocks_to_update >> 8) & 15);
                if (Block.isBlockContainer[@intCast(world.getBlockId(var3, var4, var5))]) {
                    std.debug.print("Sending!\n", .{});
                    try self.updateTileEntity(world.getBlockTileEntity(var3, var4, var5));
                }
            }
        }

        self.num_blocks_to_update = 0;
    }
}

/// java: PlayerInstance.updateTileEntity(LTileEntity;)V
fn updateTileEntity(self: *PlayerInstance, tile: ?*TileEntity) !void {
    if (tile) |var1| {
        if (oop.virtual(TileEntity, "getDescriptionPacket", var1, .{})) |packet| {
            defer packet.release();
            try self.sendPacketToPlayersInInstance(packet);
        }
    }
}
