const std = @import("std");
const builtin = @import("builtin");

const gl = @import("gl");
const mc = @import("mc");
const sdl3 = @import("sdl3");
const Minecraft = mc.Minecraft;
const DisplayMode = Minecraft.Lwjgl.DisplayMode;
const Scancode = std.meta.Child(@FieldType(sdl3.events.Keyboard, "scancode"));
const Keycode = sdl3.keycode.Keycode;

const gamepad = @import("gamepad.zig");
const touch = @import("touch.zig");
const web = @import("web.zig");

const KeyEvent = struct { key: i32 = 0, character: u16 = 0, down: bool = false };
const MouseEvent = struct { button: i32 = -1, down: bool = false, wheel: i32 = 0, x: i32 = 0, y: i32 = 0 };

fn Queue(comptime T: type) type {
    return struct {
        items: [256]T = undefined,
        head: usize = 0,
        len: usize = 0,

        fn push(q: *@This(), item: T) void {
            if (q.len == q.items.len) return;
            q.items[(q.head + q.len) % q.items.len] = item;
            q.len += 1;
        }
        fn pop(q: *@This()) ?T {
            if (q.len == 0) return null;
            defer {
                q.head = (q.head + 1) % q.items.len;
                q.len -= 1;
            }
            return q.items[q.head];
        }
        fn last(q: *@This()) ?*T {
            return if (q.len == 0) null else &q.items[(q.head + q.len - 1) % q.items.len];
        }
    };
}

pub var minecraft: *Minecraft = undefined;
var window: ?sdl3.video.Window = null;
var context: ?sdl3.video.gl.Context = null;
var procs: gl.ProcTable = undefined;

var keys: Queue(KeyEvent) = .{};
var key: KeyEvent = .{};
var keys_down: [256]bool = @splat(false);
var repeat = false;
var mouse: Queue(MouseEvent) = .{};
var mouse_event: MouseEvent = .{};
var buttons_down: [8]bool = @splat(false);
var x: f32 = 0;
var y: f32 = 0;
var dx: f32 = 0;
var dy: f32 = 0;
var grabbed = false;
var fullscreen = false;
var close_requested = false;
var clipboard: ?[:0]u8 = null;

pub fn install() void {
    Minecraft.lwjgl = .{
        .enableRepeatEvents = enableRepeatEvents,
        .keyboardNext = keyboardNext,
        .getEventKey = getEventKey,
        .getEventKeyState = getEventKeyState,
        .getEventCharacter = getEventCharacter,
        .isKeyDown = isKeyDown,
        .mouseNext = mouseNext,
        .getEventDWheel = getEventDWheel,
        .getEventX = getEventX,
        .getEventY = getEventY,
        .getEventButton = getEventButton,
        .getEventButtonState = getEventButtonState,
        .isButtonDown = isButtonDown,
        .getMouseX = getMouseX,
        .getMouseY = getMouseY,
        .getDX = getDX,
        .getDY = getDY,
        .setGrabbed = setGrabbed,
        .setCursorPosition = setCursorPosition,
        .getClipboardString = getClipboardString,
        .openURL = openURL,
        .displayCreate = displayCreate,
        .displayDestroy = displayDestroy,
        .displayUpdate = displayUpdate,
        .swapBuffers = swapBuffers,
        .isActive = isActive,
        .isCloseRequested = isCloseRequested,
        .setFullscreen = setFullscreen,
        .getDisplayMode = getDisplayMode,
        .getDesktopDisplayMode = getDisplayMode,
    };
}

fn getProcAddress(name: [*:0]const u8) ?gl.PROC {
    return @ptrCast(@alignCast(sdl3.c.SDL_GL_GetProcAddress(name) orelse return null));
}

fn displayCreate() anyerror!void {
    try sdl3.init(.{ .video = true });
    gamepad.init();
    const version: sdl3.Version = .get();
    std.log.info("SDL {d}.{d}.{d}", .{ version.getMajor(), version.getMinor(), version.getMicro() });
    const sdl_gl = sdl3.video.gl;
    const gles = gl.info.api == .gles;
    sdl_gl.setAttribute(.context_major_version, gl.info.version_major) catch {};
    sdl_gl.setAttribute(.context_minor_version, gl.info.version_minor) catch {};
    sdl_gl.setAttribute(.context_profile_mask, if (gles) @backingInt(sdl_gl.Profile.es) else 0) catch {};
    sdl_gl.setAttribute(.depth_size, 24) catch {};
    sdl_gl.setAttribute(.double_buffer, 1) catch {};
    const canvas = minecraft.mc_canvas.?;
    errdefer displayDestroy();
    const w: sdl3.video.Window = try .init("Rosebed " ++ @import("options").version, @intCast(canvas.width), @intCast(canvas.height), .{
        .open_gl = true,
        .resizable = true,
        .high_pixel_density = true,
        .fullscreen = touch.phone,
        .fill_document = builtin.os.tag == .emscripten,
    });
    window = w;
    context = try .init(w);
    sdl_gl.setSwapInterval(.immediate) catch {};
    if (!procs.init(getProcAddress)) {
        std.log.err("{t} {d}.{d} is not complete", .{ gl.info.api, gl.info.version_major, gl.info.version_minor });
        return error.Lwjgl;
    }
    gl.makeProcTableCurrent(&procs);
    mc.GL11.active = true;
    mc.RenderGlobal.GL11.arb_occlusion = gles or sdl_gl.extensionSupported("GL_ARB_occlusion_query");
    mc.EntityRenderer.GL11.nv_fog_distance = !gles and sdl_gl.extensionSupported("GL_NV_fog_distance");
    if (!touch.possible) sdl3.keyboard.startTextInput(w) catch {};
    resized();
    minecraft.display_width = canvas.width;
    minecraft.display_height = canvas.height;
    std.log.info("OpenGL {s} on {s}", .{ gl.GetString(gl.VERSION) orelse "?", gl.GetString(gl.RENDERER) orelse "?" });
}

fn displayDestroy() void {
    mc.GL11.active = false;
    gl.makeProcTableCurrent(null);
    if (context) |old| old.deinit() catch {};
    context = null;
    if (window) |w| w.deinit();
    window = null;
    if (clipboard) |text| sdl3.free(text);
    clipboard = null;
    sdl3.shutdown();
}

fn resized() void {
    const w, const h = (window orelse return).getSizeInPixels() catch return;
    minecraft.mc_canvas.?.width = @intCast(w);
    minecraft.mc_canvas.?.height = @intCast(h);
}

fn density() f32 {
    return (window orelse return 1).getPixelDensity() catch 1;
}

fn height() f32 {
    return @floatFromInt(minecraft.mc_canvas.?.height);
}

const MemoryCounters = extern struct {
    size: u32 = @sizeOf(MemoryCounters),
    page_faults: u32 = 0,
    peak_working_set: usize = 0,
    working_set: usize = 0,
    quotas: [4]usize = @splat(0),
    pagefile: usize = 0,
    peak_pagefile: usize = 0,
};

extern "kernel32" fn K32GetProcessMemoryInfo(process: std.os.windows.HANDLE, counters: *MemoryCounters, size: u32) callconv(.winapi) std.os.windows.BOOL;

const HeapInfo = extern struct {
    before: [7]usize,
    used: usize,
    after: [2]usize,
};

extern fn mallinfo() HeapInfo;
extern fn emscripten_get_heap_size() usize;
extern fn emscripten_get_heap_max() usize;

fn memory() void {
    const runtime = &mc.GuiIngame.runtime;
    runtime.max_memory = 1024 << 20;
    switch (builtin.os.tag) {
        .linux => {
            var buffer: [128]u8 = undefined;
            const text = std.Io.Dir.cwd().readFile(minecraft.io, "/proc/self/statm", &buffer) catch return;
            var fields = std.mem.tokenizeScalar(u8, text, ' ');
            _ = fields.next();
            const pages = std.fmt.parseInt(i64, fields.next() orelse return, 10) catch return;
            runtime.total_memory = pages * @as(i64, @intCast(std.heap.pageSize()));
        },
        .windows => {
            var counters: MemoryCounters = .{};
            if (K32GetProcessMemoryInfo(std.os.windows.GetCurrentProcess(), &counters, counters.size) == .FALSE) return;
            runtime.total_memory = @intCast(counters.working_set);
        },
        .macos, .ios => {
            var info: std.c.task_vm_info_data_t = undefined;
            var count: std.c.mach_msg_type_number_t = std.c.TASK.VM.INFO_COUNT;
            if (std.c.task_info(std.c.mach_task_self(), std.c.TASK.VM.INFO, @ptrCast(&info), &count) != 0) return;
            runtime.total_memory = @intCast(info.resident_size);
        },
        .emscripten => {
            runtime.max_memory = @intCast(emscripten_get_heap_max());
            runtime.total_memory = @intCast(emscripten_get_heap_size());
            runtime.free_memory = runtime.total_memory - @as(i64, @intCast(mallinfo().used));
        },
        else => {},
    }
}

fn displayUpdate() void {
    if (minecraft.game_settings.show_debug_info) memory();
    if (touch.phone) touch.draw();
    if (!web.active) gamepad.draw();
    swapBuffers();
    pump();
    if (touch.possible) touch.tick();
    gamepad.tick();
    if (web.active and web.lostPointer() and grabbed and !keys_down[1]) {
        press(1, true);
        press(1, false);
    }
}

fn swapBuffers() void {
    if (window) |w| sdl3.video.gl.swapWindow(w) catch {};
}

fn pump() void {
    const c = sdl3.c;
    var raw: c.SDL_Event = undefined;
    while (c.SDL_PollEvent(&raw)) switch (raw.type) {
        c.SDL_EVENT_KEY_DOWN, c.SDL_EVENT_KEY_UP => {
            const code = lwjglKey(std.enums.fromInt(Scancode, raw.key.scancode));
            if (raw.key.repeat and !repeat) continue;
            keys_down[@intCast(code)] = raw.key.down;
            keys.push(.{ .key = code, .down = raw.key.down, .character = if (raw.key.down) controlCharacter(std.enums.fromInt(Keycode, raw.key.key), .fromSdl(raw.key.mod)) else 0 });
        },
        else => handle(.fromSdl(raw)),
    };
}

fn handle(event: sdl3.events.Event) void {
    switch (event) {
        .quit, .window_close_requested => {
            close_requested = true;
            minecraft.shutdown();
        },
        .window_pixel_size_changed => resized(),
        .window_focus_lost => {
            keys_down = @splat(false);
            buttons_down = @splat(false);
        },
        .text_input => |text| typed(text.text),
        .gamepad_added => |device| gamepad.added(device.id),
        .gamepad_removed => |device| gamepad.removed(device.id),
        .gamepad_axis_motion => |motion| gamepad.axis(motion),
        .gamepad_button_down, .gamepad_button_up => |pressed| gamepad.button(pressed),
        .finger_down => |finger| if (touch.possible) {
            gamepad.setActive(false);
            touch.down(finger);
        },
        .finger_motion => |finger| if (touch.possible) touch.motion(finger),
        .finger_up, .finger_canceled => |finger| if (touch.possible) touch.up(finger),
        .mouse_motion => |motion| {
            if (fromFinger(motion.id) and touch.playing()) return;
            if (motion.x_rel != 0 or motion.y_rel != 0) gamepad.setActive(false);
            if (gamepad.active) return;
            const scale = density();
            dx += motion.x_rel * scale;
            dy -= motion.y_rel * scale;
            if (!grabbed) {
                x = motion.x * scale;
                y = height() - 1 - motion.y * scale;
            }
            pushMouse(-1, false, 0);
        },
        .mouse_button_down, .mouse_button_up => |pressed| {
            const button: i32 = switch (pressed.button) {
                .left => 0,
                .right => 1,
                .middle => 2,
                else => |other| @as(i32, @backingInt(other)) - 1,
            };
            if (button < 0 or button >= buttons_down.len) return;
            if (!fromFinger(pressed.id)) touch.seen = touch.phone else if (pressed.down and touch.playing()) return;
            gamepad.setActive(false);
            if (touch.possible and grabbed) capture();
            if (!grabbed) {
                x = pressed.x * density();
                y = height() - 1 - pressed.y * density();
            }
            click(button, pressed.down);
        },
        .mouse_wheel => |wheel| if (wheel.scroll_y != 0) pushMouse(-1, false, @intFromFloat(@round(wheel.scroll_y * 120))),
        else => {},
    }
}

fn fromFinger(id: ?sdl3.mouse.Id) bool {
    return touch.possible and id != null and id.?.value == sdl3.mouse.Id.touch.value;
}

pub fn press(code: i32, down: bool) void {
    keys_down[@intCast(code)] = down;
    keys.push(.{ .key = code, .down = down });
}

pub fn click(button: i32, down: bool) void {
    buttons_down[@intCast(button)] = down;
    pushMouse(button, down, 0);
}

pub fn look(x_rel: f32, y_rel: f32) void {
    dx += x_rel;
    dy -= y_rel;
}

pub fn scroll(notches: i32) void {
    pushMouse(-1, false, notches * 120);
}

pub fn point(x_rel: f32, y_rel: f32) void {
    const canvas = minecraft.mc_canvas.?;
    x = std.math.clamp(x + x_rel, 0, @as(f32, @floatFromInt(canvas.width - 1)));
    y = std.math.clamp(y - y_rel, 0, @as(f32, @floatFromInt(canvas.height - 1)));
    pushMouse(-1, false, 0);
}

pub fn centerCursor() void {
    if (grabbed or x != 0 or y != 0) return;
    x = @floatFromInt(@divTrunc(minecraft.mc_canvas.?.width, 2));
    y = @floatFromInt(@divTrunc(minecraft.mc_canvas.?.height, 2));
}

pub fn cursor() [2]f32 {
    return .{ x / @as(f32, @floatFromInt(minecraft.mc_canvas.?.width)), 1 - (y + 1) / height() };
}

fn pushMouse(button: i32, down: bool, wheel: i32) void {
    mouse.push(.{ .button = button, .down = down, .wheel = wheel, .x = getMouseX(), .y = getMouseY() });
}

// LWJGL gives a key and its character in one event; SDL sends the text right after the key.
fn typed(utf8: []const u8) void {
    const view = std.unicode.Utf8View.init(utf8) catch return;
    var it = view.iterator();
    while (it.nextCodepoint()) |code| {
        const char: u16 = std.math.cast(u16, code) orelse continue;
        if (keys.last()) |last| if (last.down and last.character == 0) {
            last.character = char;
            continue;
        };
        keys.push(.{ .character = char, .down = true });
    }
}

fn controlCharacter(keycode: ?Keycode, mod: sdl3.keycode.KeyModifier) u16 {
    const code = keycode orelse return 0;
    const value = @backingInt(code);
    if (mod.controlDown() and value >= 'a' and value <= 'z') return @intCast(value - 'a' + 1);
    return switch (code) {
        .backspace => 8,
        .tab => 9,
        .return_key, .kp_enter => 13,
        .escape => 27,
        .delete => 127,
        else => 0,
    };
}

fn enableRepeatEvents(on: bool) void {
    repeat = on;
    if (!touch.possible) return;
    const w = window orelse return;
    if (on) {
        const top, const bottom = touch.textArea();
        const scale = 1 / density();
        sdl3.keyboard.setTextInputArea(w, .{
            .x = 0,
            .y = @intFromFloat(top * scale),
            .w = @intFromFloat(@as(f32, @floatFromInt(minecraft.mc_canvas.?.width)) * scale),
            .h = @intFromFloat((bottom - top) * scale),
        }, 0) catch {};
    }
    (if (on) sdl3.keyboard.startTextInput(w) else sdl3.keyboard.stopTextInput(w)) catch {};
}
fn keyboardNext() bool {
    key = keys.pop() orelse return false;
    return true;
}
fn getEventKey() i32 {
    return key.key;
}
fn getEventKeyState() bool {
    return key.down;
}
fn getEventCharacter() u16 {
    return key.character;
}
fn isKeyDown(code: i32) bool {
    return code >= 0 and code < keys_down.len and keys_down[@intCast(code)];
}
fn mouseNext() bool {
    mouse_event = mouse.pop() orelse return false;
    return true;
}
fn getEventDWheel() i32 {
    return mouse_event.wheel;
}
fn getEventX() i32 {
    return mouse_event.x;
}
fn getEventY() i32 {
    return mouse_event.y;
}
fn getEventButton() i32 {
    return mouse_event.button;
}
fn getEventButtonState() bool {
    return mouse_event.down;
}
fn isButtonDown(button: i32) bool {
    return button >= 0 and button < buttons_down.len and buttons_down[@intCast(button)];
}
fn getMouseX() i32 {
    return @intFromFloat(x);
}
fn getMouseY() i32 {
    return @intFromFloat(y);
}
fn whole(value: *f32) i32 {
    const n = @trunc(value.*);
    value.* -= n;
    return @intFromFloat(n);
}
fn getDX() i32 {
    return whole(&dx);
}
fn getDY() i32 {
    return whole(&dy);
}
fn setGrabbed(on: bool) void {
    grabbed = on;
    capture();
    dx = 0;
    dy = 0;
}
fn capture() void {
    const w = window orelse return;
    sdl3.mouse.setWindowRelativeMode(w, grabbed and !(touch.possible and (touch.seen or gamepad.active))) catch {};
}
fn setCursorPosition(new_x: i32, new_y: i32) void {
    x = @floatFromInt(new_x);
    y = @floatFromInt(new_y);
    if (!gamepad.active) sdl3.mouse.warpInWindow(window, x / density(), (height() - 1 - y) / density());
}
fn getClipboardString() ?[]const u8 {
    if (clipboard) |old| sdl3.free(old);
    clipboard = sdl3.clipboard.getText() catch null;
    return clipboard;
}
fn openURL(url: []const u8) void {
    var buffer: [1024]u8 = undefined;
    sdl3.openURL(std.fmt.bufPrintSentinel(&buffer, "{s}", .{url}, 0) catch return) catch {};
}
fn isActive() bool {
    return if (window) |w| w.getFlags().input_focus else false;
}
fn isCloseRequested() bool {
    return close_requested;
}
fn setFullscreen(on: bool) anyerror!void {
    const w = window orelse return error.Lwjgl;
    try w.setFullscreen(on);
    fullscreen = on;
    w.sync() catch {};
    resized();
    if (on) {
        minecraft.display_width = minecraft.mc_canvas.?.width;
        minecraft.display_height = minecraft.mc_canvas.?.height;
    }
}
fn getDisplayMode() DisplayMode {
    const mode = desktopMode() catch return .{ .width = 854, .height = 480 };
    return .{
        .width = @intFromFloat(@as(f32, @floatFromInt(mode.width)) * mode.pixel_density),
        .height = @intFromFloat(@as(f32, @floatFromInt(mode.height)) * mode.pixel_density),
    };
}
fn desktopMode() !sdl3.video.Display.Mode {
    const w = window orelse return error.Lwjgl;
    return (try w.getDisplayForWindow()).getDesktopMode();
}

fn lwjglKey(scancode: ?Scancode) i32 {
    const code = scancode orelse return 0;
    return switch (code) {
        .escape => 1,
        .one, .two, .three, .four, .five, .six, .seven, .eight, .nine, .zero => @intCast(@backingInt(code) - @backingInt(Scancode.one) + 2),
        .minus => 12,
        .equals => 13,
        .backspace => 14,
        .tab => 15,
        .q => 16,
        .w => 17,
        .e => 18,
        .r => 19,
        .t => 20,
        .y => 21,
        .u => 22,
        .i => 23,
        .o => 24,
        .p => 25,
        .left_bracket => 26,
        .right_bracket => 27,
        .return_key => 28,
        .left_ctrl => 29,
        .a => 30,
        .s => 31,
        .d => 32,
        .f => 33,
        .g => 34,
        .h => 35,
        .j => 36,
        .k => 37,
        .l => 38,
        .semicolon => 39,
        .apostrophe => 40,
        .grave => 41,
        .left_shift => 42,
        .backslash => 43,
        .z => 44,
        .x => 45,
        .c => 46,
        .v => 47,
        .b => 48,
        .n => 49,
        .m => 50,
        .comma => 51,
        .period => 52,
        .slash => 53,
        .right_shift => 54,
        .kp_multiply => 55,
        .left_alt => 56,
        .space => 57,
        .caps_lock => 58,
        .func1, .func2, .func3, .func4, .func5, .func6, .func7, .func8, .func9, .func10 => @intCast(@backingInt(code) - @backingInt(Scancode.func1) + 59),
        .num_lock_clear => 69,
        .scroll_lock => 70,
        .kp_7 => 71,
        .kp_8 => 72,
        .kp_9 => 73,
        .kp_minus => 74,
        .kp_4 => 75,
        .kp_5 => 76,
        .kp_6 => 77,
        .kp_plus => 78,
        .kp_1 => 79,
        .kp_2 => 80,
        .kp_3 => 81,
        .kp_0 => 82,
        .kp_period => 83,
        .func11 => 87,
        .func12 => 88,
        .kp_enter => 156,
        .right_ctrl => 157,
        .kp_divide => 181,
        .right_alt => 184,
        .pause => 197,
        .home => 199,
        .up => 200,
        .pageup => 201,
        .left => 203,
        .right => 205,
        .end => 207,
        .down => 208,
        .pagedown => 209,
        .insert => 210,
        .delete => 211,
        .ac_back => if (touch.phone) 1 else 0,
        .left_gui => 219,
        .right_gui => 220,
        else => 0,
    };
}

test "the number row and the function keys keep LWJGL's order" {
    try std.testing.expectEqual(2, lwjglKey(.one));
    try std.testing.expectEqual(11, lwjglKey(.zero));
    try std.testing.expectEqual(59, lwjglKey(.func1));
    try std.testing.expectEqual(68, lwjglKey(.func10));
}

test "a key that zig-sdl3 does not list still arrives" {
    const c = sdl3.c;
    try sdl3.init(.{ .events = true });
    defer sdl3.shutdown();
    var event: c.SDL_Event = .{ .key = .{ .type = c.SDL_EVENT_KEY_DOWN, .scancode = c.SDL_SCANCODE_SEMICOLON, .key = 0xf1, .down = true } };
    try std.testing.expect(c.SDL_PushEvent(&event));
    event.key.scancode = 500;
    try std.testing.expect(c.SDL_PushEvent(&event));
    pump();
    try std.testing.expectEqual(KeyEvent{ .key = 39, .down = true }, keys.pop().?);
    try std.testing.expectEqual(KeyEvent{ .key = 0, .down = true }, keys.pop().?);
}
