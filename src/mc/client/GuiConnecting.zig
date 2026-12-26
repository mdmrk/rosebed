const std = @import("std");

const java = @import("java");

const StringTranslate = @import("../misc/StringTranslate.zig");
const NetClientHandler = @import("../net/NetClientHandler.zig");
const Packet2Handshake = @import("../net/Packet2Handshake.zig");
const GuiButton = @import("GuiButton.zig");
const GuiConnectFailed = @import("GuiConnectFailed.zig");
const GuiScreen = @import("GuiScreen.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;
const oop = java.oop;

const GuiConnecting = @This();

pub const Base = GuiScreen;

// ThreadConnectToServer. A test starts no thread.
pub var launch: *const fn (*GuiConnecting) anyerror!void = startThread;
// The handler of a new connection. A test opens no socket.
pub var connect: *const fn (std.mem.Allocator, std.Io, *Minecraft, []const u8, i32) anyerror!*NetClientHandler = openSocket;

fn openSocket(gpa: std.mem.Allocator, io: std.Io, mc: *Minecraft, host: []const u8, port: i32) anyerror!*NetClientHandler {
    return NetClientHandler.init(gpa, io, mc, host, port);
}

base: GuiScreen,
button: GuiButton = undefined,
client_handler: std.atomic.Value(?*NetClientHandler) = .init(null),
cancelled: std.atomic.Value(bool) = .init(false),
// The connecting thread no longer touches the screen.
finished: std.atomic.Value(bool) = .init(false),
// Written by the thread before `finished`, shown by the main thread.
failure: ?anyerror = null,
host: []u8,
port: i32,

/// java: GuiConnecting.<init>(LMinecraft;Ljava/lang/String;I)V
pub fn init(mc: *Minecraft, host: []const u8, port: i32) anyerror!*GuiConnecting {
    var base: GuiScreen = .init();
    base.base.kind = .connecting;
    base.mc = mc;
    std.log.info("Connecting to {s}, {d}", .{ host, port });
    try mc.changeWorld1(null);
    const self = try mc.gpa.create(GuiConnecting);
    errdefer mc.gpa.destroy(self);
    self.* = .{ .base = base, .host = try mc.gpa.dupe(u8, host), .port = port };
    errdefer mc.gpa.free(self.host);
    try launch(self);
    return self;
}

// Only once `finished`: the client handler lives on, as the world holds it.
pub fn destroy(self: *GuiConnecting) void {
    const gpa = self.base.mc.gpa;
    gpa.free(self.host);
    self.base.deinit(gpa);
    gpa.destroy(self);
}

fn startThread(self: *GuiConnecting) anyerror!void {
    const thread = try std.Thread.spawn(.{}, run, .{self});
    thread.detach();
}

/// The body of the connecting thread.
pub fn run(self: *GuiConnecting) void {
    defer self.finished.store(true, .release);
    self.connectAndGreet() catch |err| {
        self.failure = err;
    };
}

fn connectAndGreet(self: *GuiConnecting) !void {
    const mc = self.base.mc;
    const handler = setNetClientHandler(self, try connect(mc.gpa, mc.io, mc, self.host, self.port));
    if (isCancelled(self)) return;
    const packet = try Packet2Handshake.initUsername(mc.gpa, mc.session.?.username);
    handler.addToSendQueue(&packet.base);
}

// What the thread's catch blocks pass to "disconnect.genericReason".
pub fn failureReason(gpa: std.mem.Allocator, err: anyerror, host: []const u8, port: i32) std.mem.Allocator.Error![]u8 {
    return switch (err) {
        error.IllegalArgument => std.fmt.allocPrint(gpa, "java.lang.IllegalArgumentException: port out of range:{d}", .{port}),
        error.UnknownHostName => std.fmt.allocPrint(gpa, "Unknown host '{s}'", .{host}),
        error.ConnectionRefused => gpa.dupe(u8, "Connection refused (Connection refused)"),
        error.Timeout => gpa.dupe(u8, "Connection timed out (Connection timed out)"),
        else => gpa.dupe(u8, @errorName(err)),
    };
}

/// java: GuiConnecting.updateScreen()V
pub fn updateScreen(self: *GuiConnecting) anyerror!void {
    if (getNetClientHandler(self)) |handler| {
        try handler.processReadPackets();
    }

    if (self.finished.load(.acquire)) {
        if (self.failure) |err| {
            self.failure = null;
            if (!isCancelled(self)) try self.showFailure(err);
        }
    }
}

fn showFailure(self: *GuiConnecting, err: anyerror) !void {
    const mc = self.base.mc;
    const reason = try failureReason(mc.gpa, err, self.host, self.port);
    defer mc.gpa.free(reason);
    const screen = try GuiConnectFailed.init(mc.gpa, "connect.failed", "disconnect.genericReason", &.{.{ .string = reason }});
    if (mc.connect_failed) |*old| old.deinit(mc.gpa);
    mc.connect_failed = screen;
    try mc.displayGuiScreen(&mc.connect_failed.?.base);
}

/// java: GuiConnecting.keyTyped(CI)V
pub fn keyTyped(_: *GuiConnecting, _: u16, _: i32) anyerror!void {}

/// java: GuiConnecting.initGui()V
pub fn initGui(self: *GuiConnecting) anyerror!void {
    const translate = StringTranslate.getInstance();
    self.base.control_list.clearRetainingCapacity();
    self.button = .init(0, int.idiv(self.base.width, 2) -% 100, int.idiv(self.base.height, 4) +% 120 +% 12, translate.translateKey("gui.cancel"));
    try self.base.control_list.append(self.base.mc.gpa, &self.button);
}

/// java: GuiConnecting.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiConnecting, button: *GuiButton) anyerror!void {
    if (button.id == 0) {
        self.cancelled.store(true, .release);
        if (getNetClientHandler(self)) |handler| {
            handler.disconnect();
        }

        try self.base.mc.displayGuiScreen(self.base.mc.newMainMenu());
    }
}

/// java: GuiConnecting.drawScreen(IIF)V
pub fn drawScreen(self: *GuiConnecting, var1: i32, var2: i32, var3: f32) anyerror!void {
    self.base.drawDefaultBackground();
    const var4 = StringTranslate.getInstance();
    const x = int.idiv(self.base.width, 2);
    const y = int.idiv(self.base.height, 2);
    const font = self.base.font_renderer;
    if (getNetClientHandler(self)) |handler| {
        self.base.base.drawCenteredString(font, var4.translateKey("connect.authorizing"), x, y -% 50, 16777215);
        // The font draws nothing for null, which is not what it does for "".
        if (handler.field_1209_a) |text| self.base.base.drawCenteredString(font, text, x, y -% 10, 16777215);
    } else {
        self.base.base.drawCenteredString(font, var4.translateKey("connect.connecting"), x, y -% 50, 16777215);
        self.base.base.drawCenteredString(font, "", x, y -% 10, 16777215);
    }

    try oop.super(GuiConnecting, "drawScreen", self, .{ var1, var2, var3 });
}

/// java: GuiConnecting.setNetClientHandler(LGuiConnecting;LNetClientHandler;)LNetClientHandler;
pub fn setNetClientHandler(self: *GuiConnecting, handler: *NetClientHandler) *NetClientHandler {
    self.client_handler.store(handler, .release);
    return handler;
}

/// java: GuiConnecting.isCancelled(LGuiConnecting;)Z
pub fn isCancelled(self: *const GuiConnecting) bool {
    return self.cancelled.load(.acquire);
}

/// java: GuiConnecting.getNetClientHandler(LGuiConnecting;)LNetClientHandler;
pub fn getNetClientHandler(self: *const GuiConnecting) ?*NetClientHandler {
    return self.client_handler.load(.acquire);
}
