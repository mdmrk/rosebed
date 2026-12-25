const java = @import("java");

const StatList = @import("../stats/StatList.zig");
const GuiSlot = @import("GuiSlot.zig");
const GuiStats = @import("GuiStats.zig");

const GuiSlotStatsGeneral = @This();

pub const Base = GuiSlot;

base: GuiSlot,
field_27276_a: *GuiStats,

/// java: GuiSlotStatsGeneral.<init>(LGuiStats;)V
pub fn init(gui: *GuiStats) GuiSlotStatsGeneral {
    var self: GuiSlotStatsGeneral = .{
        .base = .init(.stats_general, gui.base.mc, gui.base.width, gui.base.height, 32, gui.base.height -% 64, 10),
        .field_27276_a = gui,
    };
    self.base.func_27258_a(false);
    return self;
}

/// java: GuiSlotStatsGeneral.getSize()I
pub fn getSize(_: *GuiSlotStatsGeneral) i32 {
    return @intCast(StatList.field_25187_b.items.len);
}

/// java: GuiSlotStatsGeneral.elementClicked(IZ)V
pub fn elementClicked(_: *GuiSlotStatsGeneral, _: i32, _: bool) anyerror!void {}

/// java: GuiSlotStatsGeneral.isSelected(I)Z
pub fn isSelected(_: *GuiSlotStatsGeneral, _: i32) bool {
    return false;
}

/// java: GuiSlotStatsGeneral.getContentHeight()I
pub fn getContentHeight(self: *GuiSlotStatsGeneral) i32 {
    return self.getSize() *% 10;
}

/// java: GuiSlotStatsGeneral.drawBackground()V
pub fn drawBackground(self: *GuiSlotStatsGeneral) void {
    self.field_27276_a.base.drawDefaultBackground();
}

/// java: GuiSlotStatsGeneral.drawSlot(IIIILTessellator;)V
pub fn drawSlot(self: *GuiSlotStatsGeneral, var1: i32, var2: i32, var3: i32, _: i32, _: *GuiSlot.Tessellator) anyerror!void {
    const var6 = StatList.field_25187_b.items[@intCast(var1)];
    const gui = self.field_27276_a;
    const color: i32 = if (java.int.irem(var1, 2) == 0) 16777215 else 9474192;
    gui.base.base.drawString(gui.base.font_renderer, var6.stat_name, var2 +% 2, var3 +% 1, color);
    const var7 = try var6.func_27084_a(gui.base.mc.gpa, gui.field_27156_o.writeStat(var6));
    defer gui.base.mc.gpa.free(var7);
    gui.base.base.drawString(gui.base.font_renderer, var7, var2 +% 2 +% 213 -% gui.base.font_renderer.getStringWidth(var7), var3 +% 1, color);
}
