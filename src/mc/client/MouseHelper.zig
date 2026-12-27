const int = @import("java").int;

const Minecraft = @import("Minecraft.zig");

const MouseHelper = @This();

pub const Component = struct {
    width: i32,
    height: i32,
};

field_1117_c: ?*const Component,
delta_x: i32 = 0,
delta_y: i32 = 0,
field_1115_e: i32 = 10,

/// java: MouseHelper.<init>(Ljava/awt/Component;)V
pub fn init(component: ?*const Component) MouseHelper {
    return .{ .field_1117_c = component };
}

/// java: MouseHelper.grabMouseCursor()V
pub fn grabMouseCursor(self: *MouseHelper) void {
    Minecraft.lwjgl.setGrabbed(true);
    self.delta_x = 0;
    self.delta_y = 0;
}

/// java: MouseHelper.ungrabMouseCursor()V
pub fn ungrabMouseCursor(self: *MouseHelper) error{NullPointer}!void {
    const component = self.field_1117_c orelse return error.NullPointer;
    Minecraft.lwjgl.setCursorPosition(int.idiv(component.width, 2), int.idiv(component.height, 2));
    Minecraft.lwjgl.setGrabbed(false);
}

/// java: MouseHelper.mouseXYChange()V
pub fn mouseXYChange(self: *MouseHelper) void {
    self.delta_x = Minecraft.lwjgl.getDX();
    self.delta_y = Minecraft.lwjgl.getDY();
}
