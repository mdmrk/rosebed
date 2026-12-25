const std = @import("std");

const java = @import("java");

const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Container = @import("../item/Container.zig");
const ItemStack = @import("../item/ItemStack.zig");
const Slot = @import("../item/Slot.zig");
const StringTranslate = @import("../misc/StringTranslate.zig");
const Gui = @import("Gui.zig");
const GuiScreen = @import("GuiScreen.zig");
const Minecraft = @import("Minecraft.zig");
const PlayerController = @import("PlayerController.zig");

const int = java.int;
const oop = java.oop;

const GuiContainer = @This();

pub const Base = GuiScreen;

// TODO(port: GL11)
const GL11 = struct {
    const GL_LIGHTING: i32 = 2896;
    const GL_DEPTH_TEST: i32 = 2929;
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
    fn glTranslatef(_: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
    fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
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
    fn renderItemIntoGUI(_: *RenderItem, _: *Gui.FontRenderer, _: *Minecraft.RenderEngine, _: ?*ItemStack, _: i32, _: i32) void {
        @panic("TODO(port: render-items)");
    }
    fn renderItemOverlayIntoGUI(_: *RenderItem, _: *Gui.FontRenderer, _: *Minecraft.RenderEngine, _: ?*ItemStack, _: i32, _: i32) void {
        @panic("TODO(port: render-items)");
    }
};

/// java: GuiContainer.<clinit>()V
var item_renderer: RenderItem = .{};

// What String.trim strips.
const trim_chars = blk: {
    var chars: [33]u8 = undefined;
    for (&chars, 0..) |*c, i| c.* = i;
    break :blk chars;
};

base: GuiScreen,
x_size: i32 = 176,
y_size: i32 = 166,
inventory_slots: *Container,

/// java: GuiContainer.<init>(LContainer;)V
pub fn init(container: *Container) GuiContainer {
    var base: GuiScreen = .init();
    base.base.kind = .container;
    return .{ .base = base, .inventory_slots = container };
}

pub fn deinit(self: *GuiContainer, gpa: std.mem.Allocator) void {
    self.base.deinit(gpa);
}

/// java: GuiContainer.initGui()V
pub fn initGui(self: *GuiContainer) anyerror!void {
    try oop.super(GuiContainer, "initGui", self, .{});
    self.base.mc.the_player.?.crafting_inventory = self.inventory_slots;
}

/// java: GuiContainer.drawScreen(IIF)V
pub fn drawScreen(self: *GuiContainer, var1: i32, var2: i32, var3: f32) anyerror!void {
    const mc = self.base.mc;
    self.base.drawDefaultBackground();
    const var4 = int.idiv(self.base.width -% self.x_size, 2);
    const var5 = int.idiv(self.base.height -% self.y_size, 2);
    oop.virtual(GuiContainer, "drawGuiContainerBackgroundLayer", self, .{var3});
    GL11.glPushMatrix();
    GL11.glRotatef(120.0, 1.0, 0.0, 0.0);
    RenderHelper.enableStandardItemLighting();
    GL11.glPopMatrix();
    GL11.glPushMatrix();
    GL11.glTranslatef(@floatFromInt(var4), @floatFromInt(var5), 0.0);
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    GL11.glEnable(GL11.GL_RESCALE_NORMAL);
    var var6: ?*Slot = null;

    var var7: usize = 0;
    while (var7 < self.inventory_slots.slots.items.len) : (var7 += 1) {
        const var8 = self.inventory_slots.slots.items[var7];
        self.drawSlotInventory(var8);
        if (self.getIsMouseOverSlot(var8, var1, var2)) {
            var6 = var8;
            GL11.glDisable(GL11.GL_LIGHTING);
            GL11.glDisable(GL11.GL_DEPTH_TEST);
            const var9 = var8.x_display_position;
            const var10 = var8.y_display_position;
            self.base.base.drawGradientRect(var9, var10, var9 +% 16, var10 +% 16, -2130706433, -2130706433);
            GL11.glEnable(GL11.GL_LIGHTING);
            GL11.glEnable(GL11.GL_DEPTH_TEST);
        }
    }

    const var12 = &mc.the_player.?.inventory;
    if (var12.getItemStack() != null) {
        GL11.glTranslatef(0.0, 0.0, 32.0);
        item_renderer.renderItemIntoGUI(self.base.font_renderer, &mc.render_engine, var12.getItemStack(), var1 -% var4 -% 8, var2 -% var5 -% 8);
        item_renderer.renderItemOverlayIntoGUI(self.base.font_renderer, &mc.render_engine, var12.getItemStack(), var1 -% var4 -% 8, var2 -% var5 -% 8);
    }

    GL11.glDisable(GL11.GL_RESCALE_NORMAL);
    RenderHelper.disableStandardItemLighting();
    GL11.glDisable(GL11.GL_LIGHTING);
    GL11.glDisable(GL11.GL_DEPTH_TEST);
    oop.virtual(GuiContainer, "drawGuiContainerForegroundLayer", self, .{});
    if (var12.getItemStack() == null and var6 != null and oop.virtual(Slot, "getHasStack", var6.?, .{})) {
        const name = oop.virtual(Slot, "getStack", var6.?, .{}).?.getItemName() orelse "null";
        const translated = try StringTranslate.getInstance().translateNamedKey(mc.gpa, name);
        const var13 = std.mem.trim(u8, translated, &trim_chars);
        if (var13.len > 0) {
            const var9 = var1 -% var4 +% 12;
            const var10 = var2 -% var5 -% 12;
            const var11 = self.base.font_renderer.getStringWidth(var13);
            self.base.base.drawGradientRect(var9 -% 3, var10 -% 3, var9 +% var11 +% 3, var10 +% 8 +% 3, -1073741824, -1073741824);
            self.base.font_renderer.drawStringWithShadow(var13, var9, var10, -1);
        }
    }

    GL11.glPopMatrix();
    try oop.super(GuiContainer, "drawScreen", self, .{ var1, var2, var3 });
    GL11.glEnable(GL11.GL_LIGHTING);
    GL11.glEnable(GL11.GL_DEPTH_TEST);
}

/// java: GuiContainer.drawGuiContainerForegroundLayer()V
pub fn drawGuiContainerForegroundLayer(_: *GuiContainer) void {}

// Abstract: every screen of a container overrides it.
pub fn drawGuiContainerBackgroundLayer(_: *GuiContainer, _: f32) void {
    unreachable;
}

/// java: GuiContainer.drawSlotInventory(LSlot;)V
fn drawSlotInventory(self: *GuiContainer, var1: *Slot) void {
    const mc = self.base.mc;
    const var2 = var1.x_display_position;
    const var3 = var1.y_display_position;
    const var4 = oop.virtual(Slot, "getStack", var1, .{});
    if (var4 == null) {
        const var5 = oop.virtual(Slot, "getBackgroundIconIndex", var1, .{});
        if (var5 >= 0) {
            GL11.glDisable(GL11.GL_LIGHTING);
            mc.render_engine.bindTexture(mc.render_engine.getTexture("/gui/items.png"));
            self.base.base.drawTexturedModalRect(var2, var3, int.irem(var5, 16) *% 16, int.idiv(var5, 16) *% 16, 16, 16);
            GL11.glEnable(GL11.GL_LIGHTING);
            return;
        }
    }

    item_renderer.renderItemIntoGUI(self.base.font_renderer, &mc.render_engine, var4, var2, var3);
    item_renderer.renderItemOverlayIntoGUI(self.base.font_renderer, &mc.render_engine, var4, var2, var3);
}

/// java: GuiContainer.getSlotAtPosition(II)LSlot;
pub fn getSlotAtPosition(self: *GuiContainer, var1: i32, var2: i32) ?*Slot {
    var var3: usize = 0;
    while (var3 < self.inventory_slots.slots.items.len) : (var3 += 1) {
        const var4 = self.inventory_slots.slots.items[var3];
        if (self.getIsMouseOverSlot(var4, var1, var2)) {
            return var4;
        }
    }

    return null;
}

/// java: GuiContainer.getIsMouseOverSlot(LSlot;II)Z
pub fn getIsMouseOverSlot(self: *const GuiContainer, var1: *const Slot, x: i32, y: i32) bool {
    const var4 = int.idiv(self.base.width -% self.x_size, 2);
    const var5 = int.idiv(self.base.height -% self.y_size, 2);
    const var2 = x -% var4;
    const var3 = y -% var5;
    return var2 >= var1.x_display_position -% 1 and var2 < var1.x_display_position +% 16 +% 1 and var3 >= var1.y_display_position -% 1 and var3 < var1.y_display_position +% 16 +% 1;
}

/// java: GuiContainer.mouseClicked(III)V
pub fn mouseClicked(self: *GuiContainer, var1: i32, var2: i32, var3: i32) anyerror!void {
    try oop.super(GuiContainer, "mouseClicked", self, .{ var1, var2, var3 });
    if (var3 == 0 or var3 == 1) {
        const mc = self.base.mc;
        const var4 = self.getSlotAtPosition(var1, var2);
        const var5 = int.idiv(self.base.width -% self.x_size, 2);
        const var6 = int.idiv(self.base.height -% self.y_size, 2);
        const var7 = var1 < var5 or var2 < var6 or var1 >= var5 +% self.x_size or var2 >= var6 +% self.y_size;
        var var8: i32 = -1;
        if (var4) |slot| {
            var8 = slot.slot_number;
        }

        if (var7) {
            var8 = -999;
        }

        if (var8 != -1) {
            // Keyboard.KEY_LSHIFT, KEY_RSHIFT
            const var9 = var8 != -999 and (Minecraft.lwjgl.isKeyDown(42) or Minecraft.lwjgl.isKeyDown(54));
            _ = oop.virtual(PlayerController, "func_27174_a", mc.player_controller.?, .{ self.inventory_slots.window_id, var8, var3, var9, mc.the_player.? });
        }
    }
}

/// java: GuiContainer.mouseMovedOrUp(III)V
pub fn mouseMovedOrUp(_: *GuiContainer, _: i32, _: i32, _: i32) anyerror!void {}

/// java: GuiContainer.keyTyped(CI)V
pub fn keyTyped(self: *GuiContainer, _: u16, var2: i32) anyerror!void {
    const mc = self.base.mc;
    if (var2 == 1 or var2 == mc.game_settings.key_bind_inventory.key_code) {
        oop.virtual(EntityPlayer, "closeScreen", mc.the_player.?, .{});
    }
}

/// java: GuiContainer.onGuiClosed()V
pub fn onGuiClosed(self: *GuiContainer) anyerror!void {
    const mc = self.base.mc;
    if (mc.the_player != null) {
        oop.virtual(PlayerController, "func_20086_a", mc.player_controller.?, .{ self.inventory_slots.window_id, mc.the_player.? });
    }
}

/// java: GuiContainer.doesGuiPauseGame()Z
pub fn doesGuiPauseGame(_: *GuiContainer) bool {
    return false;
}

/// java: GuiContainer.updateScreen()V
pub fn updateScreen(self: *GuiContainer) anyerror!void {
    try oop.super(GuiContainer, "updateScreen", self, .{});
    const player = self.base.mc.the_player.?;
    const entity = oop.cast(Entity, player);
    if (!oop.virtual(Entity, "isEntityAlive", entity, .{}) or entity.is_dead) {
        oop.virtual(EntityPlayer, "closeScreen", player, .{});
    }
}
