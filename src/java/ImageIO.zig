//! `javax.imageio.ImageIO.read` followed by `getRGB`, for the PNGs of the jar: eight bits a
//! channel, RGB or RGBA, not interlaced.

const std = @import("std");

const Inflater = @import("Inflater.zig");

pub const Error = error{ IOException, OutOfMemory };

pub const Image = struct {
    width: i32,
    height: i32,
    // ARGB, row after row.
    rgb: []i32,

    pub fn deinit(self: Image, gpa: std.mem.Allocator) void {
        gpa.free(self.rgb);
    }
};

pub fn read(gpa: std.mem.Allocator, bytes: []const u8) Error!Image {
    if (bytes.len < 33 or !std.mem.eql(u8, bytes[0..8], "\x89PNG\r\n\x1a\n")) return error.IOException;
    if (!std.mem.eql(u8, bytes[12..16], "IHDR")) return error.IOException;
    const width = std.mem.readInt(u32, bytes[16..20], .big);
    const height = std.mem.readInt(u32, bytes[20..24], .big);
    if (width == 0 or height == 0 or width > 4096 or height > 4096) return error.IOException;
    if (bytes[24] != 8 or (bytes[25] != 2 and bytes[25] != 6) or bytes[28] != 0) return error.IOException;
    const channels: usize = if (bytes[25] == 6) 4 else 3;

    var data: std.ArrayList(u8) = .empty;
    defer data.deinit(gpa);
    var at: usize = 8;
    while (at + 12 <= bytes.len) {
        const len = std.mem.readInt(u32, bytes[at..][0..4], .big);
        if (len > bytes.len - at - 12) return error.IOException;
        if (std.mem.eql(u8, bytes[at + 4 ..][0..4], "IDAT")) try data.appendSlice(gpa, bytes[at + 8 ..][0..len]);
        at += 12 + len;
    }

    const stride = width * channels;
    const raw = try gpa.alloc(u8, (stride + 1) * height);
    defer gpa.free(raw);
    const n = Inflater.inflate(data.items, raw) catch return error.IOException;
    if (n != raw.len) return error.IOException;

    for (0..height) |y| {
        const start = y * (stride + 1);
        const filter = raw[start];
        if (filter > 4) return error.IOException;
        const line = raw[start + 1 ..][0..stride];
        for (line, 0..) |*byte, i| {
            const a: u8 = if (i >= channels) line[i - channels] else 0;
            const b: u8 = if (y > 0) raw[start - stride + i] else 0;
            const c: u8 = if (y > 0 and i >= channels) raw[start - stride + i - channels] else 0;
            byte.* +%= switch (filter) {
                0 => 0,
                1 => a,
                2 => b,
                3 => @intCast((@as(u16, a) + b) / 2),
                else => paeth(a, b, c),
            };
        }
    }

    const rgb = try gpa.alloc(i32, width * height);
    for (rgb, 0..) |*pixel, i| {
        const p = raw[(i / width) * (stride + 1) + 1 + (i % width) * channels ..];
        const alpha: u32 = if (channels == 4) p[3] else 255;
        pixel.* = @bitCast((alpha << 24) | (@as(u32, p[0]) << 16) | (@as(u32, p[1]) << 8) | p[2]);
    }
    return .{ .width = @intCast(width), .height = @intCast(height), .rgb = rgb };
}

fn paeth(a: u8, b: u8, c: u8) u8 {
    const p = @as(i16, a) + b - c;
    const pa = @abs(p - a);
    const pb = @abs(p - b);
    const pc = @abs(p - c);
    if (pa <= pb and pa <= pc) return a;
    return if (pb <= pc) b else c;
}
