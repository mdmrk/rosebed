const std = @import("std");

const java = @import("java");

const TileEntityFurnace = @import("../block/TileEntityFurnace.zig");
const InventoryPlayer = @import("../entity/InventoryPlayer.zig");
const ContainerFurnace = @import("../item/ContainerFurnace.zig");
const GuiContainer = @import("GuiContainer.zig");

const int = java.int;
const oop = java.oop;

const GuiFurnace = @This();

pub const Base = GuiContainer;

// TODO(port: GL11)
const GL11 = struct {
    fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
};

base: GuiContainer,
furnace_inventory: *TileEntityFurnace,

/// java: GuiFurnace.<init>(LInventoryPlayer;LTileEntityFurnace;)V
pub fn init(gpa: std.mem.Allocator, inventory: *InventoryPlayer, furnace: *TileEntityFurnace) std.mem.Allocator.Error!GuiFurnace {
    const container = try ContainerFurnace.init(gpa, inventory, furnace);
    var base: GuiContainer = .init(&container.base);
    base.base.base.kind = .furnace;
    return .{ .base = base, .furnace_inventory = furnace };
}

// The garbage collector's part.
pub fn deinit(self: *GuiFurnace, gpa: std.mem.Allocator) void {
    const slots = self.base.inventory_slots;
    const container = oop.cast(ContainerFurnace, slots);
    self.base.deinit(gpa);
    slots.deinit();
    gpa.destroy(container);
}

/// java: GuiFurnace.drawGuiContainerForegroundLayer()V
pub fn drawGuiContainerForegroundLayer(self: *GuiFurnace) void {
    const font = self.base.base.font_renderer;
    font.drawString("Furnace", 60, 6, 4210752);
    font.drawString("Inventory", 8, self.base.y_size -% 96 +% 2, 4210752);
}

/// java: GuiFurnace.drawGuiContainerBackgroundLayer(F)V
pub fn drawGuiContainerBackgroundLayer(self: *GuiFurnace, _: f32) void {
    const mc = self.base.base.mc;
    const var2 = mc.render_engine.getTexture("/gui/furnace.png");
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    mc.render_engine.bindTexture(var2);
    const var3 = int.idiv(self.base.base.width -% self.base.x_size, 2);
    const var4 = int.idiv(self.base.base.height -% self.base.y_size, 2);
    self.base.base.base.drawTexturedModalRect(var3, var4, 0, 0, self.base.x_size, self.base.y_size);
    var var5: i32 = undefined;
    if (self.furnace_inventory.isBurning()) {
        var5 = self.furnace_inventory.getBurnTimeRemainingScaled(12);
        self.base.base.base.drawTexturedModalRect(var3 +% 56, var4 +% 36 +% 12 -% var5, 176, 12 -% var5, 14, var5 +% 2);
    }

    var5 = self.furnace_inventory.getCookProgressScaled(24);
    self.base.base.base.drawTexturedModalRect(var3 +% 79, var4 +% 34, 176, 14, var5 +% 1, 16);
}
