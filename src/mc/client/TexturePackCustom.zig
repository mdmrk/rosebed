const std = @import("std");

const java = @import("java");

const Minecraft = @import("Minecraft.zig");
const TexturePackBase = @import("TexturePackBase.zig");

const TexturePackCustom = @This();

const oop = java.oop;

pub const Zip = struct {
    pub const Entry = struct {
        name: []const u8,
        method: u16,
        compressed: []const u8,
    };

    bytes: []const u8,
    gpa: std.mem.Allocator,
    entries: std.ArrayList(Entry),
    closed: bool = false,

    fn u16Le(bytes: []const u8, i: usize) u16 {
        var b: [2]u8 = .{ bytes[i], bytes[i + 1] };
        return std.mem.readInt(u16, &b, .little);
    }

    fn u32Le(bytes: []const u8, i: usize) u32 {
        var b: [4]u8 = .{ bytes[i], bytes[i + 1], bytes[i + 2], bytes[i + 3] };
        return std.mem.readInt(u32, &b, .little);
    }

    pub fn open(gpa: std.mem.Allocator, io: std.Io, path: []const u8) !Zip {
        const bytes = try std.Io.Dir.cwd().readFileAlloc(io, path, gpa, .unlimited);
        errdefer gpa.free(bytes);
        var entries: std.ArrayList(Entry) = .empty;
        errdefer entries.deinit(gpa);

        var eocd: ?usize = null;
        if (bytes.len >= 22) {
            const start: usize = if (bytes.len > 65557) bytes.len - 65557 else 0;
            var i: usize = bytes.len - 22;
            while (true) {
                if (std.mem.eql(u8, bytes[i .. i + 4], "PK\x05\x06")) {
                    eocd = i;
                    break;
                }
                if (i <= start) break;
                i -= 1;
            }
        }
        const e = eocd orelse return error.NotZip;
        const total = u16Le(bytes, e + 10);
        const cd_offset = u32Le(bytes, e + 16);
        var pos: usize = cd_offset;
        var n: usize = 0;
        while (n < total) {
            if (pos + 46 > bytes.len) return error.NotZip;
            if (!std.mem.eql(u8, bytes[pos .. pos + 4], "PK\x01\x02")) return error.NotZip;
            const method = u16Le(bytes, pos + 10);
            const comp_size = u32Le(bytes, pos + 20);
            const name_len = u16Le(bytes, pos + 28);
            const extra_len = u16Le(bytes, pos + 30);
            const comment_len = u16Le(bytes, pos + 32);
            const local_offset = u32Le(bytes, pos + 42);
            if (pos + 46 + name_len > bytes.len) return error.NotZip;
            const name = bytes[pos + 46 .. pos + 46 + name_len];
            // Sizes come from the central directory; a writer using data descriptors
            // leaves zeros in the local header.
            if (local_offset + 30 > bytes.len) return error.NotZip;
            if (!std.mem.eql(u8, bytes[local_offset .. local_offset + 4], "PK\x03\x04")) return error.NotZip;
            const l_name_len = u16Le(bytes, local_offset + 26);
            const l_extra_len = u16Le(bytes, local_offset + 28);
            const data_start = local_offset + 30 + l_name_len + l_extra_len;
            if (data_start + comp_size > bytes.len) return error.NotZip;
            try entries.append(gpa, .{
                .name = name,
                .method = method,
                .compressed = bytes[data_start .. data_start + comp_size],
            });
            pos += 46 + name_len + extra_len + comment_len;
            n += 1;
        }
        return .{ .bytes = bytes, .gpa = gpa, .entries = entries };
    }

    pub fn entry(self: *Zip, name: []const u8) ?Entry {
        if (self.closed) return null;
        for (self.entries.items) |e| {
            if (std.mem.eql(u8, e.name, name)) return e;
        }
        return null;
    }

    pub fn stream(self: *Zip, e: Entry) !TexturePackBase.InputStream {
        if (self.closed) return error.ClosedZip;
        switch (e.method) {
            0 => return .{ .bytes = try self.gpa.dupe(u8, e.compressed), .gpa = self.gpa },
            8 => {
                var in: std.Io.Reader = .fixed(e.compressed);
                var window: [std.compress.flate.max_window_len]u8 = undefined;
                var d: std.compress.flate.Decompress = .init(&in, .raw, &window);
                var out: std.Io.Writer.Allocating = .init(self.gpa);
                defer out.deinit();
                _ = d.reader.streamRemaining(&out.writer) catch return error.ZipCorrupt;
                return .{ .bytes = try out.toOwnedSlice(), .gpa = self.gpa };
            },
            else => return error.ZipMethod,
        }
    }

    pub fn close(self: *Zip) void {
        self.closed = true;
    }

    pub fn deinit(self: *Zip) void {
        self.entries.deinit(self.gpa);
        self.gpa.free(self.bytes);
    }
};

pub const Base = TexturePackBase;
base: TexturePackBase,

gpa: std.mem.Allocator,
io: std.Io,
texture_pack_file: []const u8,
texture_pack_zip_file: ?Zip = null,
texture_pack_name: i32 = -1,
texture_pack_thumbnail: ?TexturePackBase.Thumbnail = null,

/// java: TexturePackCustom.<init>(Ljava/io/File;)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, file: []const u8) !*TexturePackCustom {
    const self = try gpa.create(TexturePackCustom);
    errdefer gpa.destroy(self);
    self.* = .{
        .base = .{ .kind = .custom },
        .gpa = gpa,
        .io = io,
        .texture_pack_file = try gpa.dupe(u8, file),
    };
    self.base.texture_pack_file_name = try gpa.dupe(u8, std.fs.path.basename(file));
    return self;
}

pub fn deinit(self: *TexturePackCustom) void {
    if (self.texture_pack_zip_file) |*z| {
        z.deinit();
        self.texture_pack_zip_file = null;
    }
    self.freeThumbnail();
    self.gpa.free(self.texture_pack_file);
    self.gpa.free(self.base.texture_pack_file_name.?);
    if (self.base.first_description_line) |s| self.gpa.free(s);
    if (self.base.second_description_line) |s| self.gpa.free(s);
}

fn freeThumbnail(self: *TexturePackCustom) void {
    if (self.texture_pack_thumbnail) |t| self.gpa.free(t.png);
    self.texture_pack_thumbnail = null;
}

fn appendWtf8(out: *std.ArrayList(u8), gpa: std.mem.Allocator, u: u16) !void {
    if (u < 0x80) {
        try out.append(gpa, @intCast(u));
    } else if (u < 0x800) {
        try out.append(gpa, @truncate(0xC0 | (u >> 6)));
        try out.append(gpa, @truncate(0x80 | (u & 0x3F)));
    } else {
        try out.append(gpa, @truncate(0xE0 | (u >> 12)));
        try out.append(gpa, @truncate(0x80 | ((u >> 6) & 0x3F)));
        try out.append(gpa, @truncate(0x80 | (u & 0x3F)));
    }
}

fn appendCodepoint(out: *std.ArrayList(u8), gpa: std.mem.Allocator, cp: u32) !void {
    try out.append(gpa, @truncate(0xF0 | (cp >> 18)));
    try out.append(gpa, @truncate(0x80 | ((cp >> 12) & 0x3F)));
    try out.append(gpa, @truncate(0x80 | ((cp >> 6) & 0x3F)));
    try out.append(gpa, @truncate(0x80 | (cp & 0x3F)));
}

// substring(0, units) in UTF-16 code units; a pair straddling the cut is halved.
fn substringUnits(gpa: std.mem.Allocator, s: []const u8, units: i32) ![]u8 {
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(gpa);
    var it: java.string.Utf16Iterator = .{ .bytes = s };
    var count: i32 = 0;
    var pending: ?u16 = null;
    while (count < units) {
        const u = it.next() orelse break;
        if (pending) |h| {
            pending = null;
            if (u >= 0xDC00 and u <= 0xDFFF) {
                if (count + 2 > units) {
                    try appendWtf8(&out, gpa, h);
                    count += 1;
                    break;
                }
                const cp: u32 = 0x10000 + ((@as(u32, h) - 0xD800) << 10) + (@as(u32, u) - 0xDC00);
                try appendCodepoint(&out, gpa, cp);
                count += 2;
                continue;
            }
            try appendWtf8(&out, gpa, h);
            count += 1;
            if (count >= units) break;
            if (u >= 0xD800 and u <= 0xDBFF) {
                pending = u;
                continue;
            }
            try appendWtf8(&out, gpa, u);
            count += 1;
        } else if (u >= 0xD800 and u <= 0xDBFF) {
            pending = u;
        } else {
            try appendWtf8(&out, gpa, u);
            count += 1;
        }
    }
    if (pending) |h| {
        if (count < units) try appendWtf8(&out, gpa, h);
    }
    return out.toOwnedSlice(gpa);
}

/// java: TexturePackCustom.truncateString(Ljava/lang/String;)Ljava/lang/String;
pub fn truncateString(self: *TexturePackCustom, s: ?[]const u8) !?[]const u8 {
    if (s) |str| {
        if (java.string.length(str) > 34) {
            const sub = try substringUnits(self.gpa, str, 34);
            self.gpa.free(str);
            return sub;
        }
        return str;
    }
    return null;
}

/// java: TexturePackCustom.func_6485_a(LMinecraft;)V
pub fn func_6485_a(self: *TexturePackCustom, mc: *Minecraft) !void {
    _ = mc;
    var zip: ?Zip = null;
    var stream: ?TexturePackBase.InputStream = null;
    defer {
        if (stream) |*s| s.close();
        if (zip) |*z| z.deinit();
    }
    zip = Zip.open(self.gpa, self.io, self.texture_pack_file) catch |e| {
        std.debug.print("{s}\n", .{@errorName(e)});
        return;
    };
    if (zip) |*z| {
        if (z.entry("pack.txt")) |e| {
            if (z.stream(e) catch null) |st| {
                stream = st;
                if (stream) |*s| {
                    self.base.first_description_line = try self.truncateString(try s.readLine(self.gpa));
                    self.base.second_description_line = try self.truncateString(try s.readLine(self.gpa));
                }
                if (stream) |*s| s.close();
            }
        }
    }
    if (zip) |*z| {
        if (z.entry("pack.png")) |e| {
            if (z.stream(e) catch null) |st| {
                stream = st;
                self.freeThumbnail();
                self.texture_pack_thumbnail = TexturePackBase.readThumbnail(st.bytes);
                if (self.texture_pack_thumbnail) |*t| t.png = try self.gpa.dupe(u8, t.png);
                if (stream) |*s| s.close();
            }
        }
    }
}

/// java: TexturePackCustom.func_6484_b(LMinecraft;)V
pub fn func_6484_b(self: *TexturePackCustom, mc: *Minecraft) void {
    if (self.texture_pack_thumbnail != null) {
        mc.render_engine.deleteTexture(self.texture_pack_name);
    }
    self.closeTexturePackFile();
}

/// java: TexturePackCustom.bindThumbnailTexture(LMinecraft;)V
pub fn bindThumbnailTexture(self: *TexturePackCustom, mc: *Minecraft) void {
    if (self.texture_pack_thumbnail != null and self.texture_pack_name < 0) {
        if (self.texture_pack_thumbnail.?.decode(mc.render_engine.gpa)) |image| {
            defer image.deinit(mc.render_engine.gpa);
            self.texture_pack_name = mc.render_engine.allocateAndSetupTexture(image);
        } else |_| {
            // Java's ImageIO would have left the thumbnail null.
            self.freeThumbnail();
        }
    }
    if (self.texture_pack_thumbnail != null) {
        mc.render_engine.bindTexture(self.texture_pack_name);
    } else {
        TexturePackBase.GL11.glBindTexture(TexturePackBase.GL11.GL_TEXTURE_2D, mc.render_engine.getTexture("/gui/unknown_pack.png"));
    }
}

/// java: TexturePackCustom.func_6482_a()V
pub fn func_6482_a(self: *TexturePackCustom) void {
    // The empty catch keeps the old ZipFile when the new one fails to open.
    const z = Zip.open(self.gpa, self.io, self.texture_pack_file) catch return;
    if (self.texture_pack_zip_file) |*old| old.deinit();
    self.texture_pack_zip_file = z;
}

/// java: TexturePackCustom.closeTexturePackFile()V
pub fn closeTexturePackFile(self: *TexturePackCustom) void {
    if (self.texture_pack_zip_file) |*z| {
        z.close();
        z.deinit();
        self.texture_pack_zip_file = null;
    }
}

/// java: TexturePackCustom.getResourceAsStream(Ljava/lang/String;)Ljava/io/InputStream;
pub fn getResourceAsStream(self: *TexturePackCustom, path: []const u8) ?TexturePackBase.InputStream {
    if (self.texture_pack_zip_file) |*z| {
        // Java's substring(1) throws on an empty path; the empty catch falls through to the base.
        if (path.len > 0) {
            if (z.entry(path[1..])) |e| {
                if (z.stream(e) catch null) |st| return st;
            }
        }
    }
    return TexturePackBase.getResourceAsStream(oop.cast(TexturePackBase, self), path);
}
