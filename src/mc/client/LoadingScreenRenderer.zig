const std = @import("std");

const int = @import("java").int;

const Minecraft = @import("Minecraft.zig");
const ScaledResolution = @import("ScaledResolution.zig");
const Tessellator = @import("Tessellator.zig");

const LoadingScreenRenderer = @This();

// TODO(port: GL11)
const GL11 = struct {
    const GL_DEPTH_BUFFER_BIT: i32 = 256;
    const GL_COLOR_BUFFER_BIT: i32 = 16384;
    const GL_MODELVIEW: i32 = 5888;
    const GL_PROJECTION: i32 = 5889;
    const GL_TEXTURE_2D: i32 = 3553;

    fn glClear(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glMatrixMode(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glLoadIdentity() void {
        @panic("TODO(port: GL11)");
    }
    fn glOrtho(_: f64, _: f64, _: f64, _: f64, _: f64, _: f64) void {
        @panic("TODO(port: GL11)");
    }
    fn glTranslatef(_: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
    fn glBindTexture(_: i32, _: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glEnable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glDisable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
};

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
        const var2 = ScaledResolution.init(self.mc.game_settings, self.mc.display_width, self.mc.display_height);
        GL11.glClear(GL11.GL_DEPTH_BUFFER_BIT);
        GL11.glMatrixMode(GL11.GL_PROJECTION);
        GL11.glLoadIdentity();
        GL11.glOrtho(0.0, var2.field_25121_a, var2.field_25120_b, 0.0, 100.0, 300.0);
        GL11.glMatrixMode(GL11.GL_MODELVIEW);
        GL11.glLoadIdentity();
        GL11.glTranslatef(0.0, 0.0, -200.0);
    }
}

/// java: LoadingScreenRenderer.printText(Ljava/lang/String;)V
pub fn printText(self: *LoadingScreenRenderer, text: []const u8) error{MinecraftError}!void {
    self.field_1005_e = false;
    try self.func_597_c(text);
}

/// java: LoadingScreenRenderer.setLoadingProgress(I)V
pub fn setLoadingProgress(self: *LoadingScreenRenderer, progress: i32) void {
    if (!self.mc.running) {
        return;
    } else {
        const now = currentTimeMillis(self.io);
        if (now -% self.field_1006_d >= 20) {
            self.field_1006_d = now;
            const var4 = ScaledResolution.init(self.mc.game_settings, self.mc.display_width, self.mc.display_height);
            const var5 = var4.getScaledWidth();
            const var6 = var4.getScaledHeight();
            GL11.glClear(GL11.GL_DEPTH_BUFFER_BIT);
            GL11.glMatrixMode(GL11.GL_PROJECTION);
            GL11.glLoadIdentity();
            GL11.glOrtho(0.0, var4.field_25121_a, var4.field_25120_b, 0.0, 100.0, 300.0);
            GL11.glMatrixMode(GL11.GL_MODELVIEW);
            GL11.glLoadIdentity();
            GL11.glTranslatef(0.0, 0.0, -200.0);
            GL11.glClear(GL11.GL_DEPTH_BUFFER_BIT | GL11.GL_COLOR_BUFFER_BIT);
            const var7 = &Tessellator.instance;
            const var8 = self.mc.render_engine.getTexture("/gui/background.png");
            GL11.glBindTexture(GL11.GL_TEXTURE_2D, var8);
            const var9: f32 = 32.0;
            const w: f64 = @floatFromInt(var5);
            const h: f64 = @floatFromInt(var6);
            const u: f64 = @as(f32, @floatFromInt(var5)) / var9;
            const v: f64 = @as(f32, @floatFromInt(var6)) / var9;
            var7.startDrawingQuads();
            var7.setColorOpaque_I(4210752);
            var7.addVertexWithUV(0.0, h, 0.0, 0.0, v);
            var7.addVertexWithUV(w, h, 0.0, u, v);
            var7.addVertexWithUV(w, 0.0, 0.0, u, 0.0);
            var7.addVertexWithUV(0.0, 0.0, 0.0, 0.0, 0.0);
            var7.draw();
            if (progress >= 0) {
                const var10: i32 = 100;
                const var11: i32 = 2;
                const var12 = int.idiv(var5, 2) -% int.idiv(var10, 2);
                const var13 = int.idiv(var6, 2) +% 16;
                const left: f64 = @floatFromInt(var12);
                const top: f64 = @floatFromInt(var13);
                const bottom: f64 = @floatFromInt(var13 +% var11);
                const full: f64 = @floatFromInt(var12 +% var10);
                const done: f64 = @floatFromInt(var12 +% progress);
                GL11.glDisable(GL11.GL_TEXTURE_2D);
                var7.startDrawingQuads();
                var7.setColorOpaque_I(8421504);
                var7.addVertex(left, top, 0.0);
                var7.addVertex(left, bottom, 0.0);
                var7.addVertex(full, bottom, 0.0);
                var7.addVertex(full, top, 0.0);
                var7.setColorOpaque_I(8454016);
                var7.addVertex(left, top, 0.0);
                var7.addVertex(left, bottom, 0.0);
                var7.addVertex(done, bottom, 0.0);
                var7.addVertex(done, top, 0.0);
                var7.draw();
                GL11.glEnable(GL11.GL_TEXTURE_2D);
            }

            const font = &self.mc.font_renderer;
            font.drawStringWithShadow(self.field_1007_c, int.idiv(var5 -% font.getStringWidth(self.field_1007_c), 2), int.idiv(var6, 2) -% 4 -% 16, 16777215);
            font.drawStringWithShadow(self.field_1004_a, int.idiv(var5 -% font.getStringWidth(self.field_1004_a), 2), int.idiv(var6, 2) -% 4 +% 8, 16777215);
            Minecraft.lwjgl.displayUpdate();
            std.Thread.yield() catch {};
        }
    }
}
