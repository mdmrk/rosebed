const int = @import("java").int;

const Minecraft = @import("Minecraft.zig");

const MouseHelper = @This();

// The AWT canvas, as far as the game asks it. The window backend keeps the size up to date.
pub const Component = struct {
    width: i32,
    height: i32,
};

field_1117_c: *const Component,
delta_x: i32 = 0,
delta_y: i32 = 0,
field_1115_e: i32 = 10,

// Java also builds a blank LWJGL cursor that nothing ever installs.
/// java: MouseHelper.<init>(Ljava/awt/Component;)V
pub fn init(component: *const Component) MouseHelper {
    return .{ .field_1117_c = component };
}

/// java: MouseHelper.grabMouseCursor()V
pub fn grabMouseCursor(self: *MouseHelper) void {
    Minecraft.lwjgl.setGrabbed(true);
    self.delta_x = 0;
    self.delta_y = 0;
}

/// java: MouseHelper.ungrabMouseCursor()V
pub fn ungrabMouseCursor(self: *MouseHelper) void {
    Minecraft.lwjgl.setCursorPosition(int.idiv(self.field_1117_c.width, 2), int.idiv(self.field_1117_c.height, 2));
    Minecraft.lwjgl.setGrabbed(false);
}

/// java: MouseHelper.mouseXYChange()V
pub fn mouseXYChange(self: *MouseHelper) void {
    self.delta_x = Minecraft.lwjgl.getDX();
    self.delta_y = Minecraft.lwjgl.getDY();
}
