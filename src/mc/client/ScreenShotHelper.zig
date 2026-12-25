const std = @import("std");

const int = @import("java").int;

const ScreenShotHelper = @This();

// TODO(port: GL11)
const GL11 = struct {
    fn glPixelStorei(_: i32, _: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glReadPixels(_: i32, _: i32, _: i32, _: i32, _: i32, _: i32, _: []u8) void {
        @panic("TODO(port: GL11)");
    }
};

// TODO(port: textures): BufferedImage and ImageIO.
const ImageIO = struct {
    fn writePng(_: std.Io, _: []const u8, _: i32, _: i32, _: []const i32) !void {
        @panic("TODO(port: textures)");
    }
};

// The local time zone's offset from UTC in seconds, which the platform provides.
pub var utc_offset_seconds: i64 = 0;

// SimpleDateFormat("yyyy-MM-dd_HH.mm.ss") on the current date.
const DateFormat = struct {
    fn formatNow(_: DateFormat, io: std.Io, out: *[32]u8) []const u8 {
        const now: i64 = @intCast(@divFloor(std.Io.Clock.now(.real, io).nanoseconds, std.time.ns_per_s));
        const seconds: std.time.epoch.EpochSeconds = .{ .secs = @intCast(now + utc_offset_seconds) };
        const year_day = seconds.getEpochDay().calculateYearDay();
        const month_day = year_day.calculateMonthDay();
        const time = seconds.getDaySeconds();
        return std.fmt.bufPrint(out, "{d:0>4}-{d:0>2}-{d:0>2}_{d:0>2}.{d:0>2}.{d:0>2}", .{
            year_day.year,          month_day.month.numeric(), month_day.day_index + 1,
            time.getHoursIntoDay(), time.getMinutesIntoHour(), time.getSecondsIntoMinute(),
        }) catch unreachable;
    }
};

var date_format: DateFormat = undefined;
var buffer: ?[]u8 = null;
var pixel_data: ?[]u8 = null;
var image_data: ?[]i32 = null;

/// java: ScreenShotHelper.<clinit>()V
pub fn clinit() void {
    date_format = .{};
}

/// java: ScreenShotHelper.<init>()V
pub fn init() ScreenShotHelper {
    return .{};
}

// The static buffers come from `gpa`, which must be the same on every call. The caller owns the result.
/// java: ScreenShotHelper.saveScreenshot(Ljava/io/File;II)Ljava/lang/String;
pub fn saveScreenshot(gpa: std.mem.Allocator, io: std.Io, dir: []const u8, width: i32, height: i32) std.mem.Allocator.Error![]u8 {
    return save(gpa, io, dir, width, height) catch |err| switch (err) {
        error.OutOfMemory => error.OutOfMemory,
        else => std.fmt.allocPrint(gpa, "Failed to save: {s}", .{@errorName(err)}),
    };
}

fn save(gpa: std.mem.Allocator, io: std.Io, dir: []const u8, width: i32, height: i32) ![]u8 {
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    const var3 = try std.fs.path.join(arena.allocator(), &.{ dir, "screenshots" });
    // mkdir only answers false on failure.
    std.Io.Dir.cwd().createDir(io, var3, .default_dir) catch {};
    const pixels = width *% height;
    const bytes = pixels *% 3;
    // The capacity is compared with width * height, not with the byte count: a b1.7.3 bug.
    if (buffer == null or @as(i64, @intCast(buffer.?.len)) < pixels) {
        if (bytes < 0) return error.IllegalArgumentException;
        const new = try gpa.alloc(u8, @intCast(bytes));
        @memset(new, 0);
        if (buffer) |old| gpa.free(old);
        buffer = new;
    }

    if (image_data == null or @as(i64, @intCast(image_data.?.len)) < bytes) {
        if (bytes < 0 or pixels < 0) return error.NegativeArraySizeException;
        const new_pixels = try gpa.alloc(u8, @intCast(bytes));
        errdefer gpa.free(new_pixels);
        const new_image = try gpa.alloc(i32, @intCast(pixels));
        @memset(new_pixels, 0);
        @memset(new_image, 0);
        if (pixel_data) |old| gpa.free(old);
        if (image_data) |old| gpa.free(old);
        pixel_data = new_pixels;
        image_data = new_image;
    }

    GL11.glPixelStorei(3333, 1);
    GL11.glPixelStorei(3317, 1);
    // LWJGL refuses a buffer too small for the read.
    if (@as(i64, @intCast(buffer.?.len)) < bytes) return error.IllegalArgumentException;
    GL11.glReadPixels(0, 0, width, height, 6407, 5121, buffer.?);
    var date_buf: [32]u8 = undefined;
    const var4 = date_format.formatNow(io, &date_buf);
    var var6: i32 = 1;

    while (true) {
        const name = if (var6 == 1)
            try std.fmt.allocPrint(arena.allocator(), "{s}.png", .{var4})
        else
            try std.fmt.allocPrint(arena.allocator(), "{s}_{d}.png", .{ var4, var6 });
        const var5 = try std.fs.path.join(arena.allocator(), &.{ var3, name });
        const exists = if (std.Io.Dir.cwd().access(io, var5, .{})) |_| true else |_| false;
        if (!exists) {
            const data = pixel_data.?;
            if (buffer.?.len < data.len) return error.BufferUnderflowException;
            @memcpy(data, buffer.?[0..data.len]);
            const image = image_data.?;
            flip(data, image, width, height);
            try ImageIO.writePng(io, var5, width, height, image);
            return std.fmt.allocPrint(gpa, "Saved screenshot as {s}", .{name});
        }

        var6 +%= 1;
    }
}

// Turns the bottom-up RGB rows of glReadPixels into top-down opaque ARGB.
fn flip(data: []const u8, image: []i32, width: i32, height: i32) void {
    var var7: i32 = 0;
    while (var7 < width) : (var7 += 1) {
        var var8: i32 = 0;
        while (var8 < height) : (var8 += 1) {
            const var9 = var7 +% (height -% var8 -% 1) *% width;
            const var10: i32 = data[@intCast(var9 *% 3 +% 0)];
            const var11: i32 = data[@intCast(var9 *% 3 +% 1)];
            const var12: i32 = data[@intCast(var9 *% 3 +% 2)];
            const var13 = -16777216 | int.ishl(var10, 16) | int.ishl(var11, 8) | var12;
            image[@intCast(var7 +% var8 *% width)] = var13;
        }
    }
}
