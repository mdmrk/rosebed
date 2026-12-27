//! Plays a session (a script of keys and clicks) in the whole client, with a window, OpenGL, sound
//! and clock that only take notes, and writes one line per frame. ../oracle/game.sh does the same
//! with the real game, and ../oracle/compare-game.sh compares the two.
//!
//!     play-game <script> <game folder> <trace> [first frame to write out in full] [last]

const std = @import("std");

const gl = @import("gl");
const java = @import("java");
const mc = @import("mc");
const oop = java.oop;

const Entity = mc.Entity;
const GuiContainer = mc.GuiContainer;
const ItemStack = mc.ItemStack;
const MathHelper = mc.MathHelper;
const Minecraft = mc.Minecraft;
const SoundSystem = mc.SoundManager.SoundSystem;

const trace = @import("trace.zig");

const gpa = std.heap.smp_allocator;

var game: *Minecraft = undefined;
var script: []const []const u8 = &.{};
var sounds: []const []const u8 = &.{};
var at: usize = 0;
var frame: i32 = 0;
var left: i32 = 0;
var step: i32 = 0;
var dump_from: i32 = -1;
var dump_to: i32 = -1;
var out: *std.Io.Writer = undefined;

// The clock.
var nanos: i64 = 0;
var real_io: std.Io = undefined;
var epoch_ms: i64 = 1300000000000;

fn now(_: ?*anyopaque, clock: std.Io.Clock) std.Io.Timestamp {
    return .{ .nanoseconds = if (clock == .real) @as(i96, epoch_ms) * std.time.ns_per_ms + nanos else nanos + 1000000000 };
}

// The next sleep is interrupted.
var interrupt = false;

fn sleep(_: ?*anyopaque, timeout: std.Io.Timeout) std.Io.Cancelable!void {
    if (interrupt) {
        interrupt = false;
        return error.Canceled;
    }
    switch (timeout) {
        .duration => |d| nanos += @intCast(d.raw.nanoseconds),
        else => {},
    }
}

// The notes of a frame.
var hash: u64 = 0;
var calls: i32 = 0;
var dump: ?std.ArrayList(u8) = null;

fn mix(v: u32) void {
    hash = (hash ^ v) *% 0x100000001b3;
    hash ^= hash >> 32;
}

fn write(comptime format: []const u8, args: anytype) void {
    if (dump) |*d| d.print(gpa, format, args) catch @panic("OOM");
}

fn note(v: anytype) void {
    switch (@TypeOf(v)) {
        f32 => {
            const bits: u32 = if (std.math.isNan(v)) 0x7fc00000 else @bitCast(v);
            mix(bits);
            write(" {x}", .{bits});
        },
        f64 => {
            const bits: u64 = if (std.math.isNan(v)) 0x7ff8000000000000 else @bitCast(v);
            mix(@truncate(bits));
            mix(@truncate(bits >> 32));
            write(" {x}", .{bits});
        },
        u8 => note(@as(i32, v)),
        bool => note(@as(i32, @intFromBool(v))),
        i32, u32 => {
            mix(@bitCast(v));
            write(" {d}", .{@as(i32, @bitCast(v))});
        },
        []const u8 => {
            for (v) |c| mix(c);
            write(" {s}", .{v});
        },
        else => @compileError(@typeName(@TypeOf(v))),
    }
}

fn call(comptime name: []const u8, args: anytype) void {
    calls += 1;
    mix(comptime name_hash: {
        var h: u32 = 0;
        for (name) |c| h = h *% 31 +% c;
        break :name_hash h;
    });
    write("\n  {s}", .{name});
    inline for (args) |a| note(a);
}

fn raw(v: u32) void {
    mix(v);
    write(" {x}", .{v});
}

fn wordAt(address: usize) u32 {
    return @as(*align(1) const u32, @ptrFromInt(address)).*;
}

fn bytes(data: ?*const anyopaque, count: i32) void {
    const before = hash;
    const p = @intFromPtr(data.?);
    var k: usize = 0;
    while (k + 4 <= count) : (k += 4) mix(wordAt(p + k));
    write(" #{x}", .{hash ^ before});
}

// The matrices, so that the game sees what it would.
const Matrix = [16]f32;
const identity: Matrix = .{ 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 };
var stack: [3][64]Matrix = @splat(@splat(identity));
var top: [3]usize = @splat(0);
var mode: usize = 0;
var compiling = false;

fn mult(b: Matrix) void {
    if (compiling) return;
    const a = stack[mode][top[mode]];
    const r = &stack[mode][top[mode]];
    for (0..4) |c| for (0..4) |w| {
        var sum = a[w] * b[c * 4];
        sum += a[4 + w] * b[c * 4 + 1];
        sum += a[8 + w] * b[c * 4 + 2];
        sum += a[12 + w] * b[c * 4 + 3];
        r[c * 4 + w] = sum;
    };
}

fn scale(x: f32, y: f32, z: f32) void {
    var m = identity;
    m[0] = x;
    m[5] = y;
    m[10] = z;
    mult(m);
}

const cc = gl.APIENTRY;

const Gl = struct {
    var errors: i32 = 0;
    // What the next question gets.
    var next_error: gl.@"enum" = 0;
    var lists: u32 = 1;
    var textures: u32 = 1;
    var queries: u32 = 1;
    // vertex, normal, color, texture
    var on: [4]bool = @splat(false);
    var vertex: usize = 0;
    var normal: usize = 0;
    var color: usize = 0;
    var texture: usize = 0;

    /// The calls that are only noted: OpenGL's name and ours.
    const plain = [_][2][:0]const u8{
        .{ "Enable", "enable" },               .{ "Disable", "disable" },
        .{ "ShadeModel", "shadeModel" },       .{ "ClearDepth", "clearDepth" },
        .{ "ClearColor", "clearColor" },       .{ "Clear", "clear" },
        .{ "DepthFunc", "depthFunc" },         .{ "AlphaFunc", "alphaFunc" },
        .{ "CullFace", "cullFace" },           .{ "Viewport", "viewport" },
        .{ "BindTexture", "bind" },            .{ "BlendFunc", "blendFunc" },
        .{ "DepthMask", "depthMask" },         .{ "ColorMask", "colorMask" },
        .{ "Color3f", "color3" },              .{ "Color4f", "color4" },
        .{ "Normal3f", "normal" },             .{ "LineWidth", "lineWidth" },
        .{ "PolygonOffset", "polygonOffset" }, .{ "ColorMaterial", "colorMaterial" },
        .{ "Fogi", "fogi" },                   .{ "Fogf", "fogf" },
        .{ "TexParameteri", "texParameter" },  .{ "PixelStorei", "pixelStore" },
        .{ "DeleteLists", "deleteLists" },     .{ "CallList", "callList" },
        .{ "BeginQuery", "beginQuery" },       .{ "EndQuery", "endQuery" },
    };

    fn Noted(comptime F: type, comptime name: []const u8) type {
        const p = @typeInfo(F).@"fn".param_types;
        return switch (p.len) {
            1 => struct {
                fn f(a: p[0].?) callconv(cc) void {
                    call(name, .{a});
                }
            },
            2 => struct {
                fn f(a: p[0].?, b: p[1].?) callconv(cc) void {
                    call(name, .{ a, b });
                }
            },
            3 => struct {
                fn f(a: p[0].?, b: p[1].?, c: p[2].?) callconv(cc) void {
                    call(name, .{ a, b, c });
                }
            },
            4 => struct {
                fn f(a: p[0].?, b: p[1].?, c: p[2].?, d: p[3].?) callconv(cc) void {
                    call(name, .{ a, b, c, d });
                }
            },
            else => unreachable,
        };
    }

    fn table() gl.ProcTable {
        var procs: gl.ProcTable = undefined;
        inline for (plain) |names| {
            const F = @typeInfo(@FieldType(gl.ProcTable, names[0])).pointer.child;
            @field(procs, names[0]) = Noted(F, names[1]).f;
        }
        inline for (@typeInfo(Special).@"struct".decl_names) |name| @field(procs, name) = @field(Special, name);
        return procs;
    }

    const Special = struct {
        // The game asks three times while it starts, then before and after each frame.
        pub fn GetError() callconv(cc) gl.@"enum" {
            errors += 1;
            if (errors > 3 and @mod(errors, 2) == 1) endOfFrame();
            defer next_error = 0;
            return next_error;
        }
        pub fn MatrixMode(m: gl.@"enum") callconv(cc) void {
            call("matrixMode", .{m});
            mode = m - 5888;
        }
        pub fn LoadIdentity() callconv(cc) void {
            call("loadIdentity", .{});
            if (!compiling) stack[mode][top[mode]] = identity;
        }
        pub fn PushMatrix() callconv(cc) void {
            call("push", .{});
            if (compiling) return;
            stack[mode][top[mode] + 1] = stack[mode][top[mode]];
            top[mode] += 1;
        }
        pub fn PopMatrix() callconv(cc) void {
            call("pop", .{});
            if (!compiling) top[mode] -= 1;
        }
        pub fn Ortho(l: f64, r: f64, b: f64, t: f64, n: f64, z: f64) callconv(cc) void {
            call("ortho", .{ l, r, b, t, n, z });
            var m = identity;
            m[0] = @floatCast(2 / (r - l));
            m[5] = @floatCast(2 / (t - b));
            m[10] = @floatCast(-2 / (z - n));
            m[12] = @floatCast(-(r + l) / (r - l));
            m[13] = @floatCast(-(t + b) / (t - b));
            m[14] = @floatCast(-(z + n) / (z - n));
            mult(m);
        }
        pub fn Translatef(x: f32, y: f32, z: f32) callconv(cc) void {
            call("translate", .{ x, y, z });
            var m = identity;
            m[12] = x;
            m[13] = y;
            m[14] = z;
            mult(m);
        }
        pub fn Rotatef(angle: f32, ax: f32, ay: f32, az: f32) callconv(cc) void {
            call("rotate", .{ angle, ax, ay, az });
            if (compiling) return;
            const len: f32 = @floatCast(@sqrt(@as(f64, ax * ax + ay * ay + az * az)));
            const x = ax / len;
            const y = ay / len;
            const z = az / len;
            const rad = @as(f64, angle) * (@as(f64, std.math.pi) / 180.0);
            const s: f32 = @floatCast(java.StrictMath.sin(rad));
            const c: f32 = @floatCast(java.StrictMath.cos(rad));
            const o = 1 - c;
            var m = identity;
            m[0] = x * x * o + c;
            m[1] = y * x * o + z * s;
            m[2] = x * z * o - y * s;
            m[4] = x * y * o - z * s;
            m[5] = y * y * o + c;
            m[6] = y * z * o + x * s;
            m[8] = x * z * o + y * s;
            m[9] = y * z * o - x * s;
            m[10] = z * z * o + c;
            mult(m);
        }
        pub fn Scalef(x: f32, y: f32, z: f32) callconv(cc) void {
            call("scale", .{ x, y, z });
            scale(x, y, z);
        }
        pub fn Scaled(x: f64, y: f64, z: f64) callconv(cc) void {
            call("scaled", .{ x, y, z });
            scale(@floatCast(x), @floatCast(y), @floatCast(z));
        }
        pub fn MultMatrixf(m: *const [16]f32) callconv(cc) void {
            call("multMatrix", .{});
            for (m) |v| note(v);
            mult(m.*);
        }
        pub fn Lightfv(l: gl.@"enum", n: gl.@"enum", p: [*]const f32) callconv(cc) void {
            call("light", .{ l, n, p[0], p[1], p[2], p[3] });
        }
        pub fn LightModelfv(n: gl.@"enum", p: [*]const f32) callconv(cc) void {
            call("lightModel", .{ n, p[0], p[1], p[2], p[3] });
        }
        pub fn Fogfv(n: gl.@"enum", p: [*]const f32) callconv(cc) void {
            call("fog", .{ n, p[0], p[1], p[2], p[3] });
        }
        pub fn TexImage2D(t: gl.@"enum", l: i32, in: i32, w: i32, h: i32, b: i32, f: gl.@"enum", k: gl.@"enum", data: ?*const anyopaque) callconv(cc) void {
            call("texImage", .{ t, l, in, w, h, b, f, k });
            bytes(data, w * h * 4);
        }
        pub fn TexSubImage2D(t: gl.@"enum", l: i32, x: i32, y: i32, w: i32, h: i32, f: gl.@"enum", k: gl.@"enum", data: ?*const anyopaque) callconv(cc) void {
            call("texSubImage", .{ t, l, x, y, w, h, f, k });
            bytes(data, w * h * 4);
        }
        pub fn ReadPixels(x: i32, y: i32, w: i32, h: i32, f: gl.@"enum", k: gl.@"enum", data: ?*anyopaque) callconv(cc) void {
            call("readPixels", .{ x, y, w, h, f, k });
            for (@as([*]u8, @ptrCast(data.?))[0..@intCast(w * h * 3)], 0..) |*b, n| b.* = @truncate(n * 7 + (n >> 8));
        }
        pub fn GenTextures(n: i32, names: [*]u32) callconv(cc) void {
            for (names[0..@intCast(n)]) |*name| {
                name.* = textures;
                textures += 1;
            }
        }
        pub fn GenQueries(n: i32, names: [*]u32) callconv(cc) void {
            for (names[0..@intCast(n)]) |*name| {
                name.* = queries;
                queries += 1;
            }
        }
        pub fn DeleteTextures(n: i32, names: [*]const u32) callconv(cc) void {
            call("deleteTextures", .{n});
            for (names[0..@intCast(n)]) |name| note(name);
        }
        pub fn GetFloatv(n: gl.@"enum", p: [*]f32) callconv(cc) void {
            p[0..16].* = stack[n - 2982][top[n - 2982]];
        }
        pub fn GetString(_: gl.@"enum") callconv(cc) ?[*:0]const u8 {
            return "fake";
        }
        pub fn GenLists(n: i32) callconv(cc) u32 {
            defer lists += @intCast(n);
            return lists;
        }
        pub fn NewList(l: u32, m: gl.@"enum") callconv(cc) void {
            call("newList", .{ l, m });
            compiling = true;
        }
        pub fn EndList() callconv(cc) void {
            call("endList", .{});
            compiling = false;
        }
        pub fn CallLists(n: i32, _: gl.@"enum", p: ?*const anyopaque) callconv(cc) void {
            call("callLists", .{});
            if (n > 0) for (@as([*]align(1) const i32, @ptrCast(p.?))[0..@intCast(n)]) |l| note(l);
        }
        pub fn GetQueryObjectuiv(q: u32, what: gl.@"enum", result: ?[*]u32) callconv(cc) void {
            // Ready at once; one chunk in seven is hidden.
            result.?[0] = if (what == 34919) 1 else @intFromBool(q % 7 != 0);
        }
        pub fn EnableClientState(a: gl.@"enum") callconv(cc) void {
            on[array(a)] = true;
        }
        pub fn DisableClientState(a: gl.@"enum") callconv(cc) void {
            on[array(a)] = false;
        }
        pub fn VertexPointer(_: i32, _: gl.@"enum", _: i32, p: usize) callconv(cc) void {
            vertex = p;
        }
        pub fn NormalPointer(_: gl.@"enum", _: i32, p: usize) callconv(cc) void {
            normal = p;
        }
        pub fn ColorPointer(_: i32, _: gl.@"enum", _: i32, p: usize) callconv(cc) void {
            color = p;
        }
        pub fn TexCoordPointer(_: i32, _: gl.@"enum", _: i32, p: usize) callconv(cc) void {
            texture = p;
        }
        pub fn DrawArrays(m: gl.@"enum", first: i32, count: i32) callconv(cc) void {
            call("draw", .{ m, count });
            for (@intCast(first)..@intCast(first + count)) |v| {
                write("\n   ", .{});
                if (on[0]) for (0..3) |k| note(@as(f32, @bitCast(wordAt(vertex + v * 32 + k * 4))));
                if (on[3]) for (0..2) |k| note(@as(f32, @bitCast(wordAt(texture + v * 32 + k * 4))));
                if (on[2]) raw(wordAt(color + v * 32));
                if (on[1]) raw(wordAt(normal + v * 32) & 0xffffff);
            }
        }
    };

    fn array(a: gl.@"enum") usize {
        return switch (a) {
            32884 => 0,
            32885 => 1,
            32886 => 2,
            32888 => 3,
            else => unreachable,
        };
    }
};

// The window and what the player does.
const Input = struct {
    const Key = struct { key: i32 = 0, character: u16 = 0, down: bool = false };
    const Button = struct { button: i32 = -1, down: bool = false, wheel: i32 = 0, x: i32 = 0, y: i32 = 0 };
    var keys: std.ArrayList(Key) = .empty;
    var mice: std.ArrayList(Button) = .empty;
    var key_down: [256]bool = @splat(false);
    var button_down: [8]bool = @splat(false);
    var key: Key = .{};
    var mouse: Button = .{};
    var x: i32 = 0;
    var y: i32 = 0;
    var dx: i32 = 0;
    var dy: i32 = 0;
    var active = true;
    var mode_size: Minecraft.Lwjgl.DisplayMode = .{ .width = 1280, .height = 720 };
    var close_requested = false;
    var no_fullscreen = false;
    var no_controller = false;
    // So many times the window cannot be created.
    var no_display: i32 = 0;

    fn closeRequested() bool {
        return close_requested;
    }
    fn controllers() anyerror!void {
        if (no_controller) return error.Lwjgl;
    }
    // Java looks at how much of the canvas was painted black.
    fn parent(_: *mc.MouseHelper.Component, w: i32, h: i32) void {
        if (Boot.painted) call("parent", .{ w, h });
    }

    fn pushMouse(button: i32, down: bool, wheel: i32) void {
        mice.append(gpa, .{ .button = button, .down = down, .wheel = wheel, .x = x, .y = y }) catch @panic("OOM");
    }

    fn create() anyerror!void {
        if (no_display > 0) {
            no_display -= 1;
            return error.Lwjgl;
        }
        mc.GL11.active = true;
        mc.RenderGlobal.GL11.arb_occlusion = true;
        mc.EntityRenderer.GL11.nv_fog_distance = true;
    }
    // Between the ticks and the drawing.
    fn update() void {
        // The size of a saved world hangs on the compressor, so both sides show the same one.
        if (game.select_world) |screen| for (screen.save_list) |save| {
            save.field_22168_d = 1 << 20;
        };
        call("update", .{});
    }
    fn swap() void {
        call("swap", .{});
    }
    fn isActive() bool {
        return active;
    }
    fn setFullscreen(on: bool) anyerror!void {
        call("fullscreen", .{on});
        if (!no_fullscreen) return;
        no_fullscreen = false;
        return error.Lwjgl;
    }
    fn displayMode() Minecraft.Lwjgl.DisplayMode {
        return mode_size;
    }
    fn repeat(on: bool) void {
        call("repeat", .{on});
    }
    fn nextKey() bool {
        if (keys.items.len == 0) return false;
        key = keys.orderedRemove(0);
        return true;
    }
    fn eventKey() i32 {
        return key.key;
    }
    fn eventCharacter() u16 {
        return key.character;
    }
    fn eventKeyState() bool {
        return key.down;
    }
    fn isKeyDown(k: i32) bool {
        return key_down[@intCast(k)];
    }
    fn nextMouse() bool {
        if (mice.items.len == 0) return false;
        mouse = mice.orderedRemove(0);
        return true;
    }
    fn eventButton() i32 {
        return mouse.button;
    }
    fn eventButtonState() bool {
        return mouse.down;
    }
    fn eventWheel() i32 {
        return mouse.wheel;
    }
    fn eventX() i32 {
        return mouse.x;
    }
    fn eventY() i32 {
        return mouse.y;
    }
    fn isButtonDown(b: i32) bool {
        return button_down[@intCast(b)];
    }
    fn getX() i32 {
        return x;
    }
    fn getY() i32 {
        return y;
    }
    fn getDX() i32 {
        defer dx = 0;
        return dx;
    }
    fn getDY() i32 {
        defer dy = 0;
        return dy;
    }
    fn setGrabbed(on: bool) void {
        call("grab", .{on});
        dx = 0;
        dy = 0;
    }
    fn setCursor(nx: i32, ny: i32) void {
        call("cursor", .{ nx, ny });
        x = nx;
        y = ny;
    }

    const lwjgl: Minecraft.Lwjgl = .{
        .displayCreate = create,
        .displayUpdate = update,
        .swapBuffers = swap,
        .isActive = isActive,
        .isCloseRequested = closeRequested,
        .controllersCreate = controllers,
        .setParent = parent,
        .setFullscreen = setFullscreen,
        .getDisplayMode = displayMode,
        .getDesktopDisplayMode = displayMode,
        .enableRepeatEvents = repeat,
        .keyboardNext = nextKey,
        .getEventKey = eventKey,
        .getEventCharacter = eventCharacter,
        .getEventKeyState = eventKeyState,
        .isKeyDown = isKeyDown,
        .mouseNext = nextMouse,
        .getEventButton = eventButton,
        .getEventButtonState = eventButtonState,
        .getEventDWheel = eventWheel,
        .getEventX = eventX,
        .getEventY = eventY,
        .isButtonDown = isButtonDown,
        .getMouseX = getX,
        .getMouseY = getY,
        .getDX = getDX,
        .getDY = getDY,
        .setGrabbed = setGrabbed,
        .setCursorPosition = setCursor,
    };
};

const Sound = struct {
    // A sound plays until something stops it or 40 more have started.
    var going: std.StringHashMapUnmanaged(i32) = .empty;
    var started: i32 = 0;

    var broken = false; // it cannot be made

    fn create() anyerror!SoundSystem {
        if (broken) return error.NoSound;
        return .{ .ptr = undefined, .vtable = &.{
            .backgroundMusic = music,
            .newSource = newSource,
            .newStreamingSource = newStream,
            .play = play,
            .stop = stop,
            .playing = playing,
            .setVolume = volume,
            .setPitch = pitch,
            .setListenerPosition = listener,
            .setListenerOrientation = look,
            .cleanup = cleanup,
        } };
    }
    fn music(_: *anyopaque, name: []const u8, _: []const u8, id: []const u8, loop: bool) void {
        call("music", .{ name, id, loop });
    }
    fn source(comptime kind: []const u8, s: SoundSystem.Source) void {
        call(kind, .{ s.priority, s.name, s.identifier, s.to_loop, s.x, s.y, s.z, s.att_model, s.dist_or_roll });
    }
    fn newSource(_: *anyopaque, s: SoundSystem.Source) void {
        source("source", s);
    }
    fn newStream(_: *anyopaque, s: SoundSystem.Source) void {
        source("stream", s);
    }
    fn play(_: *anyopaque, name: []const u8) void {
        call("play", .{name});
        started += 1;
        const entry = going.getOrPut(gpa, name) catch @panic("OOM");
        if (!entry.found_existing) entry.key_ptr.* = gpa.dupe(u8, name) catch @panic("OOM");
        entry.value_ptr.* = started;
    }
    fn stop(_: *anyopaque, name: []const u8) void {
        call("stop", .{name});
        _ = going.remove(name);
    }
    fn playing(_: *anyopaque, name: []const u8) bool {
        return if (going.get(name)) |when| started - when < 40 else false;
    }
    fn volume(_: *anyopaque, name: []const u8, v: f32) void {
        call("volume", .{ name, v });
    }
    fn pitch(_: *anyopaque, name: []const u8, v: f32) void {
        call("pitch", .{ name, v });
    }
    fn listener(_: *anyopaque, x: f32, y: f32, z: f32) void {
        call("listener", .{ x, y, z });
    }
    fn look(_: *anyopaque, a: f32, b: f32, c: f32, d: f32, e: f32, f: f32) void {
        call("look", .{ a, b, c, d, e, f });
    }
    fn cleanup(_: *anyopaque) void {
        call("cleanup", .{});
    }
    fn install(minecraft: *Minecraft) void {
        for (sounds) |s| minecraft.installResource(s, s) catch |e| std.debug.panic("{s}: {t}", .{ s, e });
    }
};

/// The connection of the client. What it reads is what the real server sent in a session of play-server.
const Net = struct {
    const Part = struct { tick: i32, bytes: []const u8 };
    var folder: []const u8 = ".";
    var recorded: []const Part = &.{};
    // The screen whose connecting thread runs when the script says `net`.
    var connecting: ?*mc.GuiConnecting = null;
    var wire: ?*Wire = null;
    var sent_bytes: usize = 0;
    var sent_hash: i64 = 0;

    // What minecraft.net says to a client that joins a server which checks names.
    var answer: []const u8 = "nobody";

    fn joinServer(handler: *mc.NetClientHandler, server_id: []const u8) anyerror!?[]const u8 {
        const session = game.session.?;
        const url = try std.fmt.allocPrint(gpa, "http://www.minecraft.net/game/joinserver.jsp?user={s}&sessionId={s}&serverId={s}", .{ session.username, session.session_id, server_id });
        defer gpa.free(url);
        call("check", .{@as([]const u8, url)});
        if (std.mem.eql(u8, answer, "nobody")) return handler.joinServerGone(server_id);
        return if (std.mem.eql(u8, answer, "nothing")) null else answer;
    }

    const Wire = struct {
        in: std.Io.Reader = .fixed(""),
        sent: std.Io.Writer.Allocating = .init(gpa),
        net: *mc.NetworkManager = undefined,
        ended: bool = false,
        quiet: bool = false,
        since: i64,
        next: usize = 0,
    };

    fn load(session: []const u8) !void {
        const path = try std.fmt.allocPrint(gpa, "{s}/{s}.wire", .{ folder, session });
        var in: std.Io.Reader = .fixed(try std.Io.Dir.cwd().readFileAlloc(real_io, path, gpa, .unlimited));
        var parts: std.ArrayList(Part) = .empty;
        while (in.bufferedLen() > 0) {
            const tick = try in.takeInt(i32, .big);
            const size = try in.takeInt(u32, .big);
            try parts.append(gpa, .{ .tick = tick, .bytes = try in.take(size) });
        }
        recorded = parts.items;
    }

    fn launch(screen: *mc.GuiConnecting) anyerror!void {
        connecting = screen;
    }

    // Nobody listens on port 1.
    fn open(allocator: std.mem.Allocator, io: std.Io, minecraft: *Minecraft, host: []const u8, port: i32) anyerror!*mc.NetClientHandler {
        const w = try gpa.create(Wire);
        w.* = .{ .since = nanos };
        // Before anything fails: the handler takes a random seed even then.
        const handler: *mc.NetClientHandler = try .initStreams(allocator, io, minecraft, &w.in, &w.sent.writer);
        if (std.mem.eql(u8, host, "nowhere")) return error.UnknownHostName;
        if (std.math.cast(u16, port) == null) return error.IllegalArgument;
        if (port == 1) return error.ConnectionRefused;
        w.net = handler.net_manager;
        handler.join_server = joinServer;
        // Nothing closes the connection two seconds after a goodbye.
        w.net.close_thread = @as(std.Thread, undefined);
        wire = w;
        return handler;
    }

    /// What the connecting thread does, here and now.
    fn connect() !void {
        const screen = connecting orelse return;
        connecting = null;
        wire = null;
        screen.run();
        // Java's thread shows the failure itself; here the screen does, in its next update.
        if (screen.failure != null) try screen.updateScreen();
    }

    /// What the writing thread does: notes what the client sent in this frame.
    fn collect() !void {
        const w = wire orelse return;
        if (w.net.isRunning()) while (w.net.sendNetworkPacket()) {};
        const sent = w.sent.written();
        sent_bytes += sent.len;
        for (sent) |b| sent_hash = sent_hash *% 31 +% @as(i8, @bitCast(b));
        write("\n  sent ", .{});
        for (sent) |b| write("{x:0>2}", .{b});
        w.sent.clearRetainingCapacity();
    }

    /// What the reading thread does, with the packets that the server had sent by now.
    fn receive() !void {
        const w = wire orelse return;
        const tick = @divTrunc(nanos - w.since, 50 * std.time.ns_per_ms);
        var more: std.ArrayList(u8) = .empty;
        defer more.deinit(gpa);
        while (!w.quiet and w.next < recorded.len and recorded[w.next].tick <= tick) : (w.next += 1) try more.appendSlice(gpa, recorded[w.next].bytes);
        w.in = .fixed(more.items);
        while ((w.in.bufferedLen() > 0 or w.ended) and w.net.isRunning()) if (!w.net.readNetworkPacket()) break;
        w.in = .fixed("");
    }
};

fn chunks() !void {
    const world = game.the_world orelse return;
    const p = world.getIChunkProvider().?;
    const e = oop.cast(Entity, game.the_player.?);
    const cx = MathHelper.floorDouble(e.pos_x) >> 4;
    const cz = MathHelper.floorDouble(e.pos_z) >> 4;
    var all: u64 = 0;
    var n: i32 = 0;
    var x = cx - 14;
    while (x <= cx + 14) : (x += 1) {
        var z = cz - 14;
        while (z <= cz + 14) : (z += 1) {
            if (!p.chunkExists(x, z)) continue;
            const c = try p.provideChunk(gpa, x, z);
            var h: u64 = 0;
            inline for (.{ c.blocks, c.data.data, c.skylight_map.data, c.blocklight_map.data, c.height_map }) |part| {
                for (part) |v| h = h *% 31 +% @as(u64, @bitCast(@as(i64, @as(i8, @bitCast(v)))));
            }
            if (frame >= dump_from and frame <= dump_to) try out.print("chunk {d} {d} {x} {}\n", .{ x, z, h, c.is_terrain_populated });
            all = all *% 1000003 +% h;
            n += 1;
        }
    }
    try out.print("chunks {d} {x}\n", .{ n, all });
}

/// Writes the frame that ended, and does what the script says before the next.
fn endOfFrame() void {
    endOfFrameOrError() catch |e| std.debug.panic("{t}", .{e});
}

fn endOfFrameOrError() !void {
    if (frame == 0 and Boot.whole) try out.print("session {s} [{s}] {s} {d} {} {d} {d}\n", .{ game.session.?.username, game.session.?.session_id, game.server_name orelse "null", game.server_port, game.hide_quit_button, game.display_width, game.display_height });
    try Printed.take();
    try Net.collect();
    trace.log.clearRetainingCapacity();
    if (game.the_world) |world| trace.worldState(world);
    var state: u64 = 0;
    for (trace.log.items) |c| state = state *% 31 +% c;
    _ = java.Math.random();
    try out.print("frame {d} gl {d}:{x} world {x} {d}", .{ frame, calls, hash, state, java.Math.random_source.seed });
    if (dump == null) trace.log.clearRetainingCapacity();
    if (game.the_player) |p| {
        var buffer: [64]u8 = undefined;
        const e = oop.cast(Entity, p);
        const world_part = trace.log.items.len;
        trace.line("", .{ e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z, e.rotation_yaw, e.rotation_pitch, "hp", oop.cast(mc.EntityLiving, p).health, e.air, e.fire, e.on_ground, e.fall_distance, "dim", p.dimension, "inv", p.inventory.current_item });
        trace.log.items.len -= 1;
        trace.contents(.from(mc.InventoryPlayer, &p.inventory));
        trace.text(" {s}", .{trace.stackText(&buffer, p.inventory.item_stack)});
        try out.writeAll(trace.log.items[world_part..]);
        trace.log.items.len = world_part;
    }
    if (Net.wire != null) try out.print(" sent {d}:{x}", .{ Net.sent_bytes, @as(u64, @bitCast(Net.sent_hash)) });
    try out.writeAll("\n");
    if (dump) |*d| {
        try out.print("{s}{s}\n", .{ trace.log.items, d.items });
        d.deinit(gpa);
        dump = null;
    }
    hash = 0;
    calls = 0;
    frame += 1;
    if (left > 0) left -= 1;
    while (left == 0 and at < script.len) {
        at += 1;
        try command(script[at - 1]);
    }
    if (left == 0) game.shutdown();
    nanos += @as(i64, step) * std.time.ns_per_ms;
    try Net.receive();
    if (frame >= dump_from and frame <= dump_to) dump = .empty;
}

/// Clicks on a point of the screen, in the units of its layout.
fn press(gx: i32, gy: i32, button: i32) void {
    const g = game.current_screen.?;
    Input.x = @divTrunc(gx * game.display_width, g.width) + 1;
    Input.y = @divTrunc((g.height - 1 - gy) * game.display_height, g.height) + 1;
    Input.pushMouse(button, true, 0);
    Input.pushMouse(button, false, 0);
}

/// What the game prints while the script asks for it.
const Printed = struct {
    var on = false;
    var text: std.ArrayList(u8) = .empty;

    fn log(comptime level: std.log.Level, comptime scope: @EnumLiteral(), comptime format: []const u8, args: anytype) void {
        // Java prints its stack traces elsewhere.
        if (scope != .stack_trace) text.print(gpa, format ++ "\n", args) catch @panic("OOM");
        std.log.defaultLog(level, scope, format, args);
    }

    fn take() !void {
        if (on) try out.writeAll(text.items);
        text.clearRetainingCapacity();
    }
};

pub const std_options: std.Options = .{ .logFn = Printed.log };

/// Fails as the script says, in place of the game's own ways to run out of memory and the like.
const Failure = struct {
    var kind: anyerror = error.Script;
    var times: i32 = 0;

    fn arm(what: []const u8, count: i32) void {
        kind = if (std.mem.eql(u8, what, "memory")) error.OutOfMemory else if (std.mem.eql(u8, what, "save")) error.SaveAccessedElsewhere else error.Script;
        times = count;
        if (times > 0) game.display_gui_screen_override = display;
    }

    fn display(minecraft: *Minecraft, _: ?*mc.Minecraft.GuiScreen) anyerror!void {
        times -= 1;
        if (times <= 0) minecraft.display_gui_screen_override = null;
        return kind;
    }
};

/// The threads of the statistics: they run at once, or wait until the script lets them go.
const Stats = struct {
    const Held = struct { syncher: *mc.StatsSyncher, work: mc.StatsSyncher.Work };
    var holding = false;
    var held: std.ArrayList(Held) = .empty;

    fn launch(syncher: *mc.StatsSyncher, work: mc.StatsSyncher.Work) anyerror!void {
        if (holding) try held.append(gpa, .{ .syncher = syncher, .work = work }) else work.run(syncher);
    }

    fn release() void {
        holding = false;
        for (held.items) |h| h.work.run(h.syncher);
        held.clearRetainingCapacity();
    }
};

/// How the game starts: the lines `boot ...` that follow `start`.
const Boot = struct {
    // The end says what was drawn too.
    var whole = false;
    var painted = false;

    fn word(w: []const u8) ?[]const u8 {
        return if (std.mem.eql(u8, w, "-")) null else w;
    }

    fn make(io: std.Io, folder: []const u8) !*Minecraft {
        const Option = enum { nocanvas, fullscreen, applet, mode, server, nodisplay, interrupt, nocontroller, nosound, badsound, noresources, painted, home, appdata, main, thread, file, print, hold, date, splashes };
        var canvas = true;
        var fullscreen = false;
        var applet: ?*Minecraft.MinecraftApplet = null;
        var server: ?struct { []const u8, i32 } = null;
        var made: ?*Minecraft = null;
        while (at < script.len and std.mem.startsWith(u8, script[at], "boot ")) : (at += 1) {
            whole = true;
            var w: [5][]const u8 = @splat("");
            var count: usize = 0;
            var it = std.mem.splitScalar(u8, script[at], ' ');
            while (it.next()) |part| : (count += 1) w[count] = part;
            const a = std.fmt.parseInt(i32, w[2], 10) catch 0;
            const b = std.fmt.parseInt(i32, w[3], 10) catch 0;
            switch (std.meta.stringToEnum(Option, w[1]) orelse return error.UnknownOption) {
                .nocanvas => canvas = false,
                .fullscreen => fullscreen = true,
                .applet => {
                    applet = try gpa.create(Minecraft.MinecraftApplet);
                    applet.?.* = .{ .stand_alone = word(w[2]), .clear = clearApplet };
                },
                .mode => Input.mode_size = .{ .width = a, .height = b },
                .server => server = .{ w[2], b },
                .nodisplay => Input.no_display = a,
                .interrupt => interrupt = true,
                .nocontroller => Input.no_controller = true,
                // Java gives up on the rest of its goodbyes, none of which can fail or be seen here.
                .nosound => {},
                .badsound => Sound.broken = true,
                .noresources => {
                    const path = try std.fs.path.join(gpa, &.{ folder, "resources" });
                    try std.Io.Dir.cwd().symLink(io, "nowhere", path, .{});
                },
                .painted => painted = true,
                // The folder that the system gives the game: a home, or the APPDATA of Windows.
                .home, .appdata => |k| {
                    Minecraft.minecraft_dir = null;
                    const path = try std.fs.path.join(gpa, &.{ folder, w[2] });
                    if (k == .home) Minecraft.user_home = path else Minecraft.app_data = path;
                    Minecraft.os_name = w[3];
                },
                .main => made = try Minecraft.main(gpa, io, w[2..count]),
                .thread => made = try Minecraft.startMainThread(gpa, io, word(w[2]), word(w[3]), word(w[4])),
                .file => try file(w[2], w[3]),
                .print => Printed.on = true,
                .hold => Stats.holding = true,
                // When the clock starts, in seconds since 1970; and the list of splashes, in hexadecimal.
                .date => epoch_ms = try std.fmt.parseInt(i64, w[2], 10) * 1000,
                .splashes => mc.GuiMainMenu.splashes = try hex(w[2]),
            }
        }
        if (made) |g| return g;
        const component = try gpa.create(mc.MouseHelper.Component);
        component.* = .{ .width = 854, .height = 480 };
        const g = try Minecraft.init(gpa, io, if (canvas) component else null, applet, 854, 480, fullscreen);
        g.minecraft_uri = "www.minecraft.net";
        g.session = try gpa.create(mc.Session);
        g.session.?.* = .init("Player", "-");
        if (server) |s| g.setServer(s[0], s[1]);
        return g;
    }

    fn clearApplet() void {
        call("clearApplet", .{});
    }
};

fn hex(digits: []const u8) ![]u8 {
    return std.fmt.hexToBytes(try gpa.alloc(u8, digits.len / 2), digits);
}

/// A file of the game's folder, in hexadecimal; + stands for a space.
fn file(name: []const u8, digits: []const u8) !void {
    const path = try std.fs.path.join(gpa, &.{ game_folder, name });
    std.mem.replaceScalar(u8, path, '+', ' ');
    const cwd = std.Io.Dir.cwd();
    try cwd.createDirPath(real_io, std.fs.path.dirname(path).?);
    try cwd.writeFile(real_io, .{ .sub_path = path, .data = try hex(digits) });
}

const Command = enum { inactive, cross, interrupt, nofullscreen, mode, glerror, fail, print, firstframe, queue, file, remove, hold, hear, check, f, key, move, turn, btn, wheel, button, slot, active, resize, hash, wire, net, quiet, hangup, close, aim, face, give, wear, hp, time, tp, top, put, fill, spawn, rain };

fn command(words: []const u8) !void {
    var it = std.mem.splitScalar(u8, words, ' ');
    const what = std.meta.stringToEnum(Command, it.first()) orelse return error.UnknownCommand;
    var n: [9]i32 = @splat(0);
    var name: []const u8 = "";
    var second: []const u8 = "";
    var count: usize = 1;
    while (it.next()) |w| : (count += 1) {
        if (count == 1) name = w;
        if (count == 2) second = w;
        n[count] = std.fmt.parseInt(i32, w, 10) catch 0;
    }
    switch (what) {
        .f => {
            left = n[1];
            step = n[2];
        },
        .key => {
            Input.key_down[@intCast(n[1])] = n[3] != 0;
            try Input.keys.append(gpa, .{ .key = n[1], .character = @intCast(n[2]), .down = n[3] != 0 });
        },
        .move => {
            Input.x = n[1];
            Input.y = n[2];
            Input.pushMouse(-1, false, 0);
        },
        .turn => {
            Input.dx += n[1];
            Input.dy += n[2];
        },
        .btn => {
            Input.button_down[@intCast(n[1])] = n[2] != 0;
            Input.pushMouse(n[1], n[2] != 0, 0);
        },
        .wheel => Input.pushMouse(-1, false, n[1]),
        .button => {
            const screen = game.current_screen orelse return;
            for (screen.control_list.items) |b| if (b.id == n[1]) {
                press(b.x_position + @divTrunc(b.width, 2), b.y_position + @divTrunc(b.height, 2), 0);
                break;
            };
        },
        .slot => {
            const screen = game.current_screen orelse return;
            if (!oop.instanceOf(GuiContainer, screen)) return;
            const g = oop.cast(GuiContainer, screen);
            const all = g.inventory_slots.slots.items;
            const s = all[@as(usize, @intCast(n[1])) % all.len];
            press(@divTrunc(screen.width - g.x_size, 2) + s.x_display_position + 8, @divTrunc(screen.height - g.y_size, 2) + s.y_display_position + 8, n[2]);
        },
        .active => Input.active = n[1] != 0,
        // The page is left; the window's cross; a sleep cut short; no full screen to be had; an OpenGL error.
        .inactive => game.mc_applet.?.active = false,
        .cross => Input.close_requested = true,
        .interrupt => interrupt = true,
        .nofullscreen => Input.no_fullscreen = true,
        .mode => Input.mode_size = .{ .width = n[1], .height = n[2] },
        .glerror => Gl.next_error = @intCast(n[1]),
        // The next n times the game shows a screen it runs out of memory, loses the save or breaks.
        .fail => Failure.arm(name, n[2]),
        .print => Printed.on = n[1] != 0,
        .firstframe => game.prev_frame_time = -1,
        .queue => try out.print("queue {}\n", .{game.getSendQueue() != null}),
        .file => try file(name, second),
        .remove => {
            const path = try std.fs.path.join(gpa, &.{ game_folder, name });
            std.mem.replaceScalar(u8, path, '+', ' ');
            try std.Io.Dir.cwd().deleteFile(real_io, path);
        },
        // The threads of the statistics wait, or do what they had waiting.
        .hold => if (n[1] != 0) {
            Stats.holding = true;
        } else Stats.release(),
        // What a server sends at a tick of the connection.
        .hear => {
            var parts: std.ArrayList(Net.Part) = .empty;
            try parts.appendSlice(gpa, Net.recorded);
            try parts.append(gpa, .{ .tick = n[1], .bytes = try hex(second) });
            Net.recorded = parts.items;
        },
        // What minecraft.net answers from now on; + stands for a space.
        .check => {
            const answer = try gpa.dupe(u8, name);
            std.mem.replaceScalar(u8, answer, '+', ' ');
            Net.answer = answer;
        },
        .resize => game.mc_canvas.?.* = .{ .width = n[1], .height = n[2] },
        .hash => try chunks(),
        // The recording to hear, the connecting thread's turn, a server that says no more, and one that is gone.
        .wire => try Net.load(name),
        .net => try Net.connect(),
        .quiet => if (Net.wire) |w| {
            w.quiet = true;
        },
        .hangup => if (Net.wire) |w| {
            w.ended = true;
        },
        // Escape, but only if a screen is open.
        .close => if (game.current_screen != null) {
            try Input.keys.append(gpa, .{ .key = 1, .character = 27, .down = true });
            try Input.keys.append(gpa, .{ .key = 1 });
        },
        else => {
            const p = game.the_player orelse return;
            const e = oop.cast(Entity, p);
            const world = game.the_world.?;
            const x = MathHelper.floorDouble(e.pos_x);
            const y = MathHelper.floorDouble(e.bounding_box.min_y);
            const z = MathHelper.floorDouble(e.pos_z);
            switch (what) {
                .give => p.inventory.main_inventory[@intCast(n[1])] = if (n[2] == 0) null else try trace.newStack(n[2], n[3], n[4]),
                .wear => p.inventory.armor_inventory[@intCast(n[1])] = try trace.newStack(n[2], 1, 0),
                // Looks at the middle of a block near the feet, or of the nearest entity.
                .aim => aim(e, center(x + n[1]), center(y + n[2]), center(z + n[3])),
                .face => {
                    var best: ?*Entity = null;
                    for (world.loaded_entity_list.items) |o| {
                        if (o != e and o.kind != .item and (best == null or o.getDistanceSqToEntity(e) < best.?.getDistanceSqToEntity(e))) best = o;
                    }
                    if (best) |b| aim(e, b.pos_x, (b.bounding_box.min_y + b.bounding_box.max_y) / 2, b.pos_z);
                },
                .hp => oop.cast(mc.EntityLiving, p).health = n[1],
                .time => world.setWorldTime(n[1]),
                .tp => e.setPosition(center(x + n[1]), e.pos_y + @as(f64, @floatFromInt(n[2])), center(z + n[3])),
                .top => e.setPosition(center(x + n[1]), @as(f64, @floatFromInt(world.getHeightValue(x + n[1], z + n[2]))) + 2.7, center(z + n[2])),
                .put => _ = world.setBlockAndMetadataWithNotify(x + n[1], y + n[2], z + n[3], n[4], n[5]),
                .fill => {
                    const t = world.getBlockTileEntity(x + n[1], y + n[2], z + n[3]) orelse return;
                    const inventory = trace.inventory(t) orelse return;
                    if (n[4] < inventory.getSizeInventory()) inventory.setInventorySlotContents(n[4], try trace.newStack(n[5], n[6], n[7]));
                },
                .spawn => {
                    const made = mc.EntityList.createEntityInWorld(name, world).?;
                    made.setLocationAndAngles(center(x + n[2]), @floatFromInt(y + n[3]), center(z + n[4]), 0, 0);
                    _ = world.entityJoinedWorld(made);
                },
                .rain => {
                    const info = world.worldInfo();
                    info.setRaining(n[1] != 0);
                    info.setRainTime(100000);
                    info.setThundering(n[2] != 0);
                    info.setThunderTime(100000);
                },
                else => unreachable,
            }
        },
    }
}

fn aim(e: *Entity, x: f64, y: f64, z: f64) void {
    const dx = x - e.pos_x;
    const dy = y - e.pos_y;
    const dz = z - e.pos_z;
    const yaw: f32 = @floatCast(java.StrictMath.atan2(dz, dx) * 180 / std.math.pi);
    e.rotation_yaw = yaw - 90.0;
    e.prev_rotation_yaw = e.rotation_yaw;
    e.rotation_pitch = @floatCast(-(java.StrictMath.atan2(dy, @sqrt(dx * dx + dz * dz)) * 180 / std.math.pi));
    e.prev_rotation_pitch = e.rotation_pitch;
}

fn center(v: i32) f64 {
    return @as(f64, @floatFromInt(v)) + 0.5;
}

fn crashed(_: *Minecraft, throwable: Minecraft.UnexpectedThrowable) void {
    std.debug.print("crash {s}: {t}\n", .{ throwable.description, throwable.cause });
    out.print("crash {s} gl {d}:{x}\n", .{ throwable.description, calls, hash }) catch {};
    Boot.whole = true;
}

// The game ends the process itself, right after this, unless it broke.
fn destroyed() void {
    if (Boot.whole) out.print("end gl {d}:{x}\n", .{ calls, hash }) catch {} else out.writeAll("end\n") catch {};
    out.flush() catch {};
    ended = true;
}

var ended = false;
var game_folder: []const u8 = undefined;

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len < 4) std.process.fatal("usage: play-game <script> <game folder> <trace> [first frame] [last]", .{});
    real_io = init.io;
    var vtable = init.io.vtable.*;
    vtable.now = now;
    vtable.sleep = sleep;
    const io: std.Io = .{ .userdata = init.io.userdata, .vtable = &vtable };

    var lines: std.ArrayList([]const u8) = .empty;
    var it = std.mem.tokenizeScalar(u8, try std.Io.Dir.cwd().readFileAlloc(io, args[1], gpa, .unlimited), '\n');
    while (it.next()) |l| {
        if (std.mem.eql(u8, l, "start")) sounds = try lines.toOwnedSlice(gpa) else try lines.append(gpa, l);
    }
    script = lines.items;
    if (args.len > 5) {
        dump_from = try std.fmt.parseInt(i32, args[4], 10);
        dump_to = try std.fmt.parseInt(i32, args[5], 10);
        if (dump_from == 0) dump = .empty;
    }
    var buffer: [1 << 16]u8 = undefined;
    var writer = (try std.Io.Dir.cwd().createFile(io, args[3], .{})).writerStreaming(io, &buffer);
    out = &writer.interface;

    mc.Items.clinit();
    mc.BiomeGenBase.clinit();
    mc.ChunkBlockMap.clinit();
    mc.StatList.init();
    mc.RenderEngine.clinit();
    mc.EntityRenderer.clinit();
    mc.TileEntityRenderer.clinit();
    mc.ScreenShotHelper.clinit();
    mc.Session.clinit();
    try Minecraft.clinit(gpa);
    java.Random.unseeded_count.store(1, .monotonic);
    Minecraft.minecraft_dir = args[2];
    mc.GuiIngame.runtime = .{ .max_memory = 1024 << 20, .total_memory = 512 << 20, .free_memory = 300 << 20 };
    const procs = Gl.table();
    gl.makeProcTableCurrent(&procs);
    Minecraft.lwjgl = Input.lwjgl;
    Minecraft.lwjgl.displayDestroy = destroyed;
    Minecraft.ThreadDownloadResources.install = Sound.install;
    mc.SoundManager.createSoundSystem = Sound.create;
    Net.folder = std.Io.Dir.path.dirname(args[1]) orelse ".";
    mc.GuiConnecting.launch = Net.launch;
    mc.StatsSyncher.launch = Stats.launch;
    mc.GuiConnecting.connect = Net.open;
    game_folder = args[2];
    game = try Boot.make(io, args[2]);
    game.display_unexpected_throwable = crashed;
    game.run();
    if (!ended) destroyed();
}
