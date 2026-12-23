const std = @import("std");

const oop = @import("java").oop;

const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");

const WorldInfo = @This();

// Stands in for the garbage collector: the info owns its name and its player tag.
gpa: std.mem.Allocator,
random_seed: i64 = 0,
spawn_x: i32 = 0,
spawn_y: i32 = 0,
spawn_z: i32 = 0,
world_time: i64 = 0,
last_time_played: i64 = 0,
size_on_disk: i64 = 0,
player_tag: ?*NBTTagCompound = null,
dimension: i32 = 0,
level_name: []u8 = &.{},
save_version: i32 = 0,
raining: bool = false,
rain_time: i32 = 0,
thundering: bool = false,
thunder_time: i32 = 0,

/// java: WorldInfo.<init>(LNBTTagCompound;)V
pub fn init(gpa: std.mem.Allocator, tag: *NBTTagCompound) !WorldInfo {
    var self: WorldInfo = .{ .gpa = gpa };
    errdefer self.deinit();
    self.random_seed = tag.getLong("RandomSeed");
    self.spawn_x = tag.getInteger("SpawnX");
    self.spawn_y = tag.getInteger("SpawnY");
    self.spawn_z = tag.getInteger("SpawnZ");
    self.world_time = tag.getLong("Time");
    self.last_time_played = tag.getLong("LastPlayed");
    self.size_on_disk = tag.getLong("SizeOnDisk");
    self.level_name = try gpa.dupe(u8, tag.getString("LevelName"));
    self.save_version = tag.getInteger("version");
    self.rain_time = tag.getInteger("rainTime");
    self.raining = tag.getBoolean("raining");
    self.thunder_time = tag.getInteger("thunderTime");
    self.thundering = tag.getBoolean("thundering");
    if (tag.hasKey("Player")) {
        self.player_tag = try duplicate(gpa, try tag.getCompoundTag("Player"));
        self.dimension = self.player_tag.?.getInteger("Dimension");
    }
    return self;
}

/// java: WorldInfo.<init>(JLjava/lang/String;)V
pub fn initSeed(gpa: std.mem.Allocator, seed: i64, name: []const u8) !WorldInfo {
    return .{ .gpa = gpa, .random_seed = seed, .level_name = try gpa.dupe(u8, name) };
}

/// java: WorldInfo.<init>(LWorldInfo;)V
pub fn initCopy(gpa: std.mem.Allocator, other: *const WorldInfo) !WorldInfo {
    var self = other.*;
    self.gpa = gpa;
    self.level_name = try gpa.dupe(u8, other.level_name);
    errdefer gpa.free(self.level_name);
    if (other.player_tag) |tag| self.player_tag = try duplicate(gpa, tag);
    return self;
}

pub fn deinit(self: *WorldInfo) void {
    self.gpa.free(self.level_name);
    if (self.player_tag) |tag| tag.destroy();
}

// Java shares the player tag between the info and the compounds it writes; here each owns a copy.
fn duplicate(gpa: std.mem.Allocator, tag: *NBTTagCompound) !*NBTTagCompound {
    var bytes: std.Io.Writer.Allocating = .init(gpa);
    defer bytes.deinit();
    try tag.writeTagContents(&bytes.writer);
    const copy = try NBTTagCompound.init(gpa);
    errdefer copy.destroy();
    var reader: std.Io.Reader = .fixed(bytes.written());
    try copy.readTagContents(&reader);
    return copy;
}

/// java: WorldInfo.getNBTTagCompound()LNBTTagCompound;
pub fn getNBTTagCompound(self: *WorldInfo, gpa: std.mem.Allocator, io: std.Io) !*NBTTagCompound {
    const tag = try NBTTagCompound.init(gpa);
    errdefer tag.destroy();
    const player = if (self.player_tag) |p| try duplicate(gpa, p) else null;
    try self.updateTagCompound(io, tag, player);
    return tag;
}

/// java: WorldInfo.getNBTTagCompoundWithPlayer(Ljava/util/List;)LNBTTagCompound;
pub fn getNBTTagCompoundWithPlayer(self: *WorldInfo, gpa: std.mem.Allocator, io: std.Io, players: []const *EntityPlayer) !*NBTTagCompound {
    const tag = try NBTTagCompound.init(gpa);
    errdefer tag.destroy();
    var player: ?*EntityPlayer = null;
    var player_tag: ?*NBTTagCompound = null;
    if (players.len > 0) player = players[0];

    if (player) |p| {
        player_tag = try NBTTagCompound.init(gpa);
        oop.cast(Entity, p).writeToNBT(player_tag.?);
    }

    try self.updateTagCompound(io, tag, player_tag);
    return tag;
}

// Takes over `player`.
/// java: WorldInfo.updateTagCompound(LNBTTagCompound;LNBTTagCompound;)V
fn updateTagCompound(self: *WorldInfo, io: std.Io, tag: *NBTTagCompound, player: ?*NBTTagCompound) !void {
    errdefer if (player) |p| p.destroy();
    try tag.setLong("RandomSeed", self.random_seed);
    try tag.setInteger("SpawnX", self.spawn_x);
    try tag.setInteger("SpawnY", self.spawn_y);
    try tag.setInteger("SpawnZ", self.spawn_z);
    try tag.setLong("Time", self.world_time);
    try tag.setLong("SizeOnDisk", self.size_on_disk);
    try tag.setLong("LastPlayed", @intCast(@divFloor(std.Io.Clock.now(.real, io).nanoseconds, std.time.ns_per_ms)));
    try tag.setString("LevelName", self.level_name);
    try tag.setInteger("version", self.save_version);
    try tag.setInteger("rainTime", self.rain_time);
    try tag.setBoolean("raining", self.raining);
    try tag.setInteger("thunderTime", self.thunder_time);
    try tag.setBoolean("thundering", self.thundering);
    if (player) |p| try tag.setCompoundTag("Player", p);
}

/// java: WorldInfo.getRandomSeed()J
pub fn getRandomSeed(self: *const WorldInfo) i64 {
    return self.random_seed;
}

/// java: WorldInfo.getSpawnX()I
pub fn getSpawnX(self: *const WorldInfo) i32 {
    return self.spawn_x;
}

/// java: WorldInfo.getSpawnY()I
pub fn getSpawnY(self: *const WorldInfo) i32 {
    return self.spawn_y;
}

/// java: WorldInfo.getSpawnZ()I
pub fn getSpawnZ(self: *const WorldInfo) i32 {
    return self.spawn_z;
}

/// java: WorldInfo.getWorldTime()J
pub fn getWorldTime(self: *const WorldInfo) i64 {
    return self.world_time;
}

/// java: WorldInfo.getSizeOnDisk()J
pub fn getSizeOnDisk(self: *const WorldInfo) i64 {
    return self.size_on_disk;
}

/// java: WorldInfo.getPlayerNBTTagCompound()LNBTTagCompound;
pub fn getPlayerNBTTagCompound(self: *const WorldInfo) ?*NBTTagCompound {
    return self.player_tag;
}

/// java: WorldInfo.getDimension()I
pub fn getDimension(self: *const WorldInfo) i32 {
    return self.dimension;
}

/// java: WorldInfo.setSpawnX(I)V
pub fn setSpawnX(self: *WorldInfo, x: i32) void {
    self.spawn_x = x;
}

/// java: WorldInfo.setSpawnY(I)V
pub fn setSpawnY(self: *WorldInfo, y: i32) void {
    self.spawn_y = y;
}

/// java: WorldInfo.setSpawnZ(I)V
pub fn setSpawnZ(self: *WorldInfo, z: i32) void {
    self.spawn_z = z;
}

/// java: WorldInfo.setWorldTime(J)V
pub fn setWorldTime(self: *WorldInfo, time: i64) void {
    self.world_time = time;
}

/// java: WorldInfo.setSizeOnDisk(J)V
pub fn setSizeOnDisk(self: *WorldInfo, size: i64) void {
    self.size_on_disk = size;
}

// Takes over `tag`.
/// java: WorldInfo.setPlayerNBTTagCompound(LNBTTagCompound;)V
pub fn setPlayerNBTTagCompound(self: *WorldInfo, tag: ?*NBTTagCompound) void {
    if (self.player_tag) |old| {
        if (old != tag) old.destroy();
    }
    self.player_tag = tag;
}

/// java: WorldInfo.setSpawn(III)V
pub fn setSpawn(self: *WorldInfo, x: i32, y: i32, z: i32) void {
    self.spawn_x = x;
    self.spawn_y = y;
    self.spawn_z = z;
}

/// java: WorldInfo.getWorldName()Ljava/lang/String;
pub fn getWorldName(self: *const WorldInfo) []const u8 {
    return self.level_name;
}

/// java: WorldInfo.setWorldName(Ljava/lang/String;)V
pub fn setWorldName(self: *WorldInfo, name: []const u8) !void {
    const copy = try self.gpa.dupe(u8, name);
    self.gpa.free(self.level_name);
    self.level_name = copy;
}

/// java: WorldInfo.getSaveVersion()I
pub fn getSaveVersion(self: *const WorldInfo) i32 {
    return self.save_version;
}

/// java: WorldInfo.setSaveVersion(I)V
pub fn setSaveVersion(self: *WorldInfo, version: i32) void {
    self.save_version = version;
}

/// java: WorldInfo.getLastTimePlayed()J
pub fn getLastTimePlayed(self: *const WorldInfo) i64 {
    return self.last_time_played;
}

/// java: WorldInfo.getThundering()Z
pub fn getThundering(self: *const WorldInfo) bool {
    return self.thundering;
}

/// java: WorldInfo.setThundering(Z)V
pub fn setThundering(self: *WorldInfo, value: bool) void {
    self.thundering = value;
}

/// java: WorldInfo.getThunderTime()I
pub fn getThunderTime(self: *const WorldInfo) i32 {
    return self.thunder_time;
}

/// java: WorldInfo.setThunderTime(I)V
pub fn setThunderTime(self: *WorldInfo, value: i32) void {
    self.thunder_time = value;
}

/// java: WorldInfo.getRaining()Z
pub fn getRaining(self: *const WorldInfo) bool {
    return self.raining;
}

/// java: WorldInfo.setRaining(Z)V
pub fn setRaining(self: *WorldInfo, value: bool) void {
    self.raining = value;
}

/// java: WorldInfo.getRainTime()I
pub fn getRainTime(self: *const WorldInfo) i32 {
    return self.rain_time;
}

/// java: WorldInfo.setRainTime(I)V
pub fn setRainTime(self: *WorldInfo, value: i32) void {
    self.rain_time = value;
}
