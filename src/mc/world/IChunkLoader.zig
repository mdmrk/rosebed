const std = @import("std");

const Chunk = @import("Chunk.zig");
const World = @import("World.zig");

const IChunkLoader = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    loadChunk: *const fn (*anyopaque, std.mem.Allocator, *World, i32, i32) anyerror!?*Chunk,
    saveChunk: *const fn (*anyopaque, *World, *Chunk) anyerror!void,
    saveExtraChunkData: *const fn (*anyopaque, *World, *Chunk) anyerror!void,
    func_814_a: *const fn (*anyopaque) void,
    saveExtraData: *const fn (*anyopaque) void,
};

pub fn from(comptime T: type, impl: *T) IChunkLoader {
    const gen = struct {
        fn cast(p: *anyopaque) *T {
            return @ptrCast(@alignCast(p));
        }
        fn load(p: *anyopaque, gpa: std.mem.Allocator, world: *World, x: i32, z: i32) anyerror!?*Chunk {
            return cast(p).loadChunk(gpa, world, x, z);
        }
        fn save(p: *anyopaque, world: *World, chunk: *Chunk) anyerror!void {
            return cast(p).saveChunk(world, chunk);
        }
        fn extra(p: *anyopaque, world: *World, chunk: *Chunk) anyerror!void {
            return cast(p).saveExtraChunkData(world, chunk);
        }
        fn tick(p: *anyopaque) void {
            cast(p).func_814_a();
        }
        fn flush(p: *anyopaque) void {
            cast(p).saveExtraData();
        }
        const vtable: VTable = .{ .loadChunk = load, .saveChunk = save, .saveExtraChunkData = extra, .func_814_a = tick, .saveExtraData = flush };
    };
    return .{ .ptr = impl, .vtable = &gen.vtable };
}

/// java: IChunkLoader.loadChunk(LWorld;II)LChunk;
pub fn loadChunk(self: IChunkLoader, gpa: std.mem.Allocator, world: *World, x: i32, z: i32) anyerror!?*Chunk {
    return self.vtable.loadChunk(self.ptr, gpa, world, x, z);
}

/// java: IChunkLoader.saveChunk(LWorld;LChunk;)V
pub fn saveChunk(self: IChunkLoader, world: *World, chunk: *Chunk) anyerror!void {
    return self.vtable.saveChunk(self.ptr, world, chunk);
}

/// java: IChunkLoader.saveExtraChunkData(LWorld;LChunk;)V
pub fn saveExtraChunkData(self: IChunkLoader, world: *World, chunk: *Chunk) anyerror!void {
    return self.vtable.saveExtraChunkData(self.ptr, world, chunk);
}

/// java: IChunkLoader.func_814_a()V
pub fn func_814_a(self: IChunkLoader) void {
    self.vtable.func_814_a(self.ptr);
}

/// java: IChunkLoader.saveExtraData()V
pub fn saveExtraData(self: IChunkLoader) void {
    self.vtable.saveExtraData(self.ptr);
}
