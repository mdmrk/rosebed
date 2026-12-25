const java = @import("java");

const StatBase = @import("../stats/StatBase.zig");
const StatCrafting = @import("../stats/StatCrafting.zig");
const StatList = @import("../stats/StatList.zig");
const GuiSlot = @import("GuiSlot.zig");
const GuiSlotStats = @import("GuiSlotStats.zig");
const SorterStatsBlock = @import("SorterStatsBlock.zig");

const oop = java.oop;

const GuiSlotStatsBlock = @This();

pub const Base = GuiSlotStats;

base: GuiSlotStats,
field_27274_a: *GuiSlotStats.GuiStats,
sorter: SorterStatsBlock,

/// java: GuiSlotStatsBlock.<init>(LGuiStats;)V
pub fn init(gui: *GuiSlotStats.GuiStats) !*GuiSlotStatsBlock {
    const gpa = gui.base.mc.gpa;
    const self = try gpa.create(GuiSlotStatsBlock);
    errdefer gpa.destroy(self);
    self.base = .init(.stats_block, gui);
    self.field_27274_a = gui;
    errdefer self.base.field_27273_c.deinit(gpa);

    for (StatList.field_25185_d.items) |stat| {
        const var3 = oop.cast(StatCrafting, stat);
        var var4 = false;
        const var5: usize = @intCast(var3.func_25072_b());
        if (gui.field_27156_o.writeStat(&var3.base) > 0) {
            var4 = true;
        } else if (StatList.field_25172_A[var5] != null and gui.field_27156_o.writeStat(StatList.field_25172_A[var5].?) > 0) {
            var4 = true;
        } else if (StatList.field_25158_z[var5] != null and gui.field_27156_o.writeStat(StatList.field_25158_z[var5].?) > 0) {
            var4 = true;
        }

        if (var4) {
            try self.base.field_27273_c.append(gpa, var3);
        }
    }

    self.sorter = .init(self, gui);
    self.base.field_27272_d = self.sorter.comparator();
    return self;
}

pub fn deinit(self: *GuiSlotStatsBlock) void {
    const gpa = self.field_27274_a.base.mc.gpa;
    self.base.field_27273_c.deinit(gpa);
    gpa.destroy(self);
}

/// java: GuiSlotStatsBlock.func_27260_a(IILTessellator;)V
pub fn func_27260_a(self: *GuiSlotStatsBlock, var1: i32, var2: i32, var3: *GuiSlot.Tessellator) void {
    oop.super(GuiSlotStatsBlock, "func_27260_a", self, .{ var1, var2, var3 });
    const gui = self.field_27274_a;
    if (self.base.field_27268_b == 0) {
        gui.func_27128_a(var1 +% 115 -% 18 +% 1, var2 +% 1 +% 1, 18, 18);
    } else {
        gui.func_27128_a(var1 +% 115 -% 18, var2 +% 1, 18, 18);
    }

    if (self.base.field_27268_b == 1) {
        gui.func_27128_a(var1 +% 165 -% 18 +% 1, var2 +% 1 +% 1, 36, 18);
    } else {
        gui.func_27128_a(var1 +% 165 -% 18, var2 +% 1, 36, 18);
    }

    if (self.base.field_27268_b == 2) {
        gui.func_27128_a(var1 +% 215 -% 18 +% 1, var2 +% 1 +% 1, 54, 18);
    } else {
        gui.func_27128_a(var1 +% 215 -% 18, var2 +% 1, 54, 18);
    }
}

fn crafting(stat: ?*StatBase) ?*StatCrafting {
    return oop.cast(StatCrafting, stat orelse return null);
}

/// java: GuiSlotStatsBlock.drawSlot(IIIILTessellator;)V
pub fn drawSlot(self: *GuiSlotStatsBlock, var1: i32, var2: i32, var3: i32, _: i32, _: *GuiSlot.Tessellator) anyerror!void {
    const var6 = self.base.func_27264_b(var1);
    const var7 = var6.func_25072_b();
    self.field_27274_a.func_27148_a(var2 +% 40, var3, var7);
    const even = java.int.irem(var1, 2) == 0;
    try self.base.func_27265_a(crafting(StatList.field_25158_z[@intCast(var7)]), var2 +% 115, var3, even);
    try self.base.func_27265_a(crafting(StatList.field_25172_A[@intCast(var7)]), var2 +% 165, var3, even);
    try self.base.func_27265_a(var6, var2 +% 215, var3, even);
}

/// java: GuiSlotStatsBlock.func_27263_a(I)Ljava/lang/String;
pub fn func_27263_a(_: *GuiSlotStatsBlock, var1: i32) []const u8 {
    return if (var1 == 0) "stat.crafted" else if (var1 == 1) "stat.used" else "stat.mined";
}
