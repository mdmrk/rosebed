const std = @import("std");

const java = @import("java");
const int = java.int;
const JMath = java.Math;
const oop = java.oop;

const Blocks = @import("../block/Blocks.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Vec3D = @import("../util/Vec3D.zig");
const ChunkProviderGenerate = @import("../worldgen/ChunkProviderGenerate.zig");
const ChunkProviderHell = @import("../worldgen/ChunkProviderHell.zig");
const ChunkProviderSky = @import("../worldgen/ChunkProviderSky.zig");
const WorldChunkManager = @import("../worldgen/WorldChunkManager.zig");
const WorldChunkManagerHell = @import("../worldgen/WorldChunkManagerHell.zig");
const IChunkProvider = @import("IChunkProvider.zig");
const World = @import("World.zig");
const WorldProviderHell = @import("WorldProviderHell.zig");
const WorldProviderSky = @import("WorldProviderSky.zig");
const WorldProviderSurface = @import("WorldProviderSurface.zig");

const WorldProvider = @This();

pub const Kind = enum {
    surface,
    hell,
    sky,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .surface => WorldProviderSurface,
            .hell => WorldProviderHell,
            .sky => WorldProviderSky,
        };
    }
};

// What `getChunkProvider` made, which the garbage collector would take.
pub const Generator = union(enum) {
    surface: *ChunkProviderGenerate,
    hell: *ChunkProviderHell,
    sky: *ChunkProviderSky,
};

kind: Kind = .surface,
gpa: std.mem.Allocator = std.heap.smp_allocator,
world_obj: ?*World = null,
world_chunk_mgr: ?*WorldChunkManager = null, // java: worldChunkMgr
is_nether: bool = false,
is_hell_world: bool = false,
has_no_sky: bool = false,
light_brightness_table: [16]f32 = @splat(0), // java: lightBrightnessTable
world_type: i32 = 0,
colors_sunrise_sunset: [4]f32 = @splat(0),
generators: std.ArrayList(Generator) = .empty,
// What a test's subclass overrides `calculateCelestialAngle` with.
celestial_angle: ?*const fn (i64, f32) f32 = null,

/// java: WorldProvider.<init>()V
pub fn init(gpa: std.mem.Allocator, kind: Kind) WorldProvider {
    return .{ .gpa = gpa, .kind = kind };
}

// Frees what the provider made, not the provider.
pub fn deinit(self: *WorldProvider) void {
    for (self.generators.items) |generator| switch (generator) {
        .surface => |g| {
            g.deinit(self.gpa);
            self.gpa.destroy(g);
        },
        .hell => |g| self.gpa.destroy(g),
        .sky => |g| {
            g.deinit(self.gpa);
            self.gpa.destroy(g);
        },
    };
    self.generators.deinit(self.gpa);
    self.generators = .empty;
    self.freeChunkManager();
}

pub fn destroy(self: *WorldProvider) void {
    const gpa = self.gpa;
    self.deinit();
    switch (self.kind) {
        inline else => |k| gpa.destroy(oop.cast(k.Type(), self)),
    }
}

pub fn freeChunkManager(self: *WorldProvider) void {
    const manager = self.world_chunk_mgr orelse return;
    manager.deinit();
    switch (manager.kind) {
        .plain => self.gpa.destroy(manager),
        .hell => self.gpa.destroy(oop.cast(WorldChunkManagerHell, manager)),
    }
    self.world_chunk_mgr = null;
}

// The field `worldChunkMgr`.
pub fn worldChunkMgr(self: *WorldProvider) *WorldChunkManager {
    return self.world_chunk_mgr.?;
}

/// java: WorldProvider.registerWorld(LWorld;)V
pub fn registerWorld(self: *WorldProvider, world: *World) !void {
    self.world_obj = world;
    try oop.virtual(WorldProvider, "registerWorldChunkManager", self, .{});
    oop.virtual(WorldProvider, "generateLightBrightnessTable", self, .{});
}

/// java: WorldProvider.generateLightBrightnessTable()V
pub fn generateLightBrightnessTable(self: *WorldProvider) void {
    const base: f32 = 0.05;

    var i: i32 = 0;
    while (i <= 15) : (i += 1) {
        const dark = 1.0 - @as(f32, @floatFromInt(i)) / 15.0;
        self.light_brightness_table[@intCast(i)] = (1.0 - dark) / (dark * 3.0 + 1.0) * (1.0 - base) + base;
    }
}

/// java: WorldProvider.registerWorldChunkManager()V
pub fn registerWorldChunkManager(self: *WorldProvider) !void {
    const manager = try self.gpa.create(WorldChunkManager);
    manager.init(self.gpa, self.world_obj.?);
    self.freeChunkManager();
    self.world_chunk_mgr = manager;
}

/// java: WorldProvider.getChunkProvider()LIChunkProvider;
pub fn getChunkProvider(self: *WorldProvider) !IChunkProvider {
    try self.generators.ensureUnusedCapacity(self.gpa, 1);
    const generator = try self.gpa.create(ChunkProviderGenerate);
    generator.init(self.world_obj.?, self.world_obj.?.getRandomSeed());
    self.generators.appendAssumeCapacity(.{ .surface = generator });
    return .from(ChunkProviderGenerate, generator);
}

/// java: WorldProvider.canCoordinateBeSpawn(II)Z
pub fn canCoordinateBeSpawn(self: *WorldProvider, x: i32, z: i32) bool {
    const id = self.world_obj.?.getFirstUncoveredBlock(x, z);
    return id == Blocks.id.sand;
}

/// java: WorldProvider.calculateCelestialAngle(JF)F
pub fn calculateCelestialAngle(self: *WorldProvider, time: i64, partial: f32) f32 {
    if (self.celestial_angle) |override| return override(time, partial);
    const day_time = int.l2i(int.lrem(time, 24000));
    var angle = (@as(f32, @floatFromInt(day_time)) + partial) / 24000.0 - 0.25;
    if (angle < 0.0) {
        angle += 1.0;
    }

    if (angle > 1.0) {
        angle -= 1.0;
    }

    const linear = angle;
    angle = 1.0 - @as(f32, @floatCast((JMath.cos(@as(f64, angle) * std.math.pi) + 1.0) / 2.0));
    angle = linear + (angle - linear) / 3.0;
    return angle;
}

/// java: WorldProvider.calcSunriseSunsetColors(FF)[F
pub fn calcSunriseSunsetColors(self: *WorldProvider, angle: f32, _: f32) ?*[4]f32 {
    const width: f32 = 0.4;
    const height: f32 = MathHelper.cos(angle * @as(f32, std.math.pi) * 2.0) - 0.0;
    const horizon: f32 = -0.0;
    if (height >= horizon - width and height <= horizon + width) {
        const t = (height - horizon) / width * 0.5 + 0.5;
        var alpha = 1.0 - (1.0 - MathHelper.sin(t * @as(f32, std.math.pi))) * 0.99;
        alpha *= alpha;
        self.colors_sunrise_sunset[0] = t * 0.3 + 0.7;
        self.colors_sunrise_sunset[1] = t * t * 0.7 + 0.2;
        self.colors_sunrise_sunset[2] = t * t * 0.0 + 0.2;
        self.colors_sunrise_sunset[3] = alpha;
        return &self.colors_sunrise_sunset;
    } else {
        return null;
    }
}

/// java: WorldProvider.func_4096_a(FF)LVec3D;
pub fn func_4096_a(_: *WorldProvider, angle: f32, _: f32) Vec3D {
    var day: f32 = MathHelper.cos(angle * @as(f32, std.math.pi) * 2.0) * 2.0 + 0.5;
    if (day < 0.0) {
        day = 0.0;
    }

    if (day > 1.0) {
        day = 1.0;
    }

    var r: f32 = 192.0 / 255.0;
    var g: f32 = 216.0 / 255.0;
    var b: f32 = 1.0;
    r *= day * 0.94 + 0.06;
    g *= day * 0.94 + 0.06;
    b *= day * 0.91 + 0.09;
    return .createVector(r, g, b);
}

// The server calls it func_28108_d.
/// java: WorldProvider.canRespawnHere()Z
/// java: WorldProvider.func_28108_d()Z
pub fn canRespawnHere(_: *WorldProvider) bool {
    return true;
}

/// java: WorldProvider.getProviderForDimension(I)LWorldProvider;
pub fn getProviderForDimension(gpa: std.mem.Allocator, dimension: i32) !?*WorldProvider {
    if (dimension == -1) return &(try WorldProviderHell.init(gpa)).base;
    if (dimension == 0) return &(try WorldProviderSurface.init(gpa)).base;
    if (dimension == 1) return &(try WorldProviderSky.init(gpa)).base;
    return null;
}

/// java: WorldProvider.getCloudHeight()F
pub fn getCloudHeight(_: *WorldProvider) f32 {
    return 108.0;
}

/// java: WorldProvider.func_28112_c()Z
pub fn func_28112_c(_: *WorldProvider) bool {
    return true;
}
