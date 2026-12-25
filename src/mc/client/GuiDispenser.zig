const std = @import("std");

const java = @import("java");

const TileEntityDispenser = @import("../block/TileEntityDispenser.zig");
const InventoryPlayer = @import("../entity/InventoryPlayer.zig");
const ContainerDispenser = @import("../item/ContainerDispenser.zig");
const IInventory = @import("../item/IInventory.zig");
const GuiContainer = @import("GuiContainer.zig");

const int = java.int;
const oop = java.oop;

const GuiDispenser = @This();

pub const Base = GuiContainer;

// TODO(port: GL11)
const GL11 = struct {
    fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
};

base: GuiContainer,

/// java: GuiDispenser.<init>(LInventoryPlayer;LTileEntityDispenser;)V
pub fn init(gpa: std.mem.Allocator, inventory: *InventoryPlayer, dispenser: *TileEntityDispenser) std.mem.Allocator.Error!GuiDispenser {
    const container = try ContainerDispenser.init(gpa, IInventory.from(InventoryPlayer, inventory), dispenser);
    var base: GuiContainer = .init(&container.base);
    base.base.base.kind = .dispenser;
    return .{ .base = base };
}

// The garbage collector's part.
pub fn deinit(self: *GuiDispenser, gpa: std.mem.Allocator) void {
    const slots = self.base.inventory_slots;
    const container = oop.cast(ContainerDispenser, slots);
    self.base.deinit(gpa);
    slots.deinit();
    gpa.destroy(container);
}

/// java: GuiDispenser.drawGuiContainerForegroundLayer()V
pub fn drawGuiContainerForegroundLayer(self: *GuiDispenser) void {
    const font = self.base.base.font_renderer;
    font.drawString("Dispenser", 60, 6, 4210752);
    font.drawString("Inventory", 8, self.base.y_size -% 96 +% 2, 4210752);
}

/// java: GuiDispenser.drawGuiContainerBackgroundLayer(F)V
pub fn drawGuiContainerBackgroundLayer(self: *GuiDispenser, _: f32) void {
    const mc = self.base.base.mc;
    const var2 = mc.render_engine.getTexture("/gui/trap.png");
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    mc.render_engine.bindTexture(var2);
    const var3 = int.idiv(self.base.base.width -% self.base.x_size, 2);
    const var4 = int.idiv(self.base.base.height -% self.base.y_size, 2);
    self.base.base.base.drawTexturedModalRect(var3, var4, 0, 0, self.base.x_size, self.base.y_size);
}
