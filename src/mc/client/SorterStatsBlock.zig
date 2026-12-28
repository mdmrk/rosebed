const StatBase = @import("../stats/StatBase.zig");
const StatCrafting = @import("../stats/StatCrafting.zig");
const StatList = @import("../stats/StatList.zig");
const GuiSlotStats = @import("GuiSlotStats.zig");
const GuiSlotStatsBlock = @import("GuiSlotStatsBlock.zig");

const SorterStatsBlock = @This();

field_27299_a: *GuiSlotStats.GuiStats,
field_27298_b: *GuiSlotStatsBlock,

/// java: SorterStatsBlock.<init>(LGuiSlotStatsBlock;LGuiStats;)V
pub fn init(slot: *GuiSlotStatsBlock, gui: *GuiSlotStats.GuiStats) SorterStatsBlock {
    return .{ .field_27298_b = slot, .field_27299_a = gui };
}

pub fn comparator(self: *SorterStatsBlock) GuiSlotStats.Comparator {
    return .{ .ptr = self, .compare = compare };
}

/// java: SorterStatsBlock.func_27297_a(LStatCrafting;LStatCrafting;)I
pub fn func_27297_a(self: *SorterStatsBlock, var1: *StatCrafting, var2: *StatCrafting) i32 {
    const var3 = var1.func_25072_b();
    const var4 = var2.func_25072_b();
    var var5: ?*StatBase = null;
    var var6: ?*StatBase = null;
    const slot = self.field_27298_b;
    switch (slot.base.field_27271_e) {
        2 => {
            var5 = StatList.mineBlockStatArray[@intCast(var3)];
            var6 = StatList.mineBlockStatArray[@intCast(var4)];
        },
        0 => {
            var5 = StatList.field_25158_z[@intCast(var3)];
            var6 = StatList.field_25158_z[@intCast(var4)];
        },
        1 => {
            var5 = StatList.field_25172_A[@intCast(var3)];
            var6 = StatList.field_25172_A[@intCast(var4)];
        },
        else => {},
    }

    if (var5 != null or var6 != null) {
        if (var5 == null) {
            return 1;
        }

        if (var6 == null) {
            return -1;
        }

        const writer = slot.field_27274_a.field_27156_o;
        const var7 = writer.writeStat(var5.?);
        const var8 = writer.writeStat(var6.?);
        if (var7 != var8) {
            return (var7 -% var8) *% slot.base.field_27270_f;
        }
    }

    return var3 -% var4;
}

/// java: SorterStatsBlock.compare(Ljava/lang/Object;Ljava/lang/Object;)I
pub fn compare(ptr: *anyopaque, var1: *StatCrafting, var2: *StatCrafting) i32 {
    const self: *SorterStatsBlock = @ptrCast(@alignCast(ptr));
    return self.func_27297_a(var1, var2);
}
