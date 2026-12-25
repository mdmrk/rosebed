const std = @import("std");

const java = @import("java");

const InventoryPlayer = @import("../entity/InventoryPlayer.zig");
const Container = @import("../item/Container.zig");
const ContainerWorkbench = @import("../item/ContainerWorkbench.zig");
const World = @import("../world/World.zig");
const GuiContainer = @import("GuiContainer.zig");

const int = java.int;
const oop = java.oop;

const GuiCrafting = @This();

pub const Base = GuiContainer;

// TODO(port: GL11)
const GL11 = struct {
    fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
};

base: GuiContainer,

/// java: GuiCrafting.<init>(LInventoryPlayer;LWorld;III)V
pub fn init(gpa: std.mem.Allocator, inventory: *InventoryPlayer, world: *World, x: i32, y: i32, z: i32) std.mem.Allocator.Error!GuiCrafting {
    const container = try ContainerWorkbench.init(gpa, inventory, world, x, y, z);
    var base: GuiContainer = .init(&container.base);
    base.base.base.kind = .crafting;
    return .{ .base = base };
}

// The garbage collector's part.
pub fn deinit(self: *GuiCrafting, gpa: std.mem.Allocator) void {
    const slots = self.base.inventory_slots;
    const container = oop.cast(ContainerWorkbench, slots);
    self.base.deinit(gpa);
    gpa.free(container.craft_matrix.stack_list);
    gpa.destroy(container.craft_matrix);
    slots.deinit();
    gpa.destroy(container);
}

/// java: GuiCrafting.onGuiClosed()V
pub fn onGuiClosed(self: *GuiCrafting) anyerror!void {
    try oop.super(GuiCrafting, "onGuiClosed", self, .{});
    oop.virtual(Container, "onCraftGuiClosed", self.base.inventory_slots, .{self.base.base.mc.the_player.?});
}

/// java: GuiCrafting.drawGuiContainerForegroundLayer()V
pub fn drawGuiContainerForegroundLayer(self: *GuiCrafting) void {
    const font = self.base.base.font_renderer;
    font.drawString("Crafting", 28, 6, 4210752);
    font.drawString("Inventory", 8, self.base.y_size -% 96 +% 2, 4210752);
}

/// java: GuiCrafting.drawGuiContainerBackgroundLayer(F)V
pub fn drawGuiContainerBackgroundLayer(self: *GuiCrafting, _: f32) void {
    const mc = self.base.base.mc;
    const var2 = mc.render_engine.getTexture("/gui/crafting.png");
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    mc.render_engine.bindTexture(var2);
    const var3 = int.idiv(self.base.base.width -% self.base.x_size, 2);
    const var4 = int.idiv(self.base.base.height -% self.base.y_size, 2);
    self.base.base.base.drawTexturedModalRect(var3, var4, 0, 0, self.base.x_size, self.base.y_size);
}
