const std = @import("std");

const java = @import("java");

const ChatAllowedCharacters = @import("../misc/ChatAllowedCharacters.zig");
const StringTranslate = @import("../misc/StringTranslate.zig");
const MathHelper = @import("../util/MathHelper.zig");
const ISaveFormat = @import("../world/ISaveFormat.zig");
const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");
const GuiTextField = @import("GuiTextField.zig");
const Minecraft = @import("Minecraft.zig");
const PlayerControllerSP = @import("PlayerControllerSP.zig");

const int = java.int;
const oop = java.oop;

const GuiCreateWorld = @This();

pub const Base = GuiScreen;

// What String.trim strips.
const trim_chars = blk: {
    var chars: [33]u8 = undefined;
    for (&chars, 0..) |*c, i| c.* = i;
    break :blk chars;
};

base: GuiScreen,
field_22131_a: *GuiScreen,
textbox_world_name: ?GuiTextField = null,
textbox_seed: ?GuiTextField = null,
folder_name: []u8 = &.{},
create_clicked: bool = false,
buttons: [2]GuiButton = undefined,

/// java: GuiCreateWorld.<init>(LGuiScreen;)V
pub fn init(parent: *GuiScreen) GuiCreateWorld {
    var base: GuiScreen = .init();
    base.base.kind = .create_world;
    return .{ .base = base, .field_22131_a = parent };
}

pub fn deinit(self: *GuiCreateWorld, gpa: std.mem.Allocator) void {
    if (self.textbox_world_name) |*field| field.deinit();
    if (self.textbox_seed) |*field| field.deinit();
    gpa.free(self.folder_name);
    self.base.deinit(gpa);
}

/// java: GuiCreateWorld.updateScreen()V
pub fn updateScreen(self: *GuiCreateWorld) anyerror!void {
    self.textbox_world_name.?.updateCursorCounter();
    self.textbox_seed.?.updateCursorCounter();
}

/// java: GuiCreateWorld.initGui()V
pub fn initGui(self: *GuiCreateWorld) anyerror!void {
    const gpa = self.base.mc.gpa;
    const translate = StringTranslate.getInstance();
    Minecraft.lwjgl.enableRepeatEvents(true);
    self.base.control_list.clearRetainingCapacity();
    const x = int.idiv(self.base.width, 2) -% 100;
    const y = int.idiv(self.base.height, 4);
    self.buttons[0] = .init(0, x, y +% 96 +% 12, translate.translateKey("selectWorld.create"));
    try self.base.control_list.append(gpa, &self.buttons[0]);
    self.buttons[1] = .init(1, x, y +% 120 +% 12, translate.translateKey("gui.cancel"));
    try self.base.control_list.append(gpa, &self.buttons[1]);
    if (self.textbox_world_name) |*field| field.deinit();
    self.textbox_world_name = null;
    self.textbox_world_name = try .init(gpa, &self.base, self.base.font_renderer, x, 60, 200, 20, translate.translateKey("selectWorld.newWorld"));
    self.textbox_world_name.?.is_focused = true;
    self.textbox_world_name.?.setMaxStringLength(32);
    if (self.textbox_seed) |*field| field.deinit();
    self.textbox_seed = null;
    self.textbox_seed = try .init(gpa, &self.base, self.base.font_renderer, x, 116, 200, 20, "");
    try self.func_22129_j();
}

/// java: GuiCreateWorld.func_22129_j()V
fn func_22129_j(self: *GuiCreateWorld) !void {
    const gpa = self.base.mc.gpa;
    const text = try self.textbox_world_name.?.getText(gpa);
    defer gpa.free(text);
    const folder = try gpa.dupe(u8, std.mem.trim(u8, text, &trim_chars));
    defer gpa.free(folder);
    // Every one of these is ASCII, so the bytes of UTF-8 will do.
    for (ChatAllowedCharacters.allowedCharactersArray) |var4| {
        std.mem.replaceScalar(u8, folder, @intCast(var4), '_');
    }

    const named: []const u8 = if (MathHelper.stringNullOrLengthZero(folder)) "World" else folder;
    const unused = try generateUnusedFolderName(gpa, self.base.mc.getSaveLoader().?, named);
    gpa.free(self.folder_name);
    self.folder_name = unused;
}

/// java: GuiCreateWorld.generateUnusedFolderName(LISaveFormat;Ljava/lang/String;)Ljava/lang/String;
pub fn generateUnusedFolderName(gpa: std.mem.Allocator, saves: ISaveFormat, name: []const u8) anyerror![]u8 {
    var var1 = try gpa.dupe(u8, name);
    errdefer gpa.free(var1);
    while (try saves.getWorldInfo(var1)) |found| {
        var info = found;
        info.deinit();
        const longer = try std.mem.concat(gpa, u8, &.{ var1, "-" });
        gpa.free(var1);
        var1 = longer;
    }

    return var1;
}

/// java: GuiCreateWorld.onGuiClosed()V
pub fn onGuiClosed(_: *GuiCreateWorld) anyerror!void {
    Minecraft.lwjgl.enableRepeatEvents(false);
}

/// java: GuiCreateWorld.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiCreateWorld, var1: *GuiButton) anyerror!void {
    if (var1.enabled) {
        const mc = self.base.mc;
        if (var1.id == 1) {
            try mc.displayGuiScreen(self.field_22131_a);
        } else if (var1.id == 0) {
            try mc.displayGuiScreen(null);
            if (self.create_clicked) {
                return;
            }

            self.create_clicked = true;
            var random: java.Random = .initUnseeded();
            var var2 = random.nextLong();
            const var4 = try self.textbox_seed.?.getText(mc.gpa);
            defer mc.gpa.free(var4);
            if (!MathHelper.stringNullOrLengthZero(var4)) {
                if (int.parseLong(var4)) |var5| {
                    if (var5 != 0) {
                        var2 = var5;
                    }
                } else |_| {
                    var2 = java.string.hashCode(var4);
                }
            }

            const controller = try mc.gpa.create(PlayerControllerSP);
            controller.* = .init(mc);
            mc.player_controller = &controller.base;
            const name = try self.textbox_world_name.?.getText(mc.gpa);
            defer mc.gpa.free(name);
            try mc.startWorld(self.folder_name, name, var2);
            try mc.displayGuiScreen(null);
        }
    }
}

/// java: GuiCreateWorld.keyTyped(CI)V
pub fn keyTyped(self: *GuiCreateWorld, var1: u16, var2: i32) anyerror!void {
    if (self.textbox_world_name.?.is_focused) {
        try self.textbox_world_name.?.textboxKeyTyped(var1, var2);
    } else {
        try self.textbox_seed.?.textboxKeyTyped(var1, var2);
    }

    if (var1 == 13) {
        try oop.virtual(GuiScreen, "actionPerformed", &self.base, .{self.base.control_list.items[0]});
    }

    self.base.control_list.items[0].enabled = self.textbox_world_name.?.text.items.len > 0;
    try self.func_22129_j();
}

/// java: GuiCreateWorld.mouseClicked(III)V
pub fn mouseClicked(self: *GuiCreateWorld, var1: i32, var2: i32, var3: i32) anyerror!void {
    try oop.super(GuiCreateWorld, "mouseClicked", self, .{ var1, var2, var3 });
    self.textbox_world_name.?.mouseClicked(var1, var2, var3);
    self.textbox_seed.?.mouseClicked(var1, var2, var3);
}

/// java: GuiCreateWorld.drawScreen(IIF)V
pub fn drawScreen(self: *GuiCreateWorld, var1: i32, var2: i32, var3: f32) anyerror!void {
    const gpa = self.base.mc.gpa;
    const var4 = StringTranslate.getInstance();
    self.base.drawDefaultBackground();
    const gui = &self.base.base;
    const font = self.base.font_renderer;
    const x = int.idiv(self.base.width, 2) -% 100;
    gui.drawCenteredString(font, var4.translateKey("selectWorld.create"), int.idiv(self.base.width, 2), int.idiv(self.base.height, 4) -% 60 +% 20, 16777215);
    gui.drawString(font, var4.translateKey("selectWorld.enterName"), x, 47, 10526880);
    const result = try std.mem.concat(gpa, u8, &.{ var4.translateKey("selectWorld.resultFolder"), " ", self.folder_name });
    defer gpa.free(result);
    gui.drawString(font, result, x, 85, 10526880);
    gui.drawString(font, var4.translateKey("selectWorld.enterSeed"), x, 104, 10526880);
    gui.drawString(font, var4.translateKey("selectWorld.seedInfo"), x, 140, 10526880);
    try self.textbox_world_name.?.drawTextBox();
    try self.textbox_seed.?.drawTextBox();
    try oop.super(GuiCreateWorld, "drawScreen", self, .{ var1, var2, var3 });
}

/// java: GuiCreateWorld.selectNextField()V
pub fn selectNextField(self: *GuiCreateWorld) void {
    if (self.textbox_world_name.?.is_focused) {
        self.textbox_world_name.?.setFocused(false);
        self.textbox_seed.?.setFocused(true);
    } else {
        self.textbox_world_name.?.setFocused(true);
        self.textbox_seed.?.setFocused(false);
    }
}
