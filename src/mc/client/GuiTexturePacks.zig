const std = @import("std");

const java = @import("java");

const StringTranslate = @import("../misc/StringTranslate.zig");
const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");
const GuiSmallButton = @import("GuiSmallButton.zig");
const GuiTexturePackSlot = @import("GuiTexturePackSlot.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;
const oop = java.oop;

const GuiTexturePacks = @This();

pub const Base = GuiScreen;

base: GuiScreen,
gui_screen: *GuiScreen,
field_6454_o: i32 = -1,
file_location: []u8 = &.{},
gui_texture_pack_slot: ?GuiTexturePackSlot = null,
buttons: [2]GuiSmallButton = undefined,

/// java: GuiTexturePacks.<init>(LGuiScreen;)V
pub fn init(parent: *GuiScreen) GuiTexturePacks {
    var base: GuiScreen = .init();
    base.base.kind = .texture_packs;
    return .{ .base = base, .gui_screen = parent };
}

pub fn deinit(self: *GuiTexturePacks, gpa: std.mem.Allocator) void {
    gpa.free(self.file_location);
    self.base.deinit(gpa);
}

/// java: GuiTexturePacks.initGui()V
pub fn initGui(self: *GuiTexturePacks) anyerror!void {
    const mc = self.base.mc;
    const gpa = mc.gpa;
    const var1 = StringTranslate.getInstance();
    const center = int.idiv(self.base.width, 2);
    self.buttons[0] = .init(5, center -% 154, self.base.height -% 48, var1.translateKey("texturePack.openFolder"));
    try self.base.control_list.append(gpa, &self.buttons[0].base);
    self.buttons[1] = .init(6, center +% 4, self.base.height -% 48, var1.translateKey("gui.done"));
    try self.base.control_list.append(gpa, &self.buttons[1].base);
    try mc.texture_pack_list.updateAvaliableTexturePacks();
    const dir = try Minecraft.getMinecraftDir(gpa, mc.io);
    const location = blk: {
        if (std.fs.path.isAbsolute(dir)) break :blk try std.fs.path.join(gpa, &.{ dir, "texturepacks" });
        const cwd = try std.process.currentPathAlloc(mc.io, gpa);
        defer gpa.free(cwd);
        break :blk try std.fs.path.join(gpa, &.{ cwd, dir, "texturepacks" });
    };
    gpa.free(self.file_location);
    self.file_location = location;
    self.gui_texture_pack_slot = .init(self);
    self.gui_texture_pack_slot.?.base.registerScrollButtons(null, 7, 8);
}

/// java: GuiTexturePacks.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiTexturePacks, button: *GuiButton) anyerror!void {
    const mc = self.base.mc;
    if (button.enabled) {
        if (button.id == 5) {
            const url = try std.mem.concat(mc.gpa, u8, &.{ "file://", self.file_location });
            defer mc.gpa.free(url);
            Minecraft.lwjgl.openURL(url);
        } else if (button.id == 6) {
            try mc.render_engine.refreshTextures();
            try mc.displayGuiScreen(self.gui_screen);
        } else {
            self.gui_texture_pack_slot.?.base.actionPerformed(button);
        }
    }
}

/// java: GuiTexturePacks.mouseClicked(III)V
pub fn mouseClicked(self: *GuiTexturePacks, var1: i32, var2: i32, var3: i32) anyerror!void {
    try oop.super(GuiTexturePacks, "mouseClicked", self, .{ var1, var2, var3 });
}

/// java: GuiTexturePacks.mouseMovedOrUp(III)V
pub fn mouseMovedOrUp(self: *GuiTexturePacks, var1: i32, var2: i32, var3: i32) anyerror!void {
    try oop.super(GuiTexturePacks, "mouseMovedOrUp", self, .{ var1, var2, var3 });
}

/// java: GuiTexturePacks.drawScreen(IIF)V
pub fn drawScreen(self: *GuiTexturePacks, var1: i32, var2: i32, var3: f32) anyerror!void {
    const mc = self.base.mc;
    try self.gui_texture_pack_slot.?.base.drawScreen(mc.io, var1, var2, var3);
    if (self.field_6454_o <= 0) {
        try mc.texture_pack_list.updateAvaliableTexturePacks();
        self.field_6454_o +%= 20;
    }

    const var4 = StringTranslate.getInstance();
    self.base.base.drawCenteredString(self.base.font_renderer, var4.translateKey("texturePack.title"), int.idiv(self.base.width, 2), 16, 16777215);
    self.base.base.drawCenteredString(self.base.font_renderer, var4.translateKey("texturePack.folderInfo"), int.idiv(self.base.width, 2) -% 77, self.base.height -% 26, 8421504);
    try oop.super(GuiTexturePacks, "drawScreen", self, .{ var1, var2, var3 });
}

/// java: GuiTexturePacks.updateScreen()V
pub fn updateScreen(self: *GuiTexturePacks) anyerror!void {
    try oop.super(GuiTexturePacks, "updateScreen", self, .{});
    self.field_6454_o -%= 1;
}
