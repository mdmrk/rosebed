const std = @import("std");

const java = @import("java");

const Item = @import("../item/Item.zig");
const StatCollector = @import("../misc/StatCollector.zig");
const StringTranslate = @import("../misc/StringTranslate.zig");
const StatFileWriter = @import("../stats/StatFileWriter.zig");
const Gui = @import("Gui.zig");
const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");
const GuiSlot = @import("GuiSlot.zig");
const GuiSlotStatsBlock = @import("GuiSlotStatsBlock.zig");
const GuiSlotStatsGeneral = @import("GuiSlotStatsGeneral.zig");
const GuiSlotStatsItem = @import("GuiSlotStatsItem.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;
const oop = java.oop;

const GuiStats = @This();

pub const Base = GuiScreen;

// TODO(port: GL11)
const GL11 = struct {
    const GL_RESCALE_NORMAL: i32 = 32826;

    fn glEnable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glDisable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glPushMatrix() void {
        @panic("TODO(port: GL11)");
    }
    fn glPopMatrix() void {
        @panic("TODO(port: GL11)");
    }
    fn glRotatef(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
    fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
};

// TODO(port: Tessellator)
const Tessellator = struct {
    fn startDrawingQuads() void {
        @panic("TODO(port: Tessellator)");
    }
    fn addVertexWithUV(_: f64, _: f64, _: f64, _: f64, _: f64) void {
        @panic("TODO(port: Tessellator)");
    }
    fn draw() void {
        @panic("TODO(port: Tessellator)");
    }
};

// TODO(port: render-1)
const RenderHelper = struct {
    fn disableStandardItemLighting() void {
        @panic("TODO(port: render-1)");
    }
    fn enableStandardItemLighting() void {
        @panic("TODO(port: render-1)");
    }
};

// TODO(port: render-items)
const RenderItem = struct {
    fn drawItemIntoGui(_: *RenderItem, _: *Gui.FontRenderer, _: *Minecraft.RenderEngine, _: i32, _: i32, _: i32, _: i32, _: i32) void {
        @panic("TODO(port: render-items)");
    }
};

/// java: GuiStats.<clinit>()V
var field_27153_j: RenderItem = .{};

base: GuiScreen,
field_27152_a: *GuiScreen,
field_27154_i: []const u8 = "Select world",
field_27151_l: GuiSlotStatsGeneral = undefined,
field_27150_m: ?*GuiSlotStatsItem = null,
field_27157_n: ?*GuiSlotStatsBlock = null,
field_27156_o: *StatFileWriter,
field_27155_p: ?*GuiSlot = null,
buttons: [4]GuiButton = undefined,

/// java: GuiStats.<init>(LGuiScreen;LStatFileWriter;)V
pub fn init(parent: *GuiScreen, writer: *StatFileWriter) GuiStats {
    var base: GuiScreen = .init();
    base.base.kind = .stats;
    return .{ .base = base, .field_27152_a = parent, .field_27156_o = writer };
}

pub fn deinit(self: *GuiStats, gpa: std.mem.Allocator) void {
    self.deinitSlots();
    self.base.deinit(gpa);
}

fn deinitSlots(self: *GuiStats) void {
    if (self.field_27150_m) |slot| slot.deinit();
    if (self.field_27157_n) |slot| slot.deinit();
    self.field_27150_m = null;
    self.field_27157_n = null;
    self.field_27155_p = null;
}

/// java: GuiStats.initGui()V
pub fn initGui(self: *GuiStats) anyerror!void {
    self.field_27154_i = StatCollector.translateToLocal("gui.stats");
    self.deinitSlots();
    self.field_27151_l = .init(self);
    self.field_27151_l.base.registerScrollButtons(null, 1, 1);
    self.field_27150_m = try .init(self);
    self.field_27150_m.?.base.base.registerScrollButtons(null, 1, 1);
    self.field_27157_n = try .init(self);
    self.field_27157_n.?.base.base.registerScrollButtons(null, 1, 1);
    self.field_27155_p = &self.field_27151_l.base;
    try self.func_27130_k();
}

fn add(self: *GuiStats, slot: usize, button: GuiButton) !*GuiButton {
    self.buttons[slot] = button;
    try self.base.control_list.append(self.base.mc.gpa, &self.buttons[slot]);
    return &self.buttons[slot];
}

/// java: GuiStats.func_27130_k()V
pub fn func_27130_k(self: *GuiStats) !void {
    const var1 = StringTranslate.getInstance();
    const center = int.idiv(self.base.width, 2);
    _ = try self.add(0, .initSized(0, center +% 4, self.base.height -% 28, 150, 20, var1.translateKey("gui.done")));
    _ = try self.add(1, .initSized(1, center -% 154, self.base.height -% 52, 100, 20, var1.translateKey("stat.generalButton")));
    const var2 = try self.add(2, .initSized(2, center -% 46, self.base.height -% 52, 100, 20, var1.translateKey("stat.blocksButton")));
    const var3 = try self.add(3, .initSized(3, center +% 62, self.base.height -% 52, 100, 20, var1.translateKey("stat.itemsButton")));
    if (self.field_27157_n.?.base.getSize() == 0) {
        var2.enabled = false;
    }

    if (self.field_27150_m.?.base.getSize() == 0) {
        var3.enabled = false;
    }
}

/// java: GuiStats.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiStats, button: *GuiButton) anyerror!void {
    if (button.enabled) {
        if (button.id == 0) {
            try self.base.mc.displayGuiScreen(self.field_27152_a);
        } else if (button.id == 1) {
            self.field_27155_p = &self.field_27151_l.base;
        } else if (button.id == 3) {
            self.field_27155_p = &self.field_27150_m.?.base.base;
        } else if (button.id == 2) {
            self.field_27155_p = &self.field_27157_n.?.base.base;
        } else {
            self.field_27155_p.?.actionPerformed(button);
        }
    }
}

/// java: GuiStats.drawScreen(IIF)V
pub fn drawScreen(self: *GuiStats, var1: i32, var2: i32, var3: f32) anyerror!void {
    try self.field_27155_p.?.drawScreen(self.base.mc.io, var1, var2, var3);
    self.base.base.drawCenteredString(self.base.font_renderer, self.field_27154_i, int.idiv(self.base.width, 2), 20, 16777215);
    try oop.super(GuiStats, "drawScreen", self, .{ var1, var2, var3 });
}

/// java: GuiStats.func_27138_c(III)V
fn func_27138_c(self: *GuiStats, var1: i32, var2: i32, var3: i32) void {
    self.func_27147_a(var1 +% 1, var2 +% 1);
    GL11.glEnable(GL11.GL_RESCALE_NORMAL);
    GL11.glPushMatrix();
    GL11.glRotatef(180.0, 1.0, 0.0, 0.0);
    RenderHelper.enableStandardItemLighting();
    GL11.glPopMatrix();
    const item = Item.itemsList[@intCast(var3)].?;
    field_27153_j.drawItemIntoGui(self.base.font_renderer, &self.base.mc.render_engine, var3, 0, oop.virtual(Item, "getIconFromDamage", item, .{0}), var1 +% 2, var2 +% 2);
    RenderHelper.disableStandardItemLighting();
    GL11.glDisable(GL11.GL_RESCALE_NORMAL);
}

/// java: GuiStats.func_27147_a(II)V
fn func_27147_a(self: *GuiStats, var1: i32, var2: i32) void {
    self.func_27136_c(var1, var2, 0, 0);
}

fn texel(v: i32) f64 {
    return @as(f32, @floatFromInt(v)) * @as(f32, 0.0078125);
}

fn double(v: i32) f64 {
    return @floatFromInt(v);
}

/// java: GuiStats.func_27136_c(IIII)V
fn func_27136_c(self: *GuiStats, var1: i32, var2: i32, var3: i32, var4: i32) void {
    const engine = &self.base.mc.render_engine;
    const var5 = engine.getTexture("/gui/slot.png");
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    engine.bindTexture(var5);
    const z: f64 = self.base.base.z_level;
    Tessellator.startDrawingQuads();
    Tessellator.addVertexWithUV(double(var1 +% 0), double(var2 +% 18), z, texel(var3 +% 0), texel(var4 +% 18));
    Tessellator.addVertexWithUV(double(var1 +% 18), double(var2 +% 18), z, texel(var3 +% 18), texel(var4 +% 18));
    Tessellator.addVertexWithUV(double(var1 +% 18), double(var2 +% 0), z, texel(var3 +% 18), texel(var4 +% 0));
    Tessellator.addVertexWithUV(double(var1 +% 0), double(var2 +% 0), z, texel(var3 +% 0), texel(var4 +% 0));
    Tessellator.draw();
}

/// java: GuiStats.func_27128_a(LGuiStats;IIII)V
pub fn func_27128_a(self: *GuiStats, var1: i32, var2: i32, var3: i32, var4: i32) void {
    self.func_27136_c(var1, var2, var3, var4);
}

/// java: GuiStats.func_27129_a(LGuiStats;IIIIII)V
pub fn func_27129_a(self: *GuiStats, var1: i32, var2: i32, var3: i32, var4: i32, var5: i32, var6: i32) void {
    self.base.base.drawGradientRect(var1, var2, var3, var4, var5, var6);
}

/// java: GuiStats.func_27135_b(LGuiStats;IIIIII)V
pub fn func_27135_b(self: *GuiStats, var1: i32, var2: i32, var3: i32, var4: i32, var5: i32, var6: i32) void {
    self.base.base.drawGradientRect(var1, var2, var3, var4, var5, var6);
}

/// java: GuiStats.func_27148_a(LGuiStats;III)V
pub fn func_27148_a(self: *GuiStats, var1: i32, var2: i32, var3: i32) void {
    self.func_27138_c(var1, var2, var3);
}
