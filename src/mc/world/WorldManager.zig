const std = @import("std");

const TileEntity = @import("../block/TileEntity.zig");
const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Packet61DoorChange = @import("../net/Packet61DoorChange.zig");
const MinecraftServer = @import("../server/MinecraftServer.zig");
const WorldServer = @import("WorldServer.zig");

const WorldManager = @This();

mc_server: *MinecraftServer,
field_28134_b: *WorldServer,

/// java: WorldManager.<init>(LMinecraftServer;LWorldServer;)V
pub fn init(mc_server: *MinecraftServer, world: *WorldServer) WorldManager {
    return .{ .mc_server = mc_server, .field_28134_b = world };
}

fn dimension(self: *WorldManager) i32 {
    return self.field_28134_b.base.worldProvider().world_type;
}

/// java: WorldManager.spawnParticle(Ljava/lang/String;DDDDDD)V
pub fn spawnParticle(_: *WorldManager, _: []const u8, _: f64, _: f64, _: f64, _: f64, _: f64, _: f64) void {}

/// java: WorldManager.obtainEntitySkin(LEntity;)V
pub fn obtainEntitySkin(self: *WorldManager, entity: *Entity) void {
    self.mc_server.getEntityTracker(self.dimension()).trackEntity(entity) catch |e| @panic(@errorName(e));
}

/// java: WorldManager.releaseEntitySkin(LEntity;)V
pub fn releaseEntitySkin(self: *WorldManager, entity: *Entity) void {
    self.mc_server.getEntityTracker(self.dimension()).untrackEntity(entity) catch |e| @panic(@errorName(e));
}

/// java: WorldManager.playSound(Ljava/lang/String;DDDFF)V
pub fn playSound(_: *WorldManager, _: []const u8, _: f64, _: f64, _: f64, _: f32, _: f32) void {}

/// java: WorldManager.markBlockRangeNeedsUpdate(IIIIII)V
pub fn markBlockRangeNeedsUpdate(_: *WorldManager, _: i32, _: i32, _: i32, _: i32, _: i32, _: i32) void {}

/// java: WorldManager.updateAllRenderers()V
pub fn updateAllRenderers(_: *WorldManager) void {}

/// java: WorldManager.markBlockNeedsUpdate(III)V
pub fn markBlockAndNeighborsNeedsUpdate(self: *WorldManager, x: i32, y: i32, z: i32) void {
    self.mc_server.config_manager.?.markBlockNeedsUpdate(x, y, z, self.dimension()) catch |e| @panic(@errorName(e));
}

/// java: WorldManager.playRecord(Ljava/lang/String;III)V
pub fn playRecord(_: *WorldManager, _: ?[]const u8, _: i32, _: i32, _: i32) void {}

/// java: WorldManager.doNothingWithTileEntity(IIILTileEntity;)V
pub fn doNothingWithTileEntity(self: *WorldManager, x: i32, y: i32, z: i32, tile: *TileEntity) void {
    self.mc_server.config_manager.?.sentTileEntityToPlayer(x, y, z, tile);
}

/// java: WorldManager.func_28133_a(LEntityPlayer;IIIII)V
pub fn playAuxSFX(self: *WorldManager, player: ?*EntityPlayer, event: i32, x: i32, y: i32, z: i32, data: i32) void {
    const packet = Packet61DoorChange.initEvent(self.field_28134_b.base.gpa, event, x, y, z, data) catch @panic("OOM");
    defer packet.base.release();
    self.mc_server.config_manager.?.func_28171_a(player, @floatFromInt(x), @floatFromInt(y), @floatFromInt(z), 64.0, self.dimension(), &packet.base) catch |e| @panic(@errorName(e));
}
