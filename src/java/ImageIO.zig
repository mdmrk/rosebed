//! `javax.imageio.ImageIO.read` of Java 8 followed by `getRGB`, for PNGs of every kind.

const std = @import("std");

const Inflater = @import("Inflater.zig");

/// `NoReader` is the null that Java gives for a file that is no picture; `IllegalArgument`, like the
/// `NullPointerException` that such a null leads to, is not caught where an `IOException` is.
pub const Error = error{ IOException, NoReader, IllegalArgument, OutOfMemory };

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
    if (!std.mem.startsWith(u8, bytes, "\x89PNG\r\n\x1a\n")) {
        // Java reads these kinds too; here they only fail as a broken picture does (port/DIVERGENCES.md).
        for ([_][]const u8{ "\xff\xd8", "GIF87a", "GIF89a", "BM" }) |magic| {
            if (std.mem.startsWith(u8, bytes, magic)) return error.IOException;
        }
        return error.NoReader;
    }
    if (bytes.len < 33 or std.mem.readInt(u32, bytes[8..12], .big) != 13) return error.IOException;
    if (!std.mem.eql(u8, bytes[12..16], "IHDR")) return error.IOException;
    const width = std.mem.readInt(u32, bytes[16..20], .big);
    const height = std.mem.readInt(u32, bytes[20..24], .big);
    if (width == 0 or height == 0) return error.IOException;
    const depth: u32 = bytes[24];
    const kind = std.enums.fromInt(Kind, bytes[25]) orelse return error.IOException;
    switch (depth) {
        1, 2, 4 => if (kind != .grey and kind != .palette) return error.IOException,
        8 => {},
        16 => if (kind == .palette) return error.IOException,
        else => return error.IOException,
    }
    if (bytes[26] != 0 or bytes[27] != 0 or bytes[28] > 1) return error.IOException;
    const interlaced = bytes[28] == 1;

    var data: std.ArrayList(u8) = .empty;
    defer data.deinit(gpa);
    var palette: ?[]const u8 = null;
    var transparency: []const u8 = &.{};
    // The chunks up to the pixels, and then those of the pixels, which have to come together. What
    // follows is never read, so it may be broken or missing.
    var at: usize = 33;
    while (true) {
        if (at + 8 > bytes.len) {
            if (data.items.len == 0) return error.IOException;
            break;
        }
        const len = std.mem.readInt(u32, bytes[at..][0..4], .big);
        const name = bytes[at + 4 ..][0..4];
        const rest = bytes[at + 8 ..];
        if (std.mem.eql(u8, name, "IDAT")) {
            try data.appendSlice(gpa, rest[0..@min(len, rest.len)]);
        } else {
            if (data.items.len > 0) break;
            if (len > rest.len) return error.IOException;
            if (std.mem.eql(u8, name, "PLTE")) palette = rest[0..len];
            if (std.mem.eql(u8, name, "tRNS")) transparency = rest[0..len];
        }
        at += 12 + @as(usize, len);
    }
    if (kind == .palette and palette == null) return error.IOException;
    // Java has no image for a size below 0. A huge one is wrong too: it would lack most of its pixels.
    if (width > std.math.maxInt(i32) or height > std.math.maxInt(i32)) return error.IllegalArgument;
    if (width > max_size or height > max_size) return error.IOException;

    const channels: usize = kind.channels();
    const passes: []const Pass = if (interlaced) &adam7 else &.{.{ .x = 0, .y = 0, .dx = 1, .dy = 1 }};
    var size: usize = 0;
    for (passes) |p| {
        const w, const h = p.size(width, height);
        if (w > 0) size += (rowBytes(w, channels, depth) + 1) * h;
    }
    const raw = try gpa.alloc(u8, size);
    defer gpa.free(raw);
    const n = Inflater.inflate(data.items, raw) catch return error.IOException;
    if (n != raw.len) return error.IOException;

    const colors: Colors = .{ .kind = kind, .depth = depth, .palette = palette orelse &.{}, .transparency = transparency };
    const rgb = try gpa.alloc(i32, @as(usize, width) * height);
    errdefer gpa.free(rgb);
    // The bytes a filter looks back over; one for pixels that are smaller.
    const back = @max(1, channels * depth / 8);
    var from: usize = 0;
    for (passes) |p| {
        const w, const h = p.size(width, height);
        if (w == 0) continue;
        const stride = rowBytes(w, channels, depth);
        for (0..h) |y| {
            const start = from + y * (stride + 1);
            const line = raw[start + 1 ..][0..stride];
            try unfilter(raw[start], line, if (y > 0) raw[start - stride ..][0..stride] else raw[0..0], back);
            for (0..w) |x| rgb[(p.y + y * p.dy) * width + p.x + x * p.dx] = colors.pixel(line, x);
        }
        from += h * (stride + 1);
    }
    return .{ .width = @intCast(width), .height = @intCast(height), .rgb = rgb };
}

const max_size = 1 << 14;

const Kind = enum(u8) {
    grey = 0,
    rgb = 2,
    palette = 3,
    grey_alpha = 4,
    rgba = 6,

    fn channels(k: Kind) usize {
        return switch (k) {
            .grey, .palette => 1,
            .grey_alpha => 2,
            .rgb => 3,
            .rgba => 4,
        };
    }
};

const Pass = struct {
    x: usize,
    y: usize,
    dx: usize,
    dy: usize,

    fn size(p: Pass, width: usize, height: usize) struct { usize, usize } {
        return .{ (width + p.dx - 1 - p.x) / p.dx, (height + p.dy - 1 - p.y) / p.dy };
    }
};

const adam7 = [7]Pass{
    .{ .x = 0, .y = 0, .dx = 8, .dy = 8 },
    .{ .x = 4, .y = 0, .dx = 8, .dy = 8 },
    .{ .x = 0, .y = 4, .dx = 4, .dy = 8 },
    .{ .x = 2, .y = 0, .dx = 4, .dy = 4 },
    .{ .x = 0, .y = 2, .dx = 2, .dy = 4 },
    .{ .x = 1, .y = 0, .dx = 2, .dy = 2 },
    .{ .x = 0, .y = 1, .dx = 1, .dy = 2 },
};

fn rowBytes(width: usize, channels: usize, depth: usize) usize {
    return (width * channels * depth + 7) / 8;
}

// `above` is empty for the first row. (As an optional slice, Zig 0.17 compiles this wrong in debug builds.)
fn unfilter(filter: u8, line: []u8, above: []const u8, back: usize) error{IOException}!void {
    if (filter > 4) return error.IOException;
    for (line, 0..) |*byte, i| {
        const a: u8 = if (i >= back) line[i - back] else 0;
        const b: u8 = if (i < above.len) above[i] else 0;
        const c: u8 = if (i < above.len and i >= back) above[i - back] else 0;
        byte.* +%= switch (filter) {
            0 => 0,
            1 => a,
            2 => b,
            3 => @intCast((@as(u16, a) + b) / 2),
            else => paeth(a, b, c),
        };
    }
}

/// `BufferedImage.getRGB` over the image that Java makes for each kind.
const Colors = struct {
    kind: Kind,
    depth: u32,
    palette: []const u8,
    transparency: []const u8,

    fn sample(c: Colors, line: []const u8, i: usize) u32 {
        if (c.depth == 8) return line[i];
        if (c.depth == 16) return std.mem.readInt(u16, line[i * 2 ..][0..2], .big);
        const per_byte = 8 / c.depth;
        const mask = (@as(u32, 1) << @intCast(c.depth)) - 1;
        return (@as(u32, line[i / per_byte]) >> @intCast(8 - c.depth * (i % per_byte + 1))) & mask;
    }

    // A sample as eight bits.
    fn byte(c: Colors, line: []const u8, i: usize) u32 {
        const v = c.sample(line, i);
        if (c.depth == 8) return v;
        const max: f32 = @floatFromInt((@as(u32, 1) << @intCast(c.depth)) - 1);
        return @trunc(@as(f32, @floatFromInt(v)) / max * 255.0 + 0.5);
    }

    // Java takes a grey of 8 or 16 bits for linear light, so it comes out lighter than it is.
    fn grey(c: Colors, line: []const u8, i: usize) u32 {
        if (c.depth < 8) return c.byte(line, i);
        const v = @as(f64, @floatFromInt(c.sample(line, i))) / @as(f64, if (c.depth == 8) 255 else 65535);
        const light = if (v <= 0.0031308) v * 12.92 else 1.055 * std.math.pow(f64, v, 1.0 / 2.4) - 0.055;
        return @trunc(light * 255.0 + 0.5);
    }

    fn pixel(c: Colors, line: []const u8, x: usize) i32 {
        return switch (c.kind) {
            .grey => argb(255, @splat(c.grey(line, x))),
            .grey_alpha => argb(c.byte(line, x * 2 + 1), @splat(c.grey(line, x * 2))),
            .rgb => argb(255, .{ c.byte(line, x * 3), c.byte(line, x * 3 + 1), c.byte(line, x * 3 + 2) }),
            .rgba => argb(c.byte(line, x * 4 + 3), .{ c.byte(line, x * 4), c.byte(line, x * 4 + 1), c.byte(line, x * 4 + 2) }),
            .palette => c.entry(c.sample(line, x)),
        };
    }

    // Java fills a short palette up with black, to 2, 4, 16 or 256 colours, and takes the last of
    // them for any index past it.
    fn entry(c: Colors, wanted: u32) i32 {
        const count = c.palette.len / 3;
        const padded: u32 = if (count > 16) 256 else if (count > 4) 16 else if (count > 2) 4 else 2;
        const index = @min(wanted, padded - 1);
        if (index >= count) return argb(255, @splat(0));
        return argb(if (index < c.transparency.len) c.transparency[index] else 255, .{ c.palette[index * 3], c.palette[index * 3 + 1], c.palette[index * 3 + 2] });
    }

    fn argb(alpha: u32, rgb: [3]u32) i32 {
        return @bitCast((alpha << 24) | (rgb[0] << 16) | (rgb[1] << 8) | rgb[2]);
    }
};

/// `ImageIO.write(image, "png", file)` for a TYPE_INT_RGB image of `rgb` pixels.
pub fn writePng(gpa: std.mem.Allocator, io: std.Io, path: []const u8, width: i32, height: i32, rgb: []const i32) !void {
    const w: usize = @intCast(width);
    const h: usize = @intCast(height);
    const rows = try gpa.alloc(u8, h * (1 + w * 3));
    defer gpa.free(rows);
    var at: usize = 0;
    for (0..h) |y| {
        rows[at] = 0;
        at += 1;
        for (rgb[y * w ..][0..w]) |pixel| {
            const bits: u32 = @bitCast(pixel);
            rows[at..][0..3].* = .{ @truncate(bits >> 16), @truncate(bits >> 8), @truncate(bits) };
            at += 3;
        }
    }

    var packed_rows: std.Io.Writer.Allocating = try .initCapacity(gpa, 1024);
    defer packed_rows.deinit();
    const window = try gpa.alloc(u8, std.compress.flate.max_window_len);
    defer gpa.free(window);
    const compress = try gpa.create(std.compress.flate.Compress);
    defer gpa.destroy(compress);
    compress.* = try .init(&packed_rows.writer, window, .zlib, .default);
    try compress.writer.writeAll(rows);
    try compress.finish();

    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try out.writer.writeAll("\x89PNG\r\n\x1a\n");
    var header: [13]u8 = undefined;
    std.mem.writeInt(u32, header[0..4], @intCast(width), .big);
    std.mem.writeInt(u32, header[4..8], @intCast(height), .big);
    header[8..].* = .{ 8, 2, 0, 0, 0 };
    try writeChunk(&out.writer, "IHDR", &header);
    try writeChunk(&out.writer, "IDAT", packed_rows.written());
    try writeChunk(&out.writer, "IEND", "");
    try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = path, .data = out.written() });
}

fn writeChunk(w: *std.Io.Writer, name: *const [4]u8, data: []const u8) !void {
    try w.writeInt(u32, @intCast(data.len), .big);
    try w.writeAll(name);
    try w.writeAll(data);
    var crc: std.hash.Crc32 = .init();
    crc.update(name);
    crc.update(data);
    try w.writeInt(u32, crc.final(), .big);
}

test "a written PNG reads back" {
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const path = try std.fmt.allocPrint(gpa, ".zig-cache/tmp/{s}/a.png", .{tmp.sub_path});
    defer gpa.free(path);
    const pixels = [_]i32{ -1, -16777216, -65536, -16711936, -16776961, -8355712 };
    try writePng(gpa, std.testing.io, path, 3, 2, &pixels);
    const bytes = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, gpa, .unlimited);
    defer gpa.free(bytes);
    const image = try read(gpa, bytes);
    defer image.deinit(gpa);
    try std.testing.expectEqual(3, image.width);
    try std.testing.expectEqualSlices(i32, &pixels, image.rgb);
}

fn paeth(a: u8, b: u8, c: u8) u8 {
    const p = @as(i16, a) + b - c;
    const pa = @abs(p - a);
    const pb = @abs(p - b);
    const pc = @abs(p - c);
    if (pa <= pb and pa <= pc) return a;
    return if (pb <= pc) b else c;
}
