const std = @import("std");

const java = @import("java");

const ContainerChest = @import("../item/ContainerChest.zig");
const IInventory = @import("../item/IInventory.zig");
const GuiContainer = @import("GuiContainer.zig");

const int = java.int;
const oop = java.oop;

const GuiChest = @This();

pub const Base = GuiContainer;

// TODO(port: GL11)
const GL11 = struct {
    fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
};

base: GuiContainer,
upper_chest_inventory: IInventory,
lower_chest_inventory: IInventory,
inventory_rows: i32 = 0,

/// java: GuiChest.<init>(LIInventory;LIInventory;)V
pub fn init(gpa: std.mem.Allocator, upper: IInventory, lower: IInventory) std.mem.Allocator.Error!GuiChest {
    const container = try ContainerChest.init(gpa, upper, lower);
    var base: GuiContainer = .init(&container.base);
    base.base.base.kind = .chest;
    base.base.field_948_f = false;
    const var3: i32 = 222;
    const var4 = var3 - 108;
    const rows = int.idiv(lower.getSizeInventory(), 9);
    base.y_size = var4 +% rows *% 18;
    return .{ .base = base, .upper_chest_inventory = upper, .lower_chest_inventory = lower, .inventory_rows = rows };
}

// The garbage collector's part.
pub fn deinit(self: *GuiChest, gpa: std.mem.Allocator) void {
    const slots = self.base.inventory_slots;
    const container = oop.cast(ContainerChest, slots);
    self.base.deinit(gpa);
    slots.deinit();
    gpa.destroy(container);
}

/// java: GuiChest.drawGuiContainerForegroundLayer()V
pub fn drawGuiContainerForegroundLayer(self: *GuiChest) void {
    const font = self.base.base.font_renderer;
    font.drawString(self.lower_chest_inventory.getInvName(), 8, 6, 4210752);
    font.drawString(self.upper_chest_inventory.getInvName(), 8, self.base.y_size -% 96 +% 2, 4210752);
}

/// java: GuiChest.drawGuiContainerBackgroundLayer(F)V
pub fn drawGuiContainerBackgroundLayer(self: *GuiChest, _: f32) void {
    const mc = self.base.base.mc;
    const var2 = mc.render_engine.getTexture("/gui/container.png");
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    mc.render_engine.bindTexture(var2);
    const var3 = int.idiv(self.base.base.width -% self.base.x_size, 2);
    const var4 = int.idiv(self.base.base.height -% self.base.y_size, 2);
    self.base.base.base.drawTexturedModalRect(var3, var4, 0, 0, self.base.x_size, self.inventory_rows *% 18 +% 17);
    self.base.base.base.drawTexturedModalRect(var3, var4 +% self.inventory_rows *% 18 +% 17, 0, 126, self.base.x_size, 96);
}
