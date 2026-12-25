const std = @import("std");

const java = @import("java");

const Minecraft = @import("Minecraft.zig");

const int = java.int;
const oop = java.oop;

const GuiSlot = @This();

// TODO(port: GL11)
pub const GL11 = struct {
    pub const GL_BLEND: i32 = 3042;
    pub const GL_TEXTURE_2D: i32 = 3553;
    pub const GL_ALPHA_TEST: i32 = 3008;
    pub const GL_DEPTH_TEST: i32 = 2929;
    pub const GL_LIGHTING: i32 = 2896;
    pub const GL_FOG: i32 = 2912;
    pub const GL_SRC_ALPHA: i32 = 770;
    pub const GL_ONE_MINUS_SRC_ALPHA: i32 = 771;
    pub const GL_FLAT: i32 = 7424;
    pub const GL_SMOOTH: i32 = 7425;

    pub fn glEnable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    pub fn glDisable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    pub fn glBindTexture(_: i32, _: i32) void {
        @panic("TODO(port: GL11)");
    }
    pub fn glBlendFunc(_: i32, _: i32) void {
        @panic("TODO(port: GL11)");
    }
    pub fn glShadeModel(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    pub fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
};

// TODO(port: Tessellator)
pub const Tessellator = struct {
    pub var instance: Tessellator = .{};

    pub fn startDrawingQuads(_: *Tessellator) void {
        @panic("TODO(port: Tessellator)");
    }
    pub fn setColorOpaque_I(_: *Tessellator, _: i32) void {
        @panic("TODO(port: Tessellator)");
    }
    pub fn setColorRGBA_I(_: *Tessellator, _: i32, _: i32) void {
        @panic("TODO(port: Tessellator)");
    }
    pub fn addVertexWithUV(_: *Tessellator, _: f64, _: f64, _: f64, _: f64, _: f64) void {
        @panic("TODO(port: Tessellator)");
    }
    pub fn draw(_: *Tessellator) void {
        @panic("TODO(port: Tessellator)");
    }
};

// TODO(port: input) org.lwjgl.input.Mouse
pub const Mouse = struct {
    pub fn isButtonDown(_: i32) bool {
        @panic("TODO(port: input)");
    }
};

// TODO(port: client-3)
pub const GuiButton = struct {
    id: i32 = 0,
    enabled: bool = true,
};

pub const Kind = enum {
    stats_general,
    stats_block,
    stats_item,
    texture_pack,
    world,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .stats_general => @import("GuiSlotStatsGeneral.zig"),
            .stats_block => @import("GuiSlotStatsBlock.zig"),
            .stats_item => @import("GuiSlotStatsItem.zig"),
            .texture_pack => @import("GuiTexturePackSlot.zig"),
            .world => @import("GuiWorldSlot.zig"),
        };
    }
};

kind: Kind,
mc: *Minecraft,
width: i32,
height: i32,
top: i32,
bottom: i32,
right: i32,
left: i32,
pos_z: i32,
scroll_up_button_id: i32 = 0,
scroll_down_button_id: i32 = 0,
initial_click_y: f32 = -2.0,
scroll_multiplier: f32 = 0.0,
amount_scrolled: f32 = 0.0,
selected_element: i32 = -1,
last_clicked: i64 = 0,
field_25123_p: bool = true,
field_27262_q: bool = false,
field_27261_r: i32 = 0,

/// java: GuiSlot.<init>(LMinecraft;IIIII)V
pub fn init(kind: Kind, mc: *Minecraft, width: i32, height: i32, top: i32, bottom: i32, pos_z: i32) GuiSlot {
    return .{
        .kind = kind,
        .mc = mc,
        .width = width,
        .height = height,
        .top = top,
        .bottom = bottom,
        .pos_z = pos_z,
        .left = 0,
        .right = width,
    };
}

/// java: GuiSlot.func_27258_a(Z)V
pub fn func_27258_a(self: *GuiSlot, value: bool) void {
    self.field_25123_p = value;
}

/// java: GuiSlot.func_27259_a(ZI)V
pub fn func_27259_a(self: *GuiSlot, value: bool, header: i32) void {
    self.field_27262_q = value;
    self.field_27261_r = header;
    if (!value) {
        self.field_27261_r = 0;
    }
}

/// java: GuiSlot.getSize()I
pub fn getSize(_: *GuiSlot) i32 {
    unreachable;
}

/// java: GuiSlot.elementClicked(IZ)V
pub fn elementClicked(_: *GuiSlot, _: i32, _: bool) anyerror!void {
    unreachable;
}

/// java: GuiSlot.isSelected(I)Z
pub fn isSelected(_: *GuiSlot, _: i32) bool {
    unreachable;
}

/// java: GuiSlot.getContentHeight()I
pub fn getContentHeight(self: *GuiSlot) i32 {
    return oop.virtual(GuiSlot, "getSize", self, .{}) *% self.pos_z +% self.field_27261_r;
}

/// java: GuiSlot.drawBackground()V
pub fn drawBackground(_: *GuiSlot) void {
    unreachable;
}

/// java: GuiSlot.drawSlot(IIIILTessellator;)V
pub fn drawSlot(_: *GuiSlot, _: i32, _: i32, _: i32, _: i32, _: *Tessellator) anyerror!void {
    unreachable;
}

/// java: GuiSlot.func_27260_a(IILTessellator;)V
pub fn func_27260_a(_: *GuiSlot, _: i32, _: i32, _: *Tessellator) void {}

/// java: GuiSlot.func_27255_a(II)V
pub fn func_27255_a(_: *GuiSlot, _: i32, _: i32) void {}

/// java: GuiSlot.func_27257_b(II)V
pub fn func_27257_b(_: *GuiSlot, _: i32, _: i32) anyerror!void {}

/// java: GuiSlot.func_27256_c(II)I
pub fn func_27256_c(self: *GuiSlot, x: i32, y: i32) i32 {
    const var3 = int.idiv(self.width, 2) -% 110;
    const var4 = int.idiv(self.width, 2) +% 110;
    const var5 = y -% self.top -% self.field_27261_r +% int.f2i(self.amount_scrolled) -% 4;
    const var6 = int.idiv(var5, self.pos_z);
    return if (x >= var3 and x <= var4 and var6 >= 0 and var5 >= 0 and var6 < oop.virtual(GuiSlot, "getSize", self, .{})) var6 else -1;
}

/// java: GuiSlot.registerScrollButtons(Ljava/util/List;II)V
pub fn registerScrollButtons(self: *GuiSlot, _: ?*const anyopaque, up: i32, down: i32) void {
    self.scroll_up_button_id = up;
    self.scroll_down_button_id = down;
}

/// java: GuiSlot.bindAmountScrolled()V
fn bindAmountScrolled(self: *GuiSlot) void {
    var var1 = oop.virtual(GuiSlot, "getContentHeight", self, .{}) -% (self.bottom -% self.top -% 4);
    if (var1 < 0) {
        var1 = int.idiv(var1, 2);
    }

    if (self.amount_scrolled < 0.0) {
        self.amount_scrolled = 0.0;
    }

    if (self.amount_scrolled > float(var1)) {
        self.amount_scrolled = float(var1);
    }
}

/// java: GuiSlot.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiSlot, button: *const GuiButton) void {
    if (button.enabled) {
        if (button.id == self.scroll_up_button_id) {
            self.amount_scrolled -= float(int.idiv(self.pos_z *% 2, 3));
            self.initial_click_y = -2.0;
            self.bindAmountScrolled();
        } else if (button.id == self.scroll_down_button_id) {
            self.amount_scrolled += float(int.idiv(self.pos_z *% 2, 3));
            self.initial_click_y = -2.0;
            self.bindAmountScrolled();
        }
    }
}

fn float(v: i32) f32 {
    return @floatFromInt(v);
}

fn double(v: i32) f64 {
    return @floatFromInt(v);
}

fn currentTimeMillis(io: std.Io) i64 {
    return @intCast(@divFloor(std.Io.Clock.now(.real, io).nanoseconds, std.time.ns_per_ms));
}

/// java: GuiSlot.drawScreen(IIF)V
pub fn drawScreen(self: *GuiSlot, io: std.Io, var1: i32, var2: i32, _: f32) !void {
    oop.virtual(GuiSlot, "drawBackground", self, .{});
    const var4 = oop.virtual(GuiSlot, "getSize", self, .{});
    const var5 = int.idiv(self.width, 2) +% 124;
    const var6 = var5 +% 6;
    if (Mouse.isButtonDown(0)) {
        if (self.initial_click_y == -1.0) {
            var var7 = true;
            if (var2 >= self.top and var2 <= self.bottom) {
                const var8 = int.idiv(self.width, 2) -% 110;
                const var9 = int.idiv(self.width, 2) +% 110;
                const var10 = var2 -% self.top -% self.field_27261_r +% int.f2i(self.amount_scrolled) -% 4;
                const var11 = int.idiv(var10, self.pos_z);
                if (var1 >= var8 and var1 <= var9 and var11 >= 0 and var10 >= 0 and var11 < var4) {
                    const var12 = var11 == self.selected_element and currentTimeMillis(io) -% self.last_clicked < 250;
                    try oop.virtual(GuiSlot, "elementClicked", self, .{ var11, var12 });
                    self.selected_element = var11;
                    self.last_clicked = currentTimeMillis(io);
                } else if (var1 >= var8 and var1 <= var9 and var10 < 0) {
                    oop.virtual(GuiSlot, "func_27255_a", self, .{ var1 -% var8, var2 -% self.top +% int.f2i(self.amount_scrolled) -% 4 });
                    var7 = false;
                }

                if (var1 >= var5 and var1 <= var6) {
                    self.scroll_multiplier = -1.0;
                    var var19 = oop.virtual(GuiSlot, "getContentHeight", self, .{}) -% (self.bottom -% self.top -% 4);
                    if (var19 < 1) {
                        var19 = 1;
                    }

                    const span = self.bottom -% self.top;
                    var var13 = int.f2i(float(span *% span) / float(oop.virtual(GuiSlot, "getContentHeight", self, .{})));
                    if (var13 < 32) {
                        var13 = 32;
                    }

                    if (var13 > self.bottom -% self.top -% 8) {
                        var13 = self.bottom -% self.top -% 8;
                    }

                    self.scroll_multiplier /= float(self.bottom -% self.top -% var13) / float(var19);
                } else {
                    self.scroll_multiplier = 1.0;
                }

                if (var7) {
                    self.initial_click_y = float(var2);
                } else {
                    self.initial_click_y = -2.0;
                }
            } else {
                self.initial_click_y = -2.0;
            }
        } else if (self.initial_click_y >= 0.0) {
            self.amount_scrolled -= (float(var2) - self.initial_click_y) * self.scroll_multiplier;
            self.initial_click_y = float(var2);
        }
    } else {
        self.initial_click_y = -1.0;
    }

    self.bindAmountScrolled();
    GL11.glDisable(GL11.GL_LIGHTING);
    GL11.glDisable(GL11.GL_FOG);
    const var16 = &Tessellator.instance;
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, self.mc.render_engine.getTexture("/gui/background.png"));
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    const var17: f32 = 32.0;
    var16.startDrawingQuads();
    var16.setColorOpaque_I(2105376);
    var16.addVertexWithUV(double(self.left), double(self.bottom), 0.0, float(self.left) / var17, float(self.bottom +% int.f2i(self.amount_scrolled)) / var17);
    var16.addVertexWithUV(double(self.right), double(self.bottom), 0.0, float(self.right) / var17, float(self.bottom +% int.f2i(self.amount_scrolled)) / var17);
    var16.addVertexWithUV(double(self.right), double(self.top), 0.0, float(self.right) / var17, float(self.top +% int.f2i(self.amount_scrolled)) / var17);
    var16.addVertexWithUV(double(self.left), double(self.top), 0.0, float(self.left) / var17, float(self.top +% int.f2i(self.amount_scrolled)) / var17);
    var16.draw();
    const var9 = int.idiv(self.width, 2) -% 92 -% 16;
    const var10 = self.top +% 4 -% int.f2i(self.amount_scrolled);
    if (self.field_27262_q) {
        oop.virtual(GuiSlot, "func_27260_a", self, .{ var9, var10, var16 });
    }

    var var11: i32 = 0;
    while (var11 < var4) : (var11 +%= 1) {
        const var19 = var10 +% var11 *% self.pos_z +% self.field_27261_r;
        const var13 = self.pos_z -% 4;
        if (var19 <= self.bottom and var19 +% var13 >= self.top) {
            if (self.field_25123_p and oop.virtual(GuiSlot, "isSelected", self, .{var11})) {
                const var14 = int.idiv(self.width, 2) -% 110;
                const var15 = int.idiv(self.width, 2) +% 110;
                GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
                GL11.glDisable(GL11.GL_TEXTURE_2D);
                var16.startDrawingQuads();
                var16.setColorOpaque_I(8421504);
                var16.addVertexWithUV(double(var14), double(var19 +% var13 +% 2), 0.0, 0.0, 1.0);
                var16.addVertexWithUV(double(var15), double(var19 +% var13 +% 2), 0.0, 1.0, 1.0);
                var16.addVertexWithUV(double(var15), double(var19 -% 2), 0.0, 1.0, 0.0);
                var16.addVertexWithUV(double(var14), double(var19 -% 2), 0.0, 0.0, 0.0);
                var16.setColorOpaque_I(0);
                var16.addVertexWithUV(double(var14 +% 1), double(var19 +% var13 +% 1), 0.0, 0.0, 1.0);
                var16.addVertexWithUV(double(var15 -% 1), double(var19 +% var13 +% 1), 0.0, 1.0, 1.0);
                var16.addVertexWithUV(double(var15 -% 1), double(var19 -% 1), 0.0, 1.0, 0.0);
                var16.addVertexWithUV(double(var14 +% 1), double(var19 -% 1), 0.0, 0.0, 0.0);
                var16.draw();
                GL11.glEnable(GL11.GL_TEXTURE_2D);
            }

            try oop.virtual(GuiSlot, "drawSlot", self, .{ var11, var9, var19, var13, var16 });
        }
    }

    GL11.glDisable(GL11.GL_DEPTH_TEST);
    const var18: i32 = 4;
    self.overlayBackground(0, self.top, 255, 255);
    self.overlayBackground(self.bottom, self.height, 255, 255);
    GL11.glEnable(GL11.GL_BLEND);
    GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
    GL11.glDisable(GL11.GL_ALPHA_TEST);
    GL11.glShadeModel(GL11.GL_SMOOTH);
    GL11.glDisable(GL11.GL_TEXTURE_2D);
    var16.startDrawingQuads();
    var16.setColorRGBA_I(0, 0);
    var16.addVertexWithUV(double(self.left), double(self.top +% var18), 0.0, 0.0, 1.0);
    var16.addVertexWithUV(double(self.right), double(self.top +% var18), 0.0, 1.0, 1.0);
    var16.setColorRGBA_I(0, 255);
    var16.addVertexWithUV(double(self.right), double(self.top), 0.0, 1.0, 0.0);
    var16.addVertexWithUV(double(self.left), double(self.top), 0.0, 0.0, 0.0);
    var16.draw();
    var16.startDrawingQuads();
    var16.setColorRGBA_I(0, 255);
    var16.addVertexWithUV(double(self.left), double(self.bottom), 0.0, 0.0, 1.0);
    var16.addVertexWithUV(double(self.right), double(self.bottom), 0.0, 1.0, 1.0);
    var16.setColorRGBA_I(0, 0);
    var16.addVertexWithUV(double(self.right), double(self.bottom -% var18), 0.0, 1.0, 0.0);
    var16.addVertexWithUV(double(self.left), double(self.bottom -% var18), 0.0, 0.0, 0.0);
    var16.draw();
    const var19 = oop.virtual(GuiSlot, "getContentHeight", self, .{}) -% (self.bottom -% self.top -% 4);
    if (var19 > 0) {
        const span = self.bottom -% self.top;
        var var13 = int.idiv(span *% span, oop.virtual(GuiSlot, "getContentHeight", self, .{}));
        if (var13 < 32) {
            var13 = 32;
        }

        if (var13 > self.bottom -% self.top -% 8) {
            var13 = self.bottom -% self.top -% 8;
        }

        var var14 = int.idiv(int.f2i(self.amount_scrolled) *% (self.bottom -% self.top -% var13), var19) +% self.top;
        if (var14 < self.top) {
            var14 = self.top;
        }

        var16.startDrawingQuads();
        var16.setColorRGBA_I(0, 255);
        var16.addVertexWithUV(double(var5), double(self.bottom), 0.0, 0.0, 1.0);
        var16.addVertexWithUV(double(var6), double(self.bottom), 0.0, 1.0, 1.0);
        var16.addVertexWithUV(double(var6), double(self.top), 0.0, 1.0, 0.0);
        var16.addVertexWithUV(double(var5), double(self.top), 0.0, 0.0, 0.0);
        var16.draw();
        var16.startDrawingQuads();
        var16.setColorRGBA_I(8421504, 255);
        var16.addVertexWithUV(double(var5), double(var14 +% var13), 0.0, 0.0, 1.0);
        var16.addVertexWithUV(double(var6), double(var14 +% var13), 0.0, 1.0, 1.0);
        var16.addVertexWithUV(double(var6), double(var14), 0.0, 1.0, 0.0);
        var16.addVertexWithUV(double(var5), double(var14), 0.0, 0.0, 0.0);
        var16.draw();
        var16.startDrawingQuads();
        var16.setColorRGBA_I(12632256, 255);
        var16.addVertexWithUV(double(var5), double(var14 +% var13 -% 1), 0.0, 0.0, 1.0);
        var16.addVertexWithUV(double(var6 -% 1), double(var14 +% var13 -% 1), 0.0, 1.0, 1.0);
        var16.addVertexWithUV(double(var6 -% 1), double(var14), 0.0, 1.0, 0.0);
        var16.addVertexWithUV(double(var5), double(var14), 0.0, 0.0, 0.0);
        var16.draw();
    }

    try oop.virtual(GuiSlot, "func_27257_b", self, .{ var1, var2 });
    GL11.glEnable(GL11.GL_TEXTURE_2D);
    GL11.glShadeModel(GL11.GL_FLAT);
    GL11.glEnable(GL11.GL_ALPHA_TEST);
    GL11.glDisable(GL11.GL_BLEND);
}

/// java: GuiSlot.overlayBackground(IIII)V
fn overlayBackground(self: *GuiSlot, var1: i32, var2: i32, var3: i32, var4: i32) void {
    const var5 = &Tessellator.instance;
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, self.mc.render_engine.getTexture("/gui/background.png"));
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    const var6: f32 = 32.0;
    var5.startDrawingQuads();
    var5.setColorRGBA_I(4210752, var4);
    var5.addVertexWithUV(0.0, double(var2), 0.0, 0.0, float(var2) / var6);
    var5.addVertexWithUV(double(self.width), double(var2), 0.0, float(self.width) / var6, float(var2) / var6);
    var5.setColorRGBA_I(4210752, var3);
    var5.addVertexWithUV(double(self.width), double(var1), 0.0, float(self.width) / var6, float(var1) / var6);
    var5.addVertexWithUV(0.0, double(var1), 0.0, 0.0, float(var1) / var6);
    var5.draw();
}
