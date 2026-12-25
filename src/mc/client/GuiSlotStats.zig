const std = @import("std");

const java = @import("java");

const Item = @import("../item/Item.zig");
const StringTranslate = @import("../misc/StringTranslate.zig");
const StatCrafting = @import("../stats/StatCrafting.zig");
const StatFileWriter = @import("../stats/StatFileWriter.zig");
const Gui = @import("Gui.zig");
const GuiSlot = @import("GuiSlot.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;
const oop = java.oop;

const GuiSlotStats = @This();

pub const Base = GuiSlot;

// TODO(port: client-7)
pub const GuiStats = struct {
    gpa: std.mem.Allocator,
    mc: *Minecraft,
    width: i32,
    height: i32,
    font_renderer: *Gui.FontRenderer,
    stat_file_writer: *StatFileWriter,
    gui: Gui = .{},

    pub fn drawDefaultBackground(_: *GuiStats) void {
        @panic("TODO(port: client-7)");
    }
    pub fn func_27128_a(_: *GuiStats, _: i32, _: i32, _: i32, _: i32) void {
        @panic("TODO(port: client-7)");
    }
    pub fn func_27148_a(_: *GuiStats, _: i32, _: i32, _: i32) void {
        @panic("TODO(port: client-7)");
    }
    pub fn drawGradientRect(self: *GuiStats, x0: i32, y0: i32, x1: i32, y1: i32, top: i32, bottom: i32) void {
        self.gui.drawGradientRect(x0, y0, x1, y1, top, bottom);
    }
    pub fn drawString(self: *GuiStats, font: *Gui.FontRenderer, text: []const u8, x: i32, y: i32, color: i32) void {
        self.gui.drawString(font, text, x, y, color);
    }
};

/// `java.util.Comparator` over the rows.
pub const Comparator = struct {
    ptr: *anyopaque,
    compare: *const fn (*anyopaque, *StatCrafting, *StatCrafting) i32,

    fn lessThan(self: Comparator, a: *StatCrafting, b: *StatCrafting) bool {
        return self.compare(self.ptr, a, b) < 0;
    }
};

base: GuiSlot,
field_27268_b: i32 = -1,
field_27273_c: std.ArrayList(*StatCrafting) = .empty,
field_27272_d: Comparator = undefined,
field_27271_e: i32 = -1,
field_27270_f: i32 = 0,
field_27269_g: *GuiStats,

/// java: GuiSlotStats.<init>(LGuiStats;)V
pub fn init(kind: GuiSlot.Kind, gui: *GuiStats) GuiSlotStats {
    var self: GuiSlotStats = .{
        .base = .init(kind, gui.mc, gui.width, gui.height, 32, gui.height -% 64, 20),
        .field_27269_g = gui,
    };
    self.field_27268_b = -1;
    self.field_27271_e = -1;
    self.field_27270_f = 0;
    self.base.func_27258_a(false);
    self.base.func_27259_a(true, 20);
    return self;
}

/// java: GuiSlotStats.elementClicked(IZ)V
pub fn elementClicked(_: *GuiSlotStats, _: i32, _: bool) anyerror!void {}

/// java: GuiSlotStats.isSelected(I)Z
pub fn isSelected(_: *GuiSlotStats, _: i32) bool {
    return false;
}

/// java: GuiSlotStats.drawBackground()V
pub fn drawBackground(self: *GuiSlotStats) void {
    self.field_27269_g.drawDefaultBackground();
}

/// java: GuiSlotStats.func_27260_a(IILTessellator;)V
pub fn func_27260_a(self: *GuiSlotStats, var1: i32, var2: i32, _: *GuiSlot.Tessellator) void {
    if (!GuiSlot.Mouse.isButtonDown(0)) {
        self.field_27268_b = -1;
    }

    const gui = self.field_27269_g;
    if (self.field_27268_b == 0) {
        gui.func_27128_a(var1 +% 115 -% 18, var2 +% 1, 0, 0);
    } else {
        gui.func_27128_a(var1 +% 115 -% 18, var2 +% 1, 0, 18);
    }

    if (self.field_27268_b == 1) {
        gui.func_27128_a(var1 +% 165 -% 18, var2 +% 1, 0, 0);
    } else {
        gui.func_27128_a(var1 +% 165 -% 18, var2 +% 1, 0, 18);
    }

    if (self.field_27268_b == 2) {
        gui.func_27128_a(var1 +% 215 -% 18, var2 +% 1, 0, 0);
    } else {
        gui.func_27128_a(var1 +% 215 -% 18, var2 +% 1, 0, 18);
    }

    if (self.field_27271_e != -1) {
        var var4: i32 = 79;
        var var5: i32 = 18;
        if (self.field_27271_e == 1) {
            var4 = 129;
        } else if (self.field_27271_e == 2) {
            var4 = 179;
        }

        if (self.field_27270_f == 1) {
            var5 = 36;
        }

        gui.func_27128_a(var1 +% var4, var2 +% 1, var5, 0);
    }
}

/// java: GuiSlotStats.func_27255_a(II)V
pub fn func_27255_a(self: *GuiSlotStats, var1: i32, _: i32) void {
    self.field_27268_b = -1;
    if (var1 >= 79 and var1 < 115) {
        self.field_27268_b = 0;
    } else if (var1 >= 129 and var1 < 165) {
        self.field_27268_b = 1;
    } else if (var1 >= 179 and var1 < 215) {
        self.field_27268_b = 2;
    }

    if (self.field_27268_b >= 0) {
        self.func_27266_c(self.field_27268_b);
        self.field_27269_g.mc.snd_manager.playSoundFX("random.click", 1.0, 1.0);
    }
}

/// java: GuiSlotStats.getSize()I
pub fn getSize(self: *GuiSlotStats) i32 {
    return @intCast(self.field_27273_c.items.len);
}

/// java: GuiSlotStats.func_27264_b(I)LStatCrafting;
pub fn func_27264_b(self: *GuiSlotStats, index: i32) *StatCrafting {
    return self.field_27273_c.items[@intCast(index)];
}

/// java: GuiSlotStats.func_27263_a(I)Ljava/lang/String;
pub fn func_27263_a(_: *GuiSlotStats, _: i32) []const u8 {
    unreachable;
}

/// java: GuiSlotStats.func_27265_a(LStatCrafting;IIZ)V
pub fn func_27265_a(self: *GuiSlotStats, var1: ?*StatCrafting, var2: i32, var3: i32, var4: bool) !void {
    const gui = self.field_27269_g;
    const color: i32 = if (var4) 16777215 else 9474192;
    if (var1) |stat| {
        const var5 = try stat.base.func_27084_a(gui.gpa, gui.stat_file_writer.writeStat(&stat.base));
        defer gui.gpa.free(var5);
        gui.drawString(gui.font_renderer, var5, var2 -% gui.font_renderer.getStringWidth(var5), var3 +% 5, color);
    } else {
        const var5 = "-";
        gui.drawString(gui.font_renderer, var5, var2 -% gui.font_renderer.getStringWidth(var5), var3 +% 5, color);
    }
}

// String.trim: everything up to and including the space.
fn trim(text: []const u8) []const u8 {
    var start: usize = 0;
    var end = text.len;
    while (start < end and text[start] <= ' ') start += 1;
    while (start < end and text[end - 1] <= ' ') end -= 1;
    return text[start..end];
}

/// java: GuiSlotStats.func_27257_b(II)V
pub fn func_27257_b(self: *GuiSlotStats, var1: i32, var2: i32) anyerror!void {
    if (var2 >= self.base.top and var2 <= self.base.bottom) {
        const var3 = self.base.func_27256_c(var1, var2);
        const gui = self.field_27269_g;
        const var4 = int.idiv(gui.width, 2) -% 92 -% 16;
        if (var3 >= 0) {
            if (var1 < var4 +% 40 or var1 > var4 +% 40 +% 20) {
                return;
            }

            const var9 = self.func_27264_b(var3);
            try self.func_27267_a(var9, var1, var2);
        } else {
            var var5: []const u8 = "";
            if (var1 >= var4 +% 115 -% 18 and var1 <= var4 +% 115) {
                var5 = oop.virtual(GuiSlotStats, "func_27263_a", self, .{0});
            } else if (var1 >= var4 +% 165 -% 18 and var1 <= var4 +% 165) {
                var5 = oop.virtual(GuiSlotStats, "func_27263_a", self, .{1});
            } else {
                if (var1 < var4 +% 215 -% 18 or var1 > var4 +% 215) {
                    return;
                }

                var5 = oop.virtual(GuiSlotStats, "func_27263_a", self, .{2});
            }

            var5 = trim(StringTranslate.getInstance().translateKey(var5));
            if (var5.len > 0) {
                const var6 = var1 +% 12;
                const var7 = var2 -% 12;
                const var8 = gui.font_renderer.getStringWidth(var5);
                gui.drawGradientRect(var6 -% 3, var7 -% 3, var6 +% var8 +% 3, var7 +% 8 +% 3, -1073741824, -1073741824);
                gui.font_renderer.drawStringWithShadow(var5, var6, var7, -1);
            }
        }
    }
}

/// java: GuiSlotStats.func_27267_a(LStatCrafting;II)V
pub fn func_27267_a(self: *GuiSlotStats, var1: ?*StatCrafting, var2: i32, var3: i32) !void {
    if (var1) |stat| {
        const gui = self.field_27269_g;
        const var4 = Item.itemsList[@intCast(stat.func_25072_b())].?;
        const name = oop.virtual(Item, "getItemName", var4, .{}) orelse "null";
        const var5 = trim(try StringTranslate.getInstance().translateNamedKey(gui.gpa, name));
        if (var5.len > 0) {
            const var6 = var2 +% 12;
            const var7 = var3 -% 12;
            const var8 = gui.font_renderer.getStringWidth(var5);
            gui.drawGradientRect(var6 -% 3, var7 -% 3, var6 +% var8 +% 3, var7 +% 8 +% 3, -1073741824, -1073741824);
            gui.font_renderer.drawStringWithShadow(var5, var6, var7, -1);
        }
    }
}

/// java: GuiSlotStats.func_27266_c(I)V
pub fn func_27266_c(self: *GuiSlotStats, column: i32) void {
    if (column != self.field_27271_e) {
        self.field_27271_e = column;
        self.field_27270_f = -1;
    } else if (self.field_27270_f == -1) {
        self.field_27270_f = 1;
    } else {
        self.field_27271_e = -1;
        self.field_27270_f = 0;
    }

    // Stable, as Collections.sort is.
    std.mem.sort(*StatCrafting, self.field_27273_c.items, self.field_27272_d, Comparator.lessThan);
}
