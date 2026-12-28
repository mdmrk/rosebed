const std = @import("std");
const builtin = @import("builtin");

const java = @import("java");
const mc = @import("mc");
const sdl3 = @import("sdl3");
const GL11 = mc.GL11;
const Tessellator = mc.Tessellator;

const gamepad = @import("gamepad.zig");
const Window = @import("Window.zig");

pub const phone = builtin.abi.isAndroid() or builtin.os.tag == .ios;
pub const possible = phone or builtin.os.tag == .emscripten;

const button_px = 22.0;
const small_px = 18.0;
const pad_px = 64.0;
const knob_px = 32.0;
const travel_px = (pad_px - knob_px) / 2.0;
const pitch_px = 33.0;
const stagger_px = 17.0;
const gap_px = 4.0;
const margin_px = 11.0;
const hotbar_height = 22.0;
const button_screen_fraction = 0.126;
const dead_zone = 0.3;
const dig_delay_ms = 180;
const drag_slop = 12.0;
const sneak_tap_ms = 250;

const Control = enum {
    move,
    jump,
    sneak,
    attack,
    interact,
    drop,
    debug,
    perspective,
    inventory,
    menu,

    fn strip(control: Control) ?f32 {
        return switch (control) {
            .debug, .perspective, .inventory, .menu => @floatFromInt(@backingInt(control) - @backingInt(Control.debug)),
            else => null,
        };
    }

    fn sprite(control: Control) Rect {
        const at: [2]f32 = switch (control) {
            .move => .{ 0, 0 },
            .jump => .{ 0, 130 },
            .sneak => .{ 22, 86 },
            .attack => .{ 22, 130 },
            .interact => .{ 44, 130 },
            .drop => .{ 66, 130 },
            .menu => .{ 18, 152 },
            .perspective => .{ 36, 152 },
            .inventory => .{ 54, 152 },
            .debug => .{ 72, 152 },
        };
        const size: f32 = if (control == .move) pad_px else if (control.strip() != null) small_px else button_px;
        return .{ .x = at[0], .y = at[1], .w = size, .h = size };
    }

    fn keyCode(control: Control) i32 {
        const settings = Window.minecraft.game_settings;
        return switch (control) {
            .jump => settings.key_bind_jump.key_code,
            .sneak => settings.key_bind_sneak.key_code,
            .drop => settings.key_bind_drop.key_code,
            .inventory => settings.key_bind_inventory.key_code,
            .menu => 1,
            .debug => 61,
            .perspective => 63,
            .move, .attack, .interact => unreachable,
        };
    }
};

const Rect = struct {
    x: f32,
    y: f32,
    w: f32,
    h: f32,

    fn contains(r: Rect, x: f32, y: f32) bool {
        return x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h;
    }
};

const Screen = struct {
    w: f32,
    h: f32,
    factor: f32,

    fn current() Screen {
        const minecraft = Window.minecraft;
        const res: mc.ScaledResolution = .init(minecraft.game_settings, minecraft.display_width, minecraft.display_height);
        return .{ .w = @floatCast(res.field_25121_a), .h = @floatCast(res.field_25120_b), .factor = @floatFromInt(res.scale_factor) };
    }

    fn unit(s: Screen) f32 {
        return @max(1, @round(button_screen_fraction * s.h * s.factor / button_px)) / s.factor;
    }

    fn rect(s: Screen, control: Control) Rect {
        const u = s.unit();
        const size = control.sprite().w * u;
        if (control.strip()) |slot| {
            const span = 4.0 * small_px + 3.0 * gap_px;
            return .{ .x = @floor((s.w - span * u) / 2) + slot * (small_px + gap_px) * u, .y = margin_px * u, .w = size, .h = size };
        }
        const floor = s.h - hotbar_height - margin_px * u;
        const outer = s.w - (margin_px + button_px) * u;
        const inner = outer - (gap_px + button_px) * u;
        const cluster = floor - (2.0 * pitch_px + button_px) * u;
        const at: [2]f32 = switch (control) {
            .move => .{ margin_px * u, floor - size },
            .jump => .{ outer, cluster },
            .sneak => .{ outer, cluster + pitch_px * u },
            .interact => .{ outer, cluster + 2.0 * pitch_px * u },
            .attack => .{ inner, cluster + stagger_px * u },
            .drop => .{ inner, cluster + (stagger_px + pitch_px) * u },
            else => unreachable,
        };
        return .{ .x = at[0], .y = at[1], .w = size, .h = size };
    }

    fn controlAt(s: Screen, x: f32, y: f32) ?Control {
        for (std.enums.values(Control)) |control| if (s.rect(control).contains(x, y)) return control;
        return null;
    }

    fn hotbarAt(s: Screen, x: f32, y: f32) ?i32 {
        const left = @floor(s.w / 2) - 90;
        if (y < s.h - hotbar_height or x < left or x >= left + 180) return null;
        return @intFromFloat((x - left) / 20);
    }
};

const Finger = struct {
    id: u64,
    control: ?Control,
    still_since: u64 = 0,
    travel: f32 = 0,
    digging: bool = false,
    ends_sneak: bool = false,
};

var fingers: [10]?Finger = @splat(null);
var stick: [2]f32 = .{ 0, 0 };
var walking: [4]bool = @splat(false);
var sneak_locked = false;
pub var seen = phone;
var texture: ?i32 = null;

pub fn playing() bool {
    return Window.minecraft.in_game_has_focus;
}

pub fn textArea() [2]f32 {
    const screen: Screen = .current();
    const top: f32, const bottom: f32 = switch (Window.minecraft.current_screen.?.base.kind) {
        .chat, .sleep_mp => .{ screen.h - 14, screen.h },
        .edit_sign => .{ 40, 130 },
        .multiplayer => .{ @floor(screen.h / 4) + 58, @floor(screen.h / 4) + 78 },
        else => .{ 60, 80 },
    };
    return .{ top * screen.factor, bottom * screen.factor };
}

pub fn down(finger: sdl3.events.TouchFinger) void {
    seen = true;
    if (!playing()) return;
    const screen: Screen = .current();
    const x = finger.x * screen.w;
    const y = finger.y * screen.h;
    const control = screen.controlAt(x, y);
    if (control == null) if (screen.hotbarAt(x, y)) |slot| return tap(2 + slot);
    const free = for (&fingers) |*slot| {
        if (slot.* == null) break slot;
    } else return;
    free.* = .{ .id = finger.finger_id.value, .control = control, .still_since = sdl3.timer.getMillisecondsSinceInit() };
    switch (control orelse return) {
        .move => push(screen, x, y),
        .jump => Window.press(Control.jump.keyCode(), true),
        .sneak => {
            free.*.?.ends_sneak = sneak_locked;
            sneak_locked = false;
            Window.press(Control.sneak.keyCode(), true);
        },
        .attack => Window.click(0, true),
        .interact => Window.click(1, true),
        else => |other| tap(other.keyCode()),
    }
}

pub fn motion(finger: sdl3.events.TouchFinger) void {
    const held = if (find(finger)) |slot| &slot.*.? else return;
    const screen: Screen = .current();
    if (held.control) |control| {
        if (control == .move) push(screen, finger.x * screen.w, finger.y * screen.h);
        return;
    }
    const dx = finger.dx * screen.w * screen.factor;
    const dy = finger.dy * screen.h * screen.factor;
    if (dx == 0 and dy == 0) return;
    held.travel += @abs(dx) + @abs(dy);
    held.still_since = sdl3.timer.getMillisecondsSinceInit();
    Window.look(dx, dy);
}

pub fn up(finger: sdl3.events.TouchFinger) void {
    const slot = find(finger) orelse return;
    const held = slot.*.?;
    slot.* = null;
    release(held);
    if (held.control != null or held.digging or held.travel >= drag_slop or !playing()) return;
    const hit = Window.minecraft.object_mouse_over;
    const button: i32 = if (hit != null and hit.?.type_of_hit == .entity) 0 else 1;
    Window.click(button, true);
    Window.click(button, false);
}

pub fn tick() void {
    if (!playing()) {
        for (&fingers) |*slot| if (slot.*) |held| {
            slot.* = null;
            release(held);
        };
        if (sneak_locked) {
            sneak_locked = false;
            Window.press(Control.sneak.keyCode(), false);
        }
        return;
    }
    const now = sdl3.timer.getMillisecondsSinceInit();
    for (&fingers) |*slot| if (slot.*) |*held| {
        if (held.control != null or held.digging or held.travel >= drag_slop or now - held.still_since < dig_delay_ms) continue;
        held.digging = true;
        Window.click(0, true);
    };
}

fn find(finger: sdl3.events.TouchFinger) ?*?Finger {
    for (&fingers) |*slot| if (slot.*) |held| if (held.id == finger.finger_id.value) return slot;
    return null;
}

fn release(held: Finger) void {
    if (held.digging) Window.click(0, false);
    switch (held.control orelse return) {
        .move => walk(.{ 0, 0 }),
        .jump => Window.press(Control.jump.keyCode(), false),
        .sneak => {
            sneak_locked = locksSneak(held, sdl3.timer.getMillisecondsSinceInit());
            if (!sneak_locked) Window.press(Control.sneak.keyCode(), false);
        },
        .attack => Window.click(0, false),
        .interact => Window.click(1, false),
        else => {},
    }
}

fn locksSneak(held: Finger, now: u64) bool {
    return !held.ends_sneak and now - held.still_since < sneak_tap_ms;
}

fn tap(code: i32) void {
    Window.press(code, true);
    Window.press(code, false);
}

fn push(screen: Screen, x: f32, y: f32) void {
    const pad = screen.rect(.move);
    const radius = pad.w / 2;
    const offset: [2]f32 = .{ (x - pad.x - radius) / radius, (y - pad.y - radius) / radius };
    const length = @max(1, @sqrt(offset[0] * offset[0] + offset[1] * offset[1]));
    walk(.{ offset[0] / length, offset[1] / length });
}

fn walk(to: [2]f32) void {
    stick = to;
    const settings = Window.minecraft.game_settings;
    const codes = [_]i32{ settings.key_bind_forward.key_code, settings.key_bind_back.key_code, settings.key_bind_left.key_code, settings.key_bind_right.key_code };
    const wanted = [_]bool{ to[1] <= -dead_zone, to[1] >= dead_zone, to[0] <= -dead_zone, to[0] >= dead_zone };
    for (codes, wanted, &walking) |code, on, *was| if (on != was.*) {
        was.* = on;
        Window.press(code, on);
    };
}

fn isHeld(control: Control) bool {
    if (control == .sneak and sneak_locked) return true;
    for (fingers) |slot| if (slot) |held| {
        if (held.control == control or (control == .attack and held.digging)) return true;
    };
    return false;
}

pub fn draw() void {
    if (!seen or gamepad.active or !playing()) return;
    const minecraft = Window.minecraft;
    const id = texture orelse load() catch return;
    texture = id;
    minecraft.entity_renderer.func_905_b();
    GL11.glDisable(2896);
    GL11.glEnable(3553);
    GL11.glEnable(3042);
    GL11.glBlendFunc(770, 771);
    minecraft.render_engine.bindTexture(id);
    const screen: Screen = .current();
    const tessellator = &Tessellator.instance;
    tessellator.startDrawingQuads();
    for (std.enums.values(Control)) |control| quad(tessellator, screen.rect(control), control.sprite(), control != .move and isHeld(control));
    const u = screen.unit();
    const pad = screen.rect(.move);
    quad(tessellator, .{
        .x = pad.x + (1 + stick[0]) * travel_px * u,
        .y = pad.y + (1 + stick[1]) * travel_px * u,
        .w = knob_px * u,
        .h = knob_px * u,
    }, .{ .x = pad_px, .y = 0, .w = knob_px, .h = knob_px }, isHeld(.move));
    tessellator.draw();
    GL11.glDisable(3042);
}

fn load() !i32 {
    const minecraft = Window.minecraft;
    const image = try java.ImageIO.read(minecraft.gpa, @embedFile("touch_png"));
    defer image.deinit(minecraft.gpa);
    return minecraft.render_engine.allocateAndSetupTexture(image);
}

fn quad(tessellator: *Tessellator, to: Rect, from: Rect, dark: bool) void {
    const s = 1.0 / 256.0;
    tessellator.setColorOpaque_I(if (dark) 0xAAAAAA else 0xFFFFFF);
    tessellator.addVertexWithUV(to.x, to.y + to.h, 0, from.x * s, (from.y + from.h) * s);
    tessellator.addVertexWithUV(to.x + to.w, to.y + to.h, 0, (from.x + from.w) * s, (from.y + from.h) * s);
    tessellator.addVertexWithUV(to.x + to.w, to.y, 0, (from.x + from.w) * s, from.y * s);
    tessellator.addVertexWithUV(to.x, to.y, 0, from.x * s, from.y * s);
}

test "the controls are on the screen, clear of the hotbar, and never overlap" {
    const controls = std.enums.values(Control);
    for ([_]Screen{
        .{ .w = 320, .h = 240, .factor = 4 },
        .{ .w = 600, .h = 340, .factor = 2 },
        .{ .w = 585, .h = 270, .factor = 4 },
    }) |screen| for (controls, 0..) |control, i| {
        const box = screen.rect(control);
        try std.testing.expect(box.x >= 0 and box.y >= 0 and box.x + box.w <= screen.w and box.y + box.h <= screen.h - hotbar_height);
        try std.testing.expectEqual(control, screen.controlAt(box.x + box.w / 2, box.y + box.h / 2).?);
        for (controls[i + 1 ..]) |other| {
            const b = screen.rect(other);
            try std.testing.expect(box.x + box.w <= b.x or b.x + b.w <= box.x or box.y + box.h <= b.y or b.y + b.h <= box.y);
        }
    };
}

test "a tap on sneak keeps it on, and holding it or tapping again ends it" {
    try std.testing.expect(locksSneak(.{ .id = 0, .control = .sneak, .still_since = 1000 }, 1100));
    try std.testing.expect(!locksSneak(.{ .id = 0, .control = .sneak, .still_since = 1000 }, 1000 + sneak_tap_ms));
    try std.testing.expect(!locksSneak(.{ .id = 0, .control = .sneak, .still_since = 1000, .ends_sneak = true }, 1100));
}
