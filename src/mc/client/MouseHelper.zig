const int = @import("java").int;

const MouseHelper = @This();

// TODO(port: Minecraft): the AWT canvas, as far as this class asks it.
pub const Component = struct {
    width: i32,
    height: i32,
};

// TODO(port: Minecraft): LWJGL's Mouse, over SDL.
const Mouse = struct {
    fn setGrabbed(_: bool) void {
        @panic("TODO(port: Minecraft)");
    }
    fn setCursorPosition(_: i32, _: i32) void {
        @panic("TODO(port: Minecraft)");
    }
    fn getDX() i32 {
        @panic("TODO(port: Minecraft)");
    }
    fn getDY() i32 {
        @panic("TODO(port: Minecraft)");
    }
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
    Mouse.setGrabbed(true);
    self.delta_x = 0;
    self.delta_y = 0;
}

/// java: MouseHelper.ungrabMouseCursor()V
pub fn ungrabMouseCursor(self: *MouseHelper) void {
    Mouse.setCursorPosition(int.idiv(self.field_1117_c.width, 2), int.idiv(self.field_1117_c.height, 2));
    Mouse.setGrabbed(false);
}

/// java: MouseHelper.mouseXYChange()V
pub fn mouseXYChange(self: *MouseHelper) void {
    self.delta_x = Mouse.getDX();
    self.delta_y = Mouse.getDY();
}
