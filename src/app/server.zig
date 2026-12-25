const std = @import("std");

const mc = @import("mc");
const MinecraftServer = mc.MinecraftServer;

// The Java's ThreadCommandReader: console lines go to the server's command queue.
fn readCommands(server: *MinecraftServer) void {
    var buffer: [4096]u8 = undefined;
    var reader = std.Io.File.stdin().readerStreaming(server.io, &buffer);
    while (server.server_running) {
        const line = reader.interface.takeDelimiter('\n') catch return orelse return;
        server.addCommand(std.mem.trimEnd(u8, line, "\r"), .from(MinecraftServer, server)) catch return;
    }
}

fn log(level: MinecraftServer.Level, message: []const u8) void {
    std.debug.print("[{s}] {s}\n", .{ switch (level) {
        .info => "INFO",
        .warning => "WARNING",
        .severe => "SEVERE",
    }, message });
}

pub fn main(init: std.process.Init) !void {
    @import("java").Random.seedFromClock(init.io);
    mc.Items.clinit();
    mc.BiomeGenBase.clinit();
    mc.ChunkBlockMap.clinit();
    mc.StatList.init();
    MinecraftServer.logger = log;

    var server: MinecraftServer = .init(init.gpa, init.io);
    const reader = try std.Thread.spawn(.{}, readCommands, .{&server});
    reader.detach();
    // Ends the process.
    server.run();
}
