const std = @import("std");

const java = @import("java");

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const AchievementList = @import("../stats/AchievementList.zig");
const GuiButton = @import("GuiButton.zig");
const GuiContainer = @import("GuiContainer.zig");

const int = java.int;
const oop = java.oop;

const GuiInventory = @This();

pub const Base = GuiContainer;

// TODO(port: GL11)
const GL11 = struct {
    const GL_COLOR_MATERIAL: i32 = 2903;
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
    fn glScalef(_: f32, _: f32, _: f32) void {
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

// TODO(port: render-5)
const RenderManager = struct {
    var player_view_y: f32 = 0;

    fn renderEntityWithPosYaw(_: *EntityPlayer, _: f64, _: f64, _: f64, _: f32, _: f32) void {
        @panic("TODO(port: render-5)");
    }
};

base: GuiContainer,
x_size_lo: f32 = 0,
y_size_lo: f32 = 0,

/// java: GuiInventory.<init>(LEntityPlayer;)V
pub fn init(player: *EntityPlayer) GuiInventory {
    var base: GuiContainer = .init(player.inventory_slots.?);
    base.base.base.kind = .inventory;
    base.base.field_948_f = true;
    oop.virtual(EntityPlayer, "addStat", player, .{ if (AchievementList.openInventory) |a| &a.base else null, 1 });
    return .{ .base = base };
}

// The container is the player's.
pub fn deinit(self: *GuiInventory, gpa: std.mem.Allocator) void {
    self.base.deinit(gpa);
}

/// java: GuiInventory.initGui()V
pub fn initGui(self: *GuiInventory) anyerror!void {
    self.base.base.control_list.clearRetainingCapacity();
}

/// java: GuiInventory.drawGuiContainerForegroundLayer()V
pub fn drawGuiContainerForegroundLayer(self: *GuiInventory) void {
    self.base.base.font_renderer.drawString("Crafting", 86, 16, 4210752);
}

/// java: GuiInventory.drawScreen(IIF)V
pub fn drawScreen(self: *GuiInventory, mouse_x: i32, mouse_y: i32, partial: f32) anyerror!void {
    try oop.super(GuiInventory, "drawScreen", self, .{ mouse_x, mouse_y, partial });
    self.x_size_lo = @floatFromInt(mouse_x);
    self.y_size_lo = @floatFromInt(mouse_y);
}

fn atan(x: f32) f32 {
    return @floatCast(java.StrictMath.atan(@as(f64, x)));
}

/// java: GuiInventory.drawGuiContainerBackgroundLayer(F)V
pub fn drawGuiContainerBackgroundLayer(self: *GuiInventory, _: f32) void {
    const screen = &self.base.base;
    const mc = screen.mc;
    const texture = mc.render_engine.getTexture("/gui/inventory.png");
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    mc.render_engine.bindTexture(texture);
    const left = int.idiv(screen.width -% self.base.x_size, 2);
    const top = int.idiv(screen.height -% self.base.y_size, 2);
    screen.base.drawTexturedModalRect(left, top, 0, 0, self.base.x_size, self.base.y_size);
    GL11.glEnable(GL11.GL_RESCALE_NORMAL);
    GL11.glEnable(GL11.GL_COLOR_MATERIAL);
    GL11.glPushMatrix();
    GL11.glTranslatef(@floatFromInt(left +% 51), @floatFromInt(top +% 75), 50.0);
    const scale: f32 = 30.0;
    GL11.glScalef(-scale, scale, scale);
    GL11.glRotatef(180.0, 0.0, 0.0, 1.0);
    const player = mc.the_player.?;
    const entity = &player.base.base;
    const yaw_offset = player.base.render_yaw_offset;
    const yaw = entity.rotation_yaw;
    const pitch = entity.rotation_pitch;
    const look_x = @as(f32, @floatFromInt(left +% 51)) - self.x_size_lo;
    const look_y = @as(f32, @floatFromInt(top +% 75 -% 50)) - self.y_size_lo;
    GL11.glRotatef(135.0, 0.0, 1.0, 0.0);
    RenderHelper.enableStandardItemLighting();
    GL11.glRotatef(-135.0, 0.0, 1.0, 0.0);
    GL11.glRotatef(-atan(look_y / 40.0) * 20.0, 1.0, 0.0, 0.0);
    player.base.render_yaw_offset = atan(look_x / 40.0) * 20.0;
    entity.rotation_yaw = atan(look_x / 40.0) * 40.0;
    entity.rotation_pitch = -atan(look_y / 40.0) * 20.0;
    entity.entity_brightness = 1.0;
    GL11.glTranslatef(0.0, entity.y_offset, 0.0);
    RenderManager.player_view_y = 180.0;
    RenderManager.renderEntityWithPosYaw(player, 0.0, 0.0, 0.0, 0.0, 1.0);
    entity.entity_brightness = 0.0;
    player.base.render_yaw_offset = yaw_offset;
    entity.rotation_yaw = yaw;
    entity.rotation_pitch = pitch;
    GL11.glPopMatrix();
    RenderHelper.disableStandardItemLighting();
    GL11.glDisable(GL11.GL_RESCALE_NORMAL);
}

/// java: GuiInventory.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiInventory, button: *GuiButton) anyerror!void {
    const mc = self.base.base.mc;
    if (button.id == 0) {
        try mc.displayGuiScreen(mc.newAchievements());
    }

    if (button.id == 1) {
        try mc.displayGuiScreen(mc.newStats(&self.base.base));
    }
}
