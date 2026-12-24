const std = @import("std");

const MinecraftServer = @import("../server/MinecraftServer.zig");
const ISaveHandler = @import("ISaveHandler.zig");
const WorldServer = @import("WorldServer.zig");

const WorldServerMulti = @This();

pub const Base = WorldServer;

base: WorldServer,

/// java: WorldServerMulti.<init>(LMinecraftServer;LISaveHandler;Ljava/lang/String;IJLWorldServer;)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, mc_server: *MinecraftServer, save_handler: ISaveHandler, name: []const u8, dimension: i32, seed: i64, first: *WorldServer) !*WorldServerMulti {
    const self = try gpa.create(WorldServerMulti);
    errdefer gpa.destroy(self);
    try self.base.construct(.server_multi, gpa, io, mc_server, save_handler, name, dimension, seed);
    // The garbage collector would take the storage that the constructor made.
    if (self.base.base.map_storage) |storage| {
        storage.deinit();
        gpa.destroy(storage);
    }
    self.base.base.map_storage = first.base.map_storage;
    return self;
}

pub fn destroy(self: *WorldServerMulti) void {
    const gpa = self.base.base.gpa;
    // The first world owns the storage.
    self.base.base.map_storage = null;
    self.base.deinitContents();
    gpa.destroy(self);
}
