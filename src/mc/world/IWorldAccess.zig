const Entity = @import("../entity/Entity.zig");

const TileEntity = @import("../block/TileEntity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");

const IWorldAccess = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    markBlockAndNeighborsNeedsUpdate: *const fn (*anyopaque, i32, i32, i32) void,
    markBlockRangeNeedsUpdate: *const fn (*anyopaque, i32, i32, i32, i32, i32, i32) void,
    playSound: *const fn (*anyopaque, []const u8, f64, f64, f64, f32, f32) void,
    spawnParticle: *const fn (*anyopaque, []const u8, f64, f64, f64, f64, f64, f64) void,
    obtainEntitySkin: *const fn (*anyopaque, *Entity) void,
    releaseEntitySkin: *const fn (*anyopaque, *Entity) void,
    updateAllRenderers: *const fn (*anyopaque) void,
    playRecord: *const fn (*anyopaque, ?[]const u8, i32, i32, i32) void,
    doNothingWithTileEntity: *const fn (*anyopaque, i32, i32, i32, *TileEntity) void,
    playAuxSFX: *const fn (*anyopaque, ?*EntityPlayer, i32, i32, i32, i32, i32) void,
};

pub fn from(comptime T: type, impl: *T) IWorldAccess {
    const gen = struct {
        fn call_markBlockAndNeighborsNeedsUpdate(p: *anyopaque, x: i32, y: i32, z: i32) void {
            T.markBlockAndNeighborsNeedsUpdate(@ptrCast(@alignCast(p)), x, y, z);
        }
        fn call_markBlockRangeNeedsUpdate(p: *anyopaque, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32) void {
            T.markBlockRangeNeedsUpdate(@ptrCast(@alignCast(p)), x0, y0, z0, x1, y1, z1);
        }
        fn call_playSound(p: *anyopaque, name: []const u8, x: f64, y: f64, z: f64, volume: f32, pitch: f32) void {
            T.playSound(@ptrCast(@alignCast(p)), name, x, y, z, volume, pitch);
        }
        fn call_spawnParticle(p: *anyopaque, name: []const u8, x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64) void {
            T.spawnParticle(@ptrCast(@alignCast(p)), name, x, y, z, vx, vy, vz);
        }
        fn call_obtainEntitySkin(p: *anyopaque, entity: *Entity) void {
            T.obtainEntitySkin(@ptrCast(@alignCast(p)), entity);
        }
        fn call_releaseEntitySkin(p: *anyopaque, entity: *Entity) void {
            T.releaseEntitySkin(@ptrCast(@alignCast(p)), entity);
        }
        fn call_updateAllRenderers(p: *anyopaque) void {
            T.updateAllRenderers(@ptrCast(@alignCast(p)));
        }
        fn call_playRecord(p: *anyopaque, name: ?[]const u8, x: i32, y: i32, z: i32) void {
            T.playRecord(@ptrCast(@alignCast(p)), name, x, y, z);
        }
        fn call_doNothingWithTileEntity(p: *anyopaque, x: i32, y: i32, z: i32, te: *TileEntity) void {
            T.doNothingWithTileEntity(@ptrCast(@alignCast(p)), x, y, z, te);
        }
        fn call_playAuxSFX(p: *anyopaque, player: ?*EntityPlayer, a: i32, x: i32, y: i32, z: i32, data: i32) void {
            T.playAuxSFX(@ptrCast(@alignCast(p)), player, a, x, y, z, data);
        }
        const vtable: VTable = .{
            .markBlockAndNeighborsNeedsUpdate = call_markBlockAndNeighborsNeedsUpdate,
            .markBlockRangeNeedsUpdate = call_markBlockRangeNeedsUpdate,
            .playSound = call_playSound,
            .spawnParticle = call_spawnParticle,
            .obtainEntitySkin = call_obtainEntitySkin,
            .releaseEntitySkin = call_releaseEntitySkin,
            .updateAllRenderers = call_updateAllRenderers,
            .playRecord = call_playRecord,
            .doNothingWithTileEntity = call_doNothingWithTileEntity,
            .playAuxSFX = call_playAuxSFX,
        };
    };
    return .{ .ptr = impl, .vtable = &gen.vtable };
}

/// java: IWorldAccess.markBlockAndNeighborsNeedsUpdate(III)V
pub fn markBlockAndNeighborsNeedsUpdate(self: IWorldAccess, x: i32, y: i32, z: i32) void {
    self.vtable.markBlockAndNeighborsNeedsUpdate(self.ptr, x, y, z);
}

/// java: IWorldAccess.markBlockRangeNeedsUpdate(IIIIII)V
pub fn markBlockRangeNeedsUpdate(self: IWorldAccess, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32) void {
    self.vtable.markBlockRangeNeedsUpdate(self.ptr, x0, y0, z0, x1, y1, z1);
}

/// java: IWorldAccess.playSound(Ljava/lang/String;DDDFF)V
pub fn playSound(self: IWorldAccess, name: []const u8, x: f64, y: f64, z: f64, volume: f32, pitch: f32) void {
    self.vtable.playSound(self.ptr, name, x, y, z, volume, pitch);
}

/// java: IWorldAccess.spawnParticle(Ljava/lang/String;DDDDDD)V
pub fn spawnParticle(self: IWorldAccess, name: []const u8, x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64) void {
    self.vtable.spawnParticle(self.ptr, name, x, y, z, vx, vy, vz);
}

/// java: IWorldAccess.obtainEntitySkin(LEntity;)V
pub fn obtainEntitySkin(self: IWorldAccess, entity: *Entity) void {
    self.vtable.obtainEntitySkin(self.ptr, entity);
}

/// java: IWorldAccess.releaseEntitySkin(LEntity;)V
pub fn releaseEntitySkin(self: IWorldAccess, entity: *Entity) void {
    self.vtable.releaseEntitySkin(self.ptr, entity);
}

/// java: IWorldAccess.updateAllRenderers()V
pub fn updateAllRenderers(self: IWorldAccess) void {
    self.vtable.updateAllRenderers(self.ptr);
}

/// java: IWorldAccess.playRecord(Ljava/lang/String;III)V
pub fn playRecord(self: IWorldAccess, name: ?[]const u8, x: i32, y: i32, z: i32) void {
    self.vtable.playRecord(self.ptr, name, x, y, z);
}

/// java: IWorldAccess.doNothingWithTileEntity(IIILTileEntity;)V
pub fn doNothingWithTileEntity(self: IWorldAccess, x: i32, y: i32, z: i32, te: *TileEntity) void {
    self.vtable.doNothingWithTileEntity(self.ptr, x, y, z, te);
}

/// java: IWorldAccess.func_28136_a(LEntityPlayer;IIIII)V
pub fn playAuxSFX(self: IWorldAccess, player: ?*EntityPlayer, a: i32, x: i32, y: i32, z: i32, data: i32) void {
    self.vtable.playAuxSFX(self.ptr, player, a, x, y, z, data);
}
