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
        // Of its data in the file, and where its local header is.
        size: usize,
        offset: usize,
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

    // The end record: its comment closes the file, or it leads to a directory and a first file.
    fn isEnd(bytes: []const u8, i: usize) bool {
        if (!std.mem.eql(u8, bytes[i..][0..4], "PK\x05\x06")) return false;
        if (i + 22 + u16Le(bytes, i + 20) == bytes.len) return true;
        const directory = std.math.sub(usize, i, u32Le(bytes, i + 12)) catch return false;
        const first = std.math.sub(usize, directory, u32Le(bytes, i + 16)) catch return false;
        return std.mem.startsWith(u8, bytes[directory..], "PK\x01\x02") and std.mem.startsWith(u8, bytes[first..], "PK\x03\x04");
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
                if (isEnd(bytes, i)) {
                    eocd = i;
                    break;
                }
                if (i <= start) break;
                i -= 1;
            }
        }
        // As zip_util.c of Java 8 reads it: the directory ends where the end record begins, and what
        // comes before the first file, if anything, moves every offset.
        const end = eocd orelse return error.NotZip;
        const directory_size = u32Le(bytes, end + 12);
        if (directory_size > end) return error.NotZip;
        var pos: usize = end - directory_size;
        const directory_offset = u32Le(bytes, end + 16);
        if (directory_offset > pos) return error.NotZip;
        const before = pos - directory_offset;
        while (pos + 46 <= end) {
            if (!std.mem.eql(u8, bytes[pos..][0..4], "PK\x01\x02")) return error.NotZip;
            if (u16Le(bytes, pos + 8) & 1 != 0) return error.NotZip; // encrypted
            const method = u16Le(bytes, pos + 10);
            if (method != 0 and method != 8) return error.NotZip;
            const name_len = u16Le(bytes, pos + 28);
            if (pos + 46 + name_len > end) return error.NotZip;
            // Sizes come from the central directory; a writer using data descriptors
            // leaves zeros in the local header.
            try entries.append(gpa, .{
                .name = bytes[pos + 46 ..][0..name_len],
                .method = method,
                .size = if (method == 0) u32Le(bytes, pos + 24) else u32Le(bytes, pos + 20),
                .offset = before + u32Le(bytes, pos + 42),
            });
            pos += 46 + @as(usize, name_len) + u16Le(bytes, pos + 30) + u16Le(bytes, pos + 32);
        }
        if (pos != end) return error.NotZip;
        return .{ .bytes = bytes, .gpa = gpa, .entries = entries };
    }

    /// Of two entries with a name the last one counts, and a folder answers without its slash.
    pub fn entry(self: *Zip, name: []const u8) ?Entry {
        if (self.closed) return null;
        var folder: ?Entry = null;
        var i = self.entries.items.len;
        while (i > 0) {
            i -= 1;
            const e = self.entries.items[i];
            if (std.mem.eql(u8, e.name, name)) return e;
            if (folder == null and e.name.len == name.len + 1 and e.name[name.len] == '/' and std.mem.startsWith(u8, e.name, name)) folder = e;
        }
        return folder;
    }

    /// An entry that cannot be read has a stream all the same, with what comes before the error: only
    /// reading further fails.
    pub fn stream(self: *Zip, e: Entry) error{OutOfMemory}!TexturePackBase.InputStream {
        const data = self.contents(e) orelse return .{ .bytes = &.{}, .broken = true };
        if (e.method == 0) return .{ .bytes = try self.gpa.dupe(u8, data), .gpa = self.gpa };
        var in: std.Io.Reader = .fixed(data);
        var window: [std.compress.flate.max_window_len]u8 = undefined;
        var d: std.compress.flate.Decompress = .init(&in, .raw, &window);
        var out: std.Io.Writer.Allocating = .init(self.gpa);
        defer out.deinit();
        var broken = false;
        _ = d.reader.streamRemaining(&out.writer) catch {
            broken = true;
            out.writer.writeAll(d.reader.buffered()) catch return error.OutOfMemory;
        };
        return .{ .bytes = try out.toOwnedSlice(), .gpa = self.gpa, .broken = broken };
    }

    fn contents(self: *const Zip, e: Entry) ?[]const u8 {
        if (e.offset + 30 > self.bytes.len) return null;
        const header = self.bytes[e.offset..];
        if (!std.mem.startsWith(u8, header, "PK\x03\x04")) return null;
        const start = 30 + @as(usize, u16Le(header, 26)) + u16Le(header, 28);
        if (start + e.size > header.len) return null;
        return header[start..][0..e.size];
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
texture_pack_thumbnail: ?java.ImageIO.Image = null,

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
    if (self.texture_pack_thumbnail) |t| t.deinit(self.gpa);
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
        if (e == error.OutOfMemory) return error.OutOfMemory;
        std.log.scoped(.stack_trace).warn("{s}: {t}", .{ self.texture_pack_file, e });
        return;
    };
    if (zip) |*z| {
        if (z.entry("pack.txt")) |e| {
            stream = try z.stream(e);
            if (stream) |*s| {
                if (!s.broken) {
                    self.base.first_description_line = try self.truncateString(try s.readLine(self.gpa));
                    self.base.second_description_line = try self.truncateString(try s.readLine(self.gpa));
                }
                s.close();
            }
        }
        if (z.entry("pack.png")) |e| {
            stream = try z.stream(e);
            if (stream) |*s| {
                self.freeThumbnail();
                self.texture_pack_thumbnail = java.ImageIO.read(self.gpa, s.bytes) catch |err| switch (err) {
                    error.OutOfMemory => return error.OutOfMemory,
                    else => null,
                };
                s.close();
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
pub fn bindThumbnailTexture(self: *TexturePackCustom, mc: *Minecraft) !void {
    if (self.texture_pack_thumbnail != null and self.texture_pack_name < 0) {
        self.texture_pack_name = try mc.render_engine.allocateAndSetupTexture(self.texture_pack_thumbnail.?);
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
