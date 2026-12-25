const std = @import("std");

const Minecraft = @import("Minecraft.zig");
const ScaledResolution = @import("ScaledResolution.zig");

const LoadingScreenRenderer = @This();

field_1004_a: []const u8 = "",
io: std.Io,
mc: *Minecraft,
field_1007_c: []const u8 = "",
field_1006_d: i64,
field_1005_e: bool = false,

/// java: LoadingScreenRenderer.<init>(LMinecraft;)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, mc: *Minecraft) !*LoadingScreenRenderer {
    const self = try gpa.create(LoadingScreenRenderer);
    self.* = .{ .io = io, .mc = mc, .field_1006_d = currentTimeMillis(io) };
    return self;
}

pub fn deinit(self: *LoadingScreenRenderer, gpa: std.mem.Allocator) void {
    gpa.destroy(self);
}

fn currentTimeMillis(io: std.Io) i64 {
    return @intCast(@divFloor(std.Io.Clock.now(.real, io).nanoseconds, std.time.ns_per_ms));
}

// The MinecraftError that Java's methods here throw once the game is stopping. The ones behind
// IProgressUpdate cannot return it, so whoever calls them directly asks first.
pub fn checkRunning(self: *const LoadingScreenRenderer) error{MinecraftError}!void {
    if (!self.mc.running and !self.field_1005_e) return error.MinecraftError;
}

/// java: LoadingScreenRenderer.displayLoadingString(Ljava/lang/String;)V
pub fn displayLoadingString(self: *LoadingScreenRenderer, message: []const u8) void {
    if (!self.mc.running) {
        return;
    } else {
        self.field_1006_d = 0;
        self.field_1004_a = message;
        self.setLoadingProgress(-1);
        self.field_1006_d = 0;
    }
}

/// java: LoadingScreenRenderer.func_594_b(Ljava/lang/String;)V
pub fn resetProgressAndMessage(self: *LoadingScreenRenderer, _: []const u8) void {
    self.field_1005_e = true;
    // Cannot throw: field_1005_e was just set.
    self.func_597_c(self.field_1007_c) catch unreachable;
}

/// java: LoadingScreenRenderer.func_597_c(Ljava/lang/String;)V
pub fn func_597_c(self: *LoadingScreenRenderer, text: []const u8) error{MinecraftError}!void {
    if (!self.mc.running) {
        try self.checkRunning();
    } else {
        self.field_1007_c = text;
        _ = ScaledResolution.init(self.mc.game_settings, self.mc.display_width, self.mc.display_height);
        @panic("TODO(port: render-3)");
    }
}

/// java: LoadingScreenRenderer.printText(Ljava/lang/String;)V
pub fn printText(self: *LoadingScreenRenderer, text: []const u8) error{MinecraftError}!void {
    self.field_1005_e = false;
    try self.func_597_c(text);
}

/// java: LoadingScreenRenderer.setLoadingProgress(I)V
pub fn setLoadingProgress(self: *LoadingScreenRenderer, _: i32) void {
    if (!self.mc.running) {
        return;
    } else {
        const now = currentTimeMillis(self.io);
        if (now -% self.field_1006_d >= 20) {
            self.field_1006_d = now;
            @panic("TODO(port: render-3)");
        }
    }
}
