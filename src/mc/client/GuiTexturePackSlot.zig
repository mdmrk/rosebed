const std = @import("std");

const java = @import("java");

const GuiSlot = @import("GuiSlot.zig");
const TexturePackBase = @import("TexturePackBase.zig");

const oop = java.oop;

const GuiTexturePackSlot = @This();

pub const Base = GuiSlot;

pub const GuiTexturePacks = @import("GuiTexturePacks.zig");

base: GuiSlot,
parent_texture_pack_gui: *GuiTexturePacks,

/// java: GuiTexturePackSlot.<init>(LGuiTexturePacks;)V
pub fn init(gui: *GuiTexturePacks) GuiTexturePackSlot {
    return .{
        .base = .init(.texture_pack, gui.base.mc, gui.base.width, gui.base.height, 32, gui.base.height -% 55 +% 4, 36),
        .parent_texture_pack_gui = gui,
    };
}

fn packs(self: *GuiTexturePackSlot) []*TexturePackBase {
    return self.parent_texture_pack_gui.base.mc.texture_pack_list.availableTexturePacks() catch @panic("OOM");
}

fn freePacks(self: *GuiTexturePackSlot, list: []*TexturePackBase) void {
    self.parent_texture_pack_gui.base.mc.texture_pack_list.gpa.free(list);
}

/// java: GuiTexturePackSlot.getSize()I
pub fn getSize(self: *GuiTexturePackSlot) i32 {
    const var1 = self.packs();
    defer self.freePacks(var1);
    return @intCast(var1.len);
}

/// java: GuiTexturePackSlot.elementClicked(IZ)V
pub fn elementClicked(self: *GuiTexturePackSlot, var1: i32, _: bool) anyerror!void {
    const var3 = self.packs();
    defer self.freePacks(var3);
    const mc = self.parent_texture_pack_gui.base.mc;
    _ = try mc.texture_pack_list.setTexturePack(var3[@intCast(var1)]);
    try mc.render_engine.refreshTextures();
}

/// java: GuiTexturePackSlot.isSelected(I)Z
pub fn isSelected(self: *GuiTexturePackSlot, var1: i32) bool {
    const var2 = self.packs();
    defer self.freePacks(var2);
    return self.parent_texture_pack_gui.base.mc.texture_pack_list.selected_texture_pack == var2[@intCast(var1)];
}

/// java: GuiTexturePackSlot.getContentHeight()I
pub fn getContentHeight(self: *GuiTexturePackSlot) i32 {
    return self.getSize() *% 36;
}

/// java: GuiTexturePackSlot.drawBackground()V
pub fn drawBackground(self: *GuiTexturePackSlot) void {
    self.parent_texture_pack_gui.base.drawDefaultBackground();
}

fn double(v: i32) f64 {
    return @floatFromInt(v);
}

/// java: GuiTexturePackSlot.drawSlot(IIIILTessellator;)V
pub fn drawSlot(self: *GuiTexturePackSlot, var1: i32, var2: i32, var3: i32, var4: i32, var5: *GuiSlot.Tessellator) anyerror!void {
    const gui = self.parent_texture_pack_gui;
    const list = self.packs();
    defer self.freePacks(list);
    const var6 = list[@intCast(var1)];
    try oop.virtual(TexturePackBase, "bindThumbnailTexture", var6, .{gui.base.mc});
    GuiSlot.GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    var5.startDrawingQuads();
    var5.setColorOpaque_I(16777215);
    var5.addVertexWithUV(double(var2), double(var3 +% var4), 0.0, 0.0, 1.0);
    var5.addVertexWithUV(double(var2 +% 32), double(var3 +% var4), 0.0, 1.0, 1.0);
    var5.addVertexWithUV(double(var2 +% 32), double(var3), 0.0, 1.0, 0.0);
    var5.addVertexWithUV(double(var2), double(var3), 0.0, 0.0, 0.0);
    var5.draw();
    // FontRenderer draws nothing for a null string.
    if (var6.texture_pack_file_name) |s| gui.base.base.drawString(gui.base.font_renderer, s, var2 +% 32 +% 2, var3 +% 1, 16777215);
    if (var6.first_description_line) |s| gui.base.base.drawString(gui.base.font_renderer, s, var2 +% 32 +% 2, var3 +% 12, 8421504);
    if (var6.second_description_line) |s| gui.base.base.drawString(gui.base.font_renderer, s, var2 +% 32 +% 2, var3 +% 12 +% 10, 8421504);
}
