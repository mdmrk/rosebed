const std = @import("std");

const WorldProvider = @import("WorldProvider.zig");

const WorldProviderSurface = @This();

pub const Base = WorldProvider;

base: WorldProvider,

/// java: WorldProviderSurface.<init>()V
pub fn init(gpa: std.mem.Allocator) !*WorldProviderSurface {
    const self = try gpa.create(WorldProviderSurface);
    self.* = .{ .base = .init(gpa, .surface) };
    return self;
}
