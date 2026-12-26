//! LWJGL's Display, Keyboard and Mouse on SDL3, as Minecraft.lwjgl asks for them.

const std = @import("std");

const gl = @import("gl");
const mc = @import("mc");
const c = @import("sdl3").c;
const Minecraft = mc.Minecraft;
const DisplayMode = Minecraft.Lwjgl.DisplayMode;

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
var window: ?*c.SDL_Window = null;
var context: c.SDL_GLContext = null;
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
var clipboard: ?[*:0]u8 = null;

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
        .setTitle = setTitle,
    };
}

fn sdlError(what: []const u8) error{Lwjgl} {
    std.log.err("{s}: {s}", .{ what, c.SDL_GetError() });
    return error.Lwjgl;
}

fn getProcAddress(name: [*:0]const u8) ?gl.PROC {
    return @ptrCast(@alignCast(c.SDL_GL_GetProcAddress(name) orelse return null));
}

fn displayCreate() anyerror!void {
    if (!c.SDL_Init(c.SDL_INIT_VIDEO)) return sdlError("SDL_Init");
    const version = c.SDL_GetVersion();
    std.log.info("SDL {d}.{d}.{d}", .{ @divTrunc(version, 1000000), @mod(@divTrunc(version, 1000), 1000), @mod(version, 1000) });
    // Fixed-function drawing: a compatibility context, or whatever 2.1 gives.
    _ = c.SDL_GL_SetAttribute(c.SDL_GL_CONTEXT_MAJOR_VERSION, 2);
    _ = c.SDL_GL_SetAttribute(c.SDL_GL_CONTEXT_MINOR_VERSION, 1);
    _ = c.SDL_GL_SetAttribute(c.SDL_GL_CONTEXT_PROFILE_MASK, 0);
    _ = c.SDL_GL_SetAttribute(c.SDL_GL_DEPTH_SIZE, 24);
    _ = c.SDL_GL_SetAttribute(c.SDL_GL_DOUBLEBUFFER, 1);
    const canvas = minecraft.mc_canvas.?;
    window = c.SDL_CreateWindow("Minecraft Minecraft Beta 1.7.3", canvas.width, canvas.height, c.SDL_WINDOW_OPENGL | c.SDL_WINDOW_RESIZABLE | c.SDL_WINDOW_HIGH_PIXEL_DENSITY) orelse return sdlError("SDL_CreateWindow");
    errdefer displayDestroy();
    context = c.SDL_GL_CreateContext(window) orelse return sdlError("SDL_GL_CreateContext");
    _ = c.SDL_GL_SetSwapInterval(0);
    if (!procs.init(getProcAddress)) {
        std.log.err("OpenGL 2.1 is not complete", .{});
        return error.Lwjgl;
    }
    gl.makeProcTableCurrent(&procs);
    mc.GL11.active = true;
    mc.RenderGlobal.GL11.arb_occlusion = c.SDL_GL_ExtensionSupported("GL_ARB_occlusion_query");
    mc.EntityRenderer.GL11.nv_fog_distance = c.SDL_GL_ExtensionSupported("GL_NV_fog_distance");
    _ = c.SDL_StartTextInput(window);
    resized();
    minecraft.display_width = canvas.width;
    minecraft.display_height = canvas.height;
    std.log.info("OpenGL {s} on {s}", .{ gl.GetString(gl.VERSION) orelse "?", gl.GetString(gl.RENDERER) orelse "?" });
}

fn displayDestroy() void {
    mc.GL11.active = false;
    gl.makeProcTableCurrent(null);
    if (context != null) _ = c.SDL_GL_DestroyContext(context);
    context = null;
    if (window) |w| c.SDL_DestroyWindow(w);
    window = null;
    if (clipboard) |text| c.SDL_free(text);
    clipboard = null;
    c.SDL_Quit();
}

// The canvas is measured in pixels, and so is the mouse.
fn resized() void {
    var w: c_int = 0;
    var h: c_int = 0;
    if (!c.SDL_GetWindowSizeInPixels(window, &w, &h)) return;
    minecraft.mc_canvas.?.width = w;
    minecraft.mc_canvas.?.height = h;
}

fn density() f32 {
    return c.SDL_GetWindowPixelDensity(window);
}

fn height() f32 {
    return @floatFromInt(minecraft.mc_canvas.?.height);
}

// The memory lines of the debug screen: the launcher gave the JVM 1024 MB.
fn memory() void {
    mc.GuiIngame.runtime.max_memory = 1024 << 20;
    if (@import("builtin").os.tag != .linux) return;
    var buffer: [128]u8 = undefined;
    const text = std.Io.Dir.cwd().readFile(minecraft.io, "/proc/self/statm", &buffer) catch return;
    var fields = std.mem.tokenizeScalar(u8, text, ' ');
    _ = fields.next();
    const pages = std.fmt.parseInt(i64, fields.next() orelse return, 10) catch return;
    mc.GuiIngame.runtime.total_memory = pages * std.heap.pageSize();
}

fn displayUpdate() void {
    if (minecraft.game_settings.show_debug_info) memory();
    swapBuffers();
    pump();
}

fn swapBuffers() void {
    if (window) |w| _ = c.SDL_GL_SwapWindow(w);
}

fn pump() void {
    var event: c.SDL_Event = undefined;
    while (c.SDL_PollEvent(&event)) switch (event.type) {
        c.SDL_EVENT_QUIT, c.SDL_EVENT_WINDOW_CLOSE_REQUESTED => {
            close_requested = true;
            // The window listener of the Java's frame.
            minecraft.shutdown();
        },
        c.SDL_EVENT_WINDOW_PIXEL_SIZE_CHANGED => resized(),
        c.SDL_EVENT_WINDOW_FOCUS_LOST => {
            keys_down = @splat(false);
            buttons_down = @splat(false);
        },
        c.SDL_EVENT_KEY_DOWN, c.SDL_EVENT_KEY_UP => {
            const code = lwjglKey(event.key.scancode);
            if (event.key.repeat and !repeat) continue;
            keys_down[@intCast(code)] = event.key.down;
            keys.push(.{ .key = code, .down = event.key.down, .character = if (event.key.down) controlCharacter(event.key) else 0 });
        },
        c.SDL_EVENT_TEXT_INPUT => typed(std.mem.span(event.text.text)),
        c.SDL_EVENT_MOUSE_MOTION => {
            const scale = density();
            dx += event.motion.xrel * scale;
            dy -= event.motion.yrel * scale;
            if (!grabbed) {
                x = event.motion.x * scale;
                y = height() - 1 - event.motion.y * scale;
            }
            pushMouse(-1, false, 0);
        },
        c.SDL_EVENT_MOUSE_BUTTON_DOWN, c.SDL_EVENT_MOUSE_BUTTON_UP => {
            const button: i32 = switch (event.button.button) {
                c.SDL_BUTTON_LEFT => 0,
                c.SDL_BUTTON_RIGHT => 1,
                c.SDL_BUTTON_MIDDLE => 2,
                else => |other| @as(i32, other) - 1,
            };
            if (button < 0 or button >= buttons_down.len) continue;
            if (!grabbed) {
                x = event.button.x * density();
                y = height() - 1 - event.button.y * density();
            }
            buttons_down[@intCast(button)] = event.button.down;
            pushMouse(button, event.button.down, 0);
        },
        c.SDL_EVENT_MOUSE_WHEEL => if (event.wheel.y != 0) pushMouse(-1, false, @intFromFloat(@round(event.wheel.y * 120))),
        else => {},
    };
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

fn controlCharacter(event: c.SDL_KeyboardEvent) u16 {
    if (event.mod & c.SDL_KMOD_CTRL != 0 and event.key >= 'a' and event.key <= 'z') return @intCast(event.key - 'a' + 1);
    return switch (event.key) {
        c.SDLK_BACKSPACE => 8,
        c.SDLK_TAB => 9,
        c.SDLK_RETURN, c.SDLK_KP_ENTER => 13,
        c.SDLK_ESCAPE => 27,
        c.SDLK_DELETE => 127,
        else => 0,
    };
}

fn enableRepeatEvents(on: bool) void {
    repeat = on;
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
    _ = c.SDL_SetWindowRelativeMouseMode(window, on);
    dx = 0;
    dy = 0;
}
fn setCursorPosition(new_x: i32, new_y: i32) void {
    x = @floatFromInt(new_x);
    y = @floatFromInt(new_y);
    c.SDL_WarpMouseInWindow(window, x / density(), (height() - 1 - y) / density());
}
fn getClipboardString() ?[]const u8 {
    if (clipboard) |old| c.SDL_free(old);
    clipboard = c.SDL_GetClipboardText();
    return std.mem.span(clipboard orelse return null);
}
fn openURL(url: []const u8) void {
    var buffer: [1024]u8 = undefined;
    _ = c.SDL_OpenURL(std.fmt.bufPrintSentinel(&buffer, "{s}", .{url}, 0) catch return);
}
fn isActive() bool {
    return c.SDL_GetWindowFlags(window) & c.SDL_WINDOW_INPUT_FOCUS != 0;
}
fn isCloseRequested() bool {
    return close_requested;
}
fn setFullscreen(on: bool) anyerror!void {
    if (!c.SDL_SetWindowFullscreen(window, on)) return sdlError("SDL_SetWindowFullscreen");
    fullscreen = on;
    _ = c.SDL_SyncWindow(window);
    resized();
    // Java shows the canvas at the size of the mode it set.
    if (on) {
        minecraft.display_width = minecraft.mc_canvas.?.width;
        minecraft.display_height = minecraft.mc_canvas.?.height;
    }
}
fn getDisplayMode() DisplayMode {
    const mode = c.SDL_GetDesktopDisplayMode(c.SDL_GetDisplayForWindow(window)) orelse return .{ .width = 854, .height = 480 };
    return .{
        .width = @intFromFloat(@as(f32, @floatFromInt(mode.*.w)) * mode.*.pixel_density),
        .height = @intFromFloat(@as(f32, @floatFromInt(mode.*.h)) * mode.*.pixel_density),
    };
}
fn setTitle(title: []const u8) void {
    var buffer: [256]u8 = undefined;
    if (window) |w| _ = c.SDL_SetWindowTitle(w, std.fmt.bufPrintSentinel(&buffer, "{s}", .{title}, 0) catch return);
}

// org.lwjgl.input.Keyboard's codes, which are those of the PC's set 1.
fn lwjglKey(scancode: c.SDL_Scancode) i32 {
    return switch (scancode) {
        c.SDL_SCANCODE_ESCAPE => 1,
        c.SDL_SCANCODE_1...c.SDL_SCANCODE_0 => @intCast(scancode - c.SDL_SCANCODE_1 + 2),
        c.SDL_SCANCODE_MINUS => 12,
        c.SDL_SCANCODE_EQUALS => 13,
        c.SDL_SCANCODE_BACKSPACE => 14,
        c.SDL_SCANCODE_TAB => 15,
        c.SDL_SCANCODE_Q => 16,
        c.SDL_SCANCODE_W => 17,
        c.SDL_SCANCODE_E => 18,
        c.SDL_SCANCODE_R => 19,
        c.SDL_SCANCODE_T => 20,
        c.SDL_SCANCODE_Y => 21,
        c.SDL_SCANCODE_U => 22,
        c.SDL_SCANCODE_I => 23,
        c.SDL_SCANCODE_O => 24,
        c.SDL_SCANCODE_P => 25,
        c.SDL_SCANCODE_LEFTBRACKET => 26,
        c.SDL_SCANCODE_RIGHTBRACKET => 27,
        c.SDL_SCANCODE_RETURN => 28,
        c.SDL_SCANCODE_LCTRL => 29,
        c.SDL_SCANCODE_A => 30,
        c.SDL_SCANCODE_S => 31,
        c.SDL_SCANCODE_D => 32,
        c.SDL_SCANCODE_F => 33,
        c.SDL_SCANCODE_G => 34,
        c.SDL_SCANCODE_H => 35,
        c.SDL_SCANCODE_J => 36,
        c.SDL_SCANCODE_K => 37,
        c.SDL_SCANCODE_L => 38,
        c.SDL_SCANCODE_SEMICOLON => 39,
        c.SDL_SCANCODE_APOSTROPHE => 40,
        c.SDL_SCANCODE_GRAVE => 41,
        c.SDL_SCANCODE_LSHIFT => 42,
        c.SDL_SCANCODE_BACKSLASH => 43,
        c.SDL_SCANCODE_Z => 44,
        c.SDL_SCANCODE_X => 45,
        c.SDL_SCANCODE_C => 46,
        c.SDL_SCANCODE_V => 47,
        c.SDL_SCANCODE_B => 48,
        c.SDL_SCANCODE_N => 49,
        c.SDL_SCANCODE_M => 50,
        c.SDL_SCANCODE_COMMA => 51,
        c.SDL_SCANCODE_PERIOD => 52,
        c.SDL_SCANCODE_SLASH => 53,
        c.SDL_SCANCODE_RSHIFT => 54,
        c.SDL_SCANCODE_KP_MULTIPLY => 55,
        c.SDL_SCANCODE_LALT => 56,
        c.SDL_SCANCODE_SPACE => 57,
        c.SDL_SCANCODE_CAPSLOCK => 58,
        c.SDL_SCANCODE_F1...c.SDL_SCANCODE_F10 => @intCast(scancode - c.SDL_SCANCODE_F1 + 59),
        c.SDL_SCANCODE_NUMLOCKCLEAR => 69,
        c.SDL_SCANCODE_SCROLLLOCK => 70,
        c.SDL_SCANCODE_KP_7 => 71,
        c.SDL_SCANCODE_KP_8 => 72,
        c.SDL_SCANCODE_KP_9 => 73,
        c.SDL_SCANCODE_KP_MINUS => 74,
        c.SDL_SCANCODE_KP_4 => 75,
        c.SDL_SCANCODE_KP_5 => 76,
        c.SDL_SCANCODE_KP_6 => 77,
        c.SDL_SCANCODE_KP_PLUS => 78,
        c.SDL_SCANCODE_KP_1 => 79,
        c.SDL_SCANCODE_KP_2 => 80,
        c.SDL_SCANCODE_KP_3 => 81,
        c.SDL_SCANCODE_KP_0 => 82,
        c.SDL_SCANCODE_KP_PERIOD => 83,
        c.SDL_SCANCODE_F11 => 87,
        c.SDL_SCANCODE_F12 => 88,
        c.SDL_SCANCODE_KP_ENTER => 156,
        c.SDL_SCANCODE_RCTRL => 157,
        c.SDL_SCANCODE_KP_DIVIDE => 181,
        c.SDL_SCANCODE_RALT => 184,
        c.SDL_SCANCODE_PAUSE => 197,
        c.SDL_SCANCODE_HOME => 199,
        c.SDL_SCANCODE_UP => 200,
        c.SDL_SCANCODE_PAGEUP => 201,
        c.SDL_SCANCODE_LEFT => 203,
        c.SDL_SCANCODE_RIGHT => 205,
        c.SDL_SCANCODE_END => 207,
        c.SDL_SCANCODE_DOWN => 208,
        c.SDL_SCANCODE_PAGEDOWN => 209,
        c.SDL_SCANCODE_INSERT => 210,
        c.SDL_SCANCODE_DELETE => 211,
        c.SDL_SCANCODE_LGUI => 219,
        c.SDL_SCANCODE_RGUI => 220,
        else => 0,
    };
}

test "the number row and the function keys keep LWJGL's order" {
    try std.testing.expectEqual(2, lwjglKey(c.SDL_SCANCODE_1));
    try std.testing.expectEqual(11, lwjglKey(c.SDL_SCANCODE_0));
    try std.testing.expectEqual(59, lwjglKey(c.SDL_SCANCODE_F1));
    try std.testing.expectEqual(68, lwjglKey(c.SDL_SCANCODE_F10));
}
