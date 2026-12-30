const std = @import("std");

const IProgressUpdate = @import("../util/IProgressUpdate.zig");
const Chunk = @import("Chunk.zig");

const IChunkProvider = @This();

ptr: *anyopaque,
vtable: *const VTable,
loaded: ?*const fn (*anyopaque, i32, i32) ?*Chunk = null,

pub const VTable = struct {
    chunkExists: *const fn (*anyopaque, i32, i32) bool,
    provideChunk: *const fn (*anyopaque, std.mem.Allocator, i32, i32) anyerror!*Chunk,
    prepareChunk: *const fn (*anyopaque, std.mem.Allocator, i32, i32) anyerror!*Chunk,
    populate: *const fn (*anyopaque, IChunkProvider, i32, i32) anyerror!void,
    saveChunks: *const fn (*anyopaque, bool, ?IProgressUpdate) anyerror!bool,
    unload100OldestChunks: *const fn (*anyopaque) anyerror!bool,
    canSave: *const fn (*anyopaque) bool,
    makeString: *const fn (*anyopaque) []const u8,
};

pub fn from(comptime T: type, impl: *T) IChunkProvider {
    const gen = struct {
        fn cast(p: *anyopaque) *T {
            return @ptrCast(@alignCast(p));
        }
        fn exists(p: *anyopaque, x: i32, z: i32) bool {
            return cast(p).chunkExists(x, z);
        }
        fn loaded(p: *anyopaque, x: i32, z: i32) ?*Chunk {
            return cast(p).loadedChunk(x, z);
        }
        fn provide(p: *anyopaque, gpa: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
            return cast(p).provideChunk(gpa, x, z);
        }
        fn prepare(p: *anyopaque, gpa: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
            return cast(p).prepareChunk(gpa, x, z);
        }
        fn fill(p: *anyopaque, provider: IChunkProvider, x: i32, z: i32) anyerror!void {
            return cast(p).populate(provider, x, z);
        }
        fn save(p: *anyopaque, all: bool, progress: ?IProgressUpdate) anyerror!bool {
            return cast(p).saveChunks(all, progress);
        }
        fn unload(p: *anyopaque) anyerror!bool {
            return cast(p).unload100OldestChunks();
        }
        fn saves(p: *anyopaque) bool {
            return cast(p).canSave();
        }
        fn name(p: *anyopaque) []const u8 {
            return cast(p).makeString();
        }
        const vtable: VTable = .{ .chunkExists = exists, .provideChunk = provide, .prepareChunk = prepare, .populate = fill, .saveChunks = save, .unload100OldestChunks = unload, .canSave = saves, .makeString = name };
    };
    return .{ .ptr = impl, .vtable = &gen.vtable, .loaded = if (@hasDecl(T, "loadedChunk")) gen.loaded else null };
}

/// java: IChunkProvider.chunkExists(II)Z
pub inline fn chunkExists(self: IChunkProvider, x: i32, z: i32) bool {
    return self.vtable.chunkExists(self.ptr, x, z);
}

// What provideChunk would give, or null when only provideChunk can tell. An error union goes through
// memory, which costs more than the lookup.
pub inline fn loadedChunk(self: IChunkProvider, x: i32, z: i32) ?*Chunk {
    const loaded = self.loaded orelse return null;
    return loaded(self.ptr, x, z);
}

/// java: IChunkProvider.provideChunk(II)LChunk;
pub inline fn provideChunk(self: IChunkProvider, gpa: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
    return self.vtable.provideChunk(self.ptr, gpa, x, z);
}

/// java: IChunkProvider.prepareChunk(II)LChunk;
pub fn prepareChunk(self: IChunkProvider, gpa: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
    return self.vtable.prepareChunk(self.ptr, gpa, x, z);
}

/// java: IChunkProvider.populate(LIChunkProvider;II)V
pub fn populate(self: IChunkProvider, provider: IChunkProvider, x: i32, z: i32) anyerror!void {
    return self.vtable.populate(self.ptr, provider, x, z);
}

/// java: IChunkProvider.saveChunks(ZLIProgressUpdate;)Z
pub fn saveChunks(self: IChunkProvider, all: bool, progress: ?IProgressUpdate) anyerror!bool {
    return self.vtable.saveChunks(self.ptr, all, progress);
}

/// java: IChunkProvider.unload100OldestChunks()Z
/// java: IChunkProvider.func_361_a()Z
pub fn unload100OldestChunks(self: IChunkProvider) anyerror!bool {
    return self.vtable.unload100OldestChunks(self.ptr);
}

/// java: IChunkProvider.canSave()Z
/// java: IChunkProvider.func_364_b()Z
pub fn canSave(self: IChunkProvider) bool {
    return self.vtable.canSave(self.ptr);
}

/// java: IChunkProvider.makeString()Ljava/lang/String;
pub fn makeString(self: IChunkProvider) []const u8 {
    return self.vtable.makeString(self.ptr);
}
