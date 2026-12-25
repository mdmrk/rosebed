const std = @import("std");

const java = @import("java");

const MathHelper = @import("../util/MathHelper.zig");
const GuiSlot = @import("GuiSlot.zig");

const int = java.int;

const GuiWorldSlot = @This();

pub const Base = GuiSlot;

pub const GuiSelectWorld = @import("GuiSelectWorld.zig");

base: GuiSlot,
parent_world_gui: *GuiSelectWorld,

/// java: GuiWorldSlot.<init>(LGuiSelectWorld;)V
pub fn init(gui: *GuiSelectWorld) GuiWorldSlot {
    return .{
        .base = .init(.world, gui.base.mc, gui.base.width, gui.base.height, 32, gui.base.height -% 64, 36),
        .parent_world_gui = gui,
    };
}

/// java: GuiWorldSlot.getSize()I
pub fn getSize(self: *GuiWorldSlot) i32 {
    return @intCast(self.parent_world_gui.getSize().len);
}

/// java: GuiWorldSlot.elementClicked(IZ)V
pub fn elementClicked(self: *GuiWorldSlot, var1: i32, var2: bool) anyerror!void {
    const gui = self.parent_world_gui;
    _ = gui.onElementSelected(var1);
    const var3 = gui.getSelectedWorld() >= 0 and gui.getSelectedWorld() < self.getSize();
    gui.getSelectButton().enabled = var3;
    gui.getRenameButton().enabled = var3;
    gui.getDeleteButton().enabled = var3;
    if (var2 and var3) {
        try gui.selectWorld(var1);
    }
}

/// java: GuiWorldSlot.isSelected(I)Z
pub fn isSelected(self: *GuiWorldSlot, var1: i32) bool {
    return var1 == self.parent_world_gui.getSelectedWorld();
}

/// java: GuiWorldSlot.getContentHeight()I
pub fn getContentHeight(self: *GuiWorldSlot) i32 {
    return @as(i32, @intCast(self.parent_world_gui.getSize().len)) *% 36;
}

/// java: GuiWorldSlot.drawBackground()V
pub fn drawBackground(self: *GuiWorldSlot) void {
    self.parent_world_gui.base.drawDefaultBackground();
}

/// java: GuiWorldSlot.drawSlot(IIIILTessellator;)V
pub fn drawSlot(self: *GuiWorldSlot, var1: i32, var2: i32, var3: i32, _: i32, _: *GuiSlot.Tessellator) anyerror!void {
    const gui = self.parent_world_gui;
    const gpa = gui.base.mc.gpa;
    const var6 = gui.getSize()[@intCast(var1)];
    var var7: []const u8 = var6.getDisplayName();
    var fallback: ?[]u8 = null;
    defer if (fallback) |f| gpa.free(f);
    if (MathHelper.stringNullOrLengthZero(var7)) {
        fallback = try std.fmt.allocPrint(gpa, "{s} {d}", .{ gui.func_22087_f(), var1 +% 1 });
        var7 = fallback.?;
    }

    var date_buf: [32]u8 = undefined;
    const date = gui.getDateFormatter().format(&date_buf, var6.func_22163_e());
    const var9 = var6.func_22159_c();
    const megabytes = @as(f32, @floatFromInt(int.ldiv(int.ldiv(var9, 1024) *% 100, 1024))) / 100.0;
    const size = try java.FloatingDecimal.toString(gpa, megabytes);
    defer gpa.free(size);
    const var8 = try std.fmt.allocPrint(gpa, "{s} ({s}, {s} MB)", .{ var6.getFileName(), date, size });
    defer gpa.free(var8);
    var converted: ?[]u8 = null;
    defer if (converted) |c| gpa.free(c);
    var var11: []const u8 = "";
    if (var6.func_22161_d()) {
        converted = try std.fmt.allocPrint(gpa, "{s} {s}", .{ gui.func_22088_h(), var11 });
        var11 = converted.?;
    }

    gui.base.base.drawString(gui.base.font_renderer, var7, var2 +% 2, var3 +% 1, 16777215);
    gui.base.base.drawString(gui.base.font_renderer, var8, var2 +% 2, var3 +% 12, 8421504);
    gui.base.base.drawString(gui.base.font_renderer, var11, var2 +% 2, var3 +% 12 +% 10, 8421504);
}
