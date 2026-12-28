const std = @import("std");
const linux = std.os.linux;

const Minecraft = @import("mc").Minecraft;

const gamepad = @import("gamepad.zig");
const touch = @import("touch.zig");

pub const active = @import("builtin").os.tag == .emscripten;

const PointerlockStatus = extern struct { is_active: bool, node_name: [128]u8, id: [128]u8 };

extern fn emscripten_set_main_loop(frame: *const fn () callconv(.c) void, fps: c_int, simulate_infinite_loop: bool) void;
extern fn emscripten_cancel_main_loop() void;
extern fn emscripten_get_pointerlock_status(status: *PointerlockStatus) c_int;
extern fn __syscall_getdents64(fd: c_int, entries: [*]u8, len: usize) c_int;
extern fn lseek(fd: c_int, offset: i64, whence: c_int) i64;

var minecraft: *Minecraft = undefined;
var loop: Minecraft.Loop = undefined;
var locked = false;
var vtable: std.Io.VTable = undefined;

pub fn run(game: *Minecraft) void {
    minecraft = game;
    game.hide_quit_button = true;
    if (!game.begin()) return;
    loop = game.newLoop();
    emscripten_set_main_loop(frame, 0, true);
}

fn frame() callconv(.c) void {
    if (minecraft.frame(&loop)) {
        touch.draw();
        return gamepad.draw();
    }
    emscripten_cancel_main_loop();
    minecraft.shutdownMinecraftApplet();
}

pub fn lostPointer() bool {
    var status: PointerlockStatus = undefined;
    if (emscripten_get_pointerlock_status(&status) != 0) return false;
    defer locked = status.is_active;
    return locked and !status.is_active;
}

pub fn withDirRead(io: std.Io) std.Io {
    vtable = io.vtable.*;
    vtable.dirRead = dirRead;
    return .{ .userdata = io.userdata, .vtable = &vtable };
}

fn dirRead(_: ?*anyopaque, reader: *std.Io.Dir.Reader, out: []std.Io.Dir.Entry) std.Io.Dir.Reader.Error!usize {
    if (reader.state == .reset) {
        if (lseek(reader.dir.handle, 0, 0) < 0) return error.Unexpected;
        reader.state = .reading;
    }
    var count: usize = 0;
    while (count < out.len) {
        if (reader.index == reader.end) {
            if (count != 0) break;
            const pad = std.mem.alignPointerOffset(reader.buffer.ptr, 8).?;
            const len = __syscall_getdents64(reader.dir.handle, reader.buffer.ptr + pad, reader.buffer.len - pad);
            if (len < 0) return error.Unexpected;
            if (len == 0) {
                reader.state = .finished;
                return 0;
            }
            reader.index = pad;
            reader.end = pad + @as(usize, @intCast(len));
        }
        const entry: *align(1) linux.dirent64 = @ptrCast(&reader.buffer[reader.index]);
        reader.index += entry.reclen;
        const name = std.mem.span(@as([*:0]u8, @ptrCast(&entry.name)));
        if (std.mem.eql(u8, name, ".") or std.mem.eql(u8, name, "..")) continue;
        out[count] = .{
            .name = name,
            .kind = switch (entry.type) {
                linux.DT.DIR => .directory,
                linux.DT.REG => .file,
                linux.DT.LNK => .sym_link,
                else => .unknown,
            },
            .inode = entry.ino,
        };
        count += 1;
    }
    return count;
}
