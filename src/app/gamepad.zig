const std = @import("std");
const builtin = @import("builtin");

const mc = @import("mc");
const sdl3 = @import("sdl3");
const GL11 = mc.GL11;
const Tessellator = mc.Tessellator;
const Gamepad = sdl3.gamepad.Gamepad;

const touch = @import("touch.zig");
const Window = @import("Window.zig");

const dead_zone = 0.25;
const trigger_press = 0.5;
const trigger_release = 0.3;
const look_speed = 1000.0;
const cursor_speed = 1.2;

const Action = union(enum) {
    key: i32,
    click: i32,

    fn set(action: Action, down: bool) void {
        switch (action) {
            .key => |code| Window.press(code, down),
            .click => |index| Window.click(index, down),
        }
    }
};

const Input = enum { forward, back, left, right, attack, interact, south, west, east };

pub var active = false;
var current: ?sdl3.joystick.Id = null;
var held: std.EnumArray(Input, ?Action) = .initFill(null);
var in_world = false;
var last_tick: u64 = 0;

pub fn init() void {
    if (builtin.abi.isAndroid()) sdl3.hints.set(.joystick_hidapi, "0") catch {};
    sdl3.init(.{ .gamepad = true }) catch |err| std.log.warn("no gamepads: {t}", .{err});
}

pub fn added(id: sdl3.joystick.Id) void {
    _ = Gamepad.init(id) catch |err| return std.log.warn("could not open the gamepad: {t}", .{err});
    if (current == null) current = id;
}

pub fn removed(id: sdl3.joystick.Id) void {
    if (isCurrent(id)) {
        releaseAll();
        current = null;
        setActive(false);
    }
    if (Gamepad.getFromJoystickId(id)) |pad| pad.deinit() else |_| {}
}

pub fn axis(event: sdl3.events.GamepadAxis) void {
    if (@abs(fraction(event.value)) >= dead_zone) select(event.id);
}

pub fn button(event: sdl3.events.GamepadButton) void {
    if (!event.down) {
        if (isCurrent(event.id)) switch (event.button) {
            .south => hold(.south, null),
            .west => hold(.west, null),
            .east => hold(.east, null),
            else => {},
        };
        return;
    }
    select(event.id);
    setActive(true);
    const settings = Window.minecraft.game_settings;
    if (touch.playing()) switch (event.button) {
        .south => hold(.south, .{ .key = settings.key_bind_jump.key_code }),
        .east => hold(.east, .{ .key = settings.key_bind_sneak.key_code }),
        .west => tap(settings.key_bind_drop.key_code),
        .north => tap(settings.key_bind_inventory.key_code),
        .dpad_up => tap(settings.key_bind_chat.key_code),
        .left_shoulder, .dpad_left => Window.scroll(1),
        .right_shoulder, .dpad_right => Window.scroll(-1),
        .back => tap(63),
        .start => tap(1),
        else => {},
    } else switch (event.button) {
        .south => hold(.south, .{ .click = 0 }),
        .west => hold(.west, .{ .click = 1 }),
        .north => tap(settings.key_bind_inventory.key_code),
        .east, .start => tap(1),
        else => {},
    }
}

pub fn tick() void {
    const now = sdl3.timer.getNanosecondsSinceInit();
    const seconds: f32 = @min(@as(f32, @floatFromInt(now - last_tick)) / std.time.ns_per_s, 0.1);
    last_tick = now;
    const pad = Gamepad.getFromJoystickId(current orelse return) catch return;
    if (in_world != touch.playing()) {
        releaseAll();
        in_world = !in_world;
    }
    const left: [2]f32 = .{ curve(fraction(pad.getAxis(.left_x))), curve(fraction(pad.getAxis(.left_y))) };
    const right: [2]f32 = .{ curve(fraction(pad.getAxis(.right_x))), curve(fraction(pad.getAxis(.right_y))) };
    if (left[0] != 0 or left[1] != 0 or right[0] != 0 or right[1] != 0) setActive(true);
    if (!in_world) {
        const speed = cursor_speed * seconds * @as(f32, @floatFromInt(Window.minecraft.mc_canvas.?.height));
        if (left[0] != 0 or left[1] != 0) Window.point(left[0] * speed, left[1] * speed);
        return;
    }
    const settings = Window.minecraft.game_settings;
    hold(.forward, if (left[1] < 0) .{ .key = settings.key_bind_forward.key_code } else null);
    hold(.back, if (left[1] > 0) .{ .key = settings.key_bind_back.key_code } else null);
    hold(.left, if (left[0] < 0) .{ .key = settings.key_bind_left.key_code } else null);
    hold(.right, if (left[0] > 0) .{ .key = settings.key_bind_right.key_code } else null);
    trigger(.attack, 0, fraction(pad.getAxis(.right_trigger)));
    trigger(.interact, 1, fraction(pad.getAxis(.left_trigger)));
    Window.look(right[0] * look_speed * seconds, right[1] * look_speed * seconds);
}

pub fn draw() void {
    const minecraft = Window.minecraft;
    if (!active or touch.playing() or minecraft.current_screen == null) return;
    const res: mc.ScaledResolution = .init(minecraft.game_settings, minecraft.display_width, minecraft.display_height);
    const at = Window.cursor();
    const x = @floor(at[0] * res.field_25121_a);
    const y = @floor(at[1] * res.field_25120_b);
    minecraft.entity_renderer.func_905_b();
    GL11.glDisable(2896);
    GL11.glDisable(3553);
    GL11.glDisable(3042);
    const tessellator = &Tessellator.instance;
    tessellator.startDrawingQuads();
    for ([_]struct { i32, f64 }{ .{ 0x000000, 1 }, .{ 0xFFFFFF, 0 } }) |layer| {
        const color, const border = layer;
        tessellator.setColorOpaque_I(color);
        box(tessellator, x - 4 - border, y - border, x + 5 + border, y + 1 + border);
        box(tessellator, x - border, y - 4 - border, x + 1 + border, y + 5 + border);
    }
    tessellator.draw();
    GL11.glEnable(3553);
}

pub fn setActive(on: bool) void {
    if (active == on) return;
    active = on;
    if (on) Window.centerCursor();
    if (touch.phone) return;
    (if (on) sdl3.mouse.hide() else sdl3.mouse.show()) catch {};
}

fn box(tessellator: *Tessellator, x0: f64, y0: f64, x1: f64, y1: f64) void {
    tessellator.addVertex(x0, y1, 0);
    tessellator.addVertex(x1, y1, 0);
    tessellator.addVertex(x1, y0, 0);
    tessellator.addVertex(x0, y0, 0);
}

fn isCurrent(id: sdl3.joystick.Id) bool {
    return current != null and current.?.value == id.value;
}

fn select(id: sdl3.joystick.Id) void {
    if (isCurrent(id)) return;
    releaseAll();
    current = id;
}

fn hold(input: Input, action: ?Action) void {
    const slot = held.getPtr(input);
    if ((slot.* == null) == (action == null)) return;
    if (slot.*) |old| old.set(false);
    slot.* = action;
    if (action) |new| new.set(true);
}

fn releaseAll() void {
    for (std.enums.values(Input)) |input| hold(input, null);
}

fn tap(code: i32) void {
    Window.press(code, true);
    Window.press(code, false);
}

fn trigger(input: Input, mouse_button: i32, value: f32) void {
    const pressed = value >= @as(f32, if (held.get(input) == null) trigger_press else trigger_release);
    if (pressed) setActive(true);
    hold(input, if (pressed) .{ .click = mouse_button } else null);
}

fn fraction(value: i16) f32 {
    return @max(-1, @as(f32, @floatFromInt(value)) / 32767.0);
}

fn curve(value: f32) f32 {
    const t = (@abs(value) - dead_zone) / (1.0 - dead_zone);
    return if (t <= 0) 0 else std.math.copysign(t * t, value);
}

test "a stick rests inside its dead zone and reaches both ends" {
    try std.testing.expectEqual(0, curve(fraction(8000)));
    try std.testing.expectEqual(0, curve(fraction(-8000)));
    try std.testing.expectEqual(1, curve(fraction(32767)));
    try std.testing.expectEqual(-1, curve(fraction(-32768)));
}

test "a trigger near the middle does not flicker" {
    defer releaseAll();
    trigger(.attack, 0, 0.45);
    try std.testing.expect(held.get(.attack) == null);
    hold(.attack, .{ .key = 0 });
    trigger(.attack, 0, 0.45);
    try std.testing.expect(held.get(.attack) != null);
    trigger(.attack, 0, 0.2);
    try std.testing.expect(held.get(.attack) == null);
}
