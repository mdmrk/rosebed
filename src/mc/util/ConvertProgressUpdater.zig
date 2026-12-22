const std = @import("std");

const ConvertProgressUpdater = @This();

// TODO(port: MinecraftServer)
pub const MinecraftServer = opaque {};

io: std.Io,
last_time_millis: i64,
mc_server: *MinecraftServer,

/// java: ConvertProgressUpdater.<init>(LMinecraftServer;)V
pub fn init(io: std.Io, server: *MinecraftServer) ConvertProgressUpdater {
    return .{ .io = io, .mc_server = server, .last_time_millis = currentTimeMillis(io) };
}

fn currentTimeMillis(io: std.Io) i64 {
    return @intCast(@divFloor(std.Io.Clock.now(.real, io).nanoseconds, std.time.ns_per_ms));
}

/// java: ConvertProgressUpdater.func_438_a(Ljava/lang/String;)V
pub fn resetProgressAndMessage(_: *ConvertProgressUpdater, _: []const u8) void {}

/// java: ConvertProgressUpdater.setLoadingProgress(I)V
pub fn setLoadingProgress(self: *ConvertProgressUpdater, percent: i32) void {
    if (currentTimeMillis(self.io) -% self.last_time_millis >= 1000) {
        self.last_time_millis = currentTimeMillis(self.io);
        std.log.info("Converting... {d}%", .{percent});
    }
}

/// java: ConvertProgressUpdater.displayLoadingString(Ljava/lang/String;)V
pub fn displayLoadingString(_: *ConvertProgressUpdater, _: []const u8) void {}
