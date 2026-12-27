const std = @import("std");

const assets = @import("assets");
const java = @import("java");

const Minecraft = @import("Minecraft.zig");

const TexturePackBase = @This();

pub const InputStream = struct {
    bytes: []const u8,
    pos: usize = 0,
    gpa: ?std.mem.Allocator = null,
    // Reading past `bytes` throws an IOException. ImageIO makes of it what it does of a file cut off there.
    broken: bool = false,

    pub fn readByte(self: *InputStream) !?u8 {
        if (self.pos >= self.bytes.len) return null;
        const b = self.bytes[self.pos];
        self.pos += 1;
        return b;
    }

    pub fn close(self: *InputStream) void {
        if (self.gpa) |g| {
            g.free(self.bytes);
            self.gpa = null;
        }
    }

    // BufferedReader.readLine: terminators \n, \r and \r\n; EOF with no chars is null.
    pub fn readLine(self: *InputStream, gpa: std.mem.Allocator) !?[]const u8 {
        const start = self.pos;
        if (start >= self.bytes.len) return null;
        var end = start;
        while (end < self.bytes.len and self.bytes[end] != '\n' and self.bytes[end] != '\r') {
            end += 1;
        }
        var stop = end;
        if (end < self.bytes.len) {
            stop = end + 1;
            if (self.bytes[end] == '\r' and stop < self.bytes.len and self.bytes[stop] == '\n') stop += 1;
        }
        self.pos = stop;
        return try gpa.dupe(u8, self.bytes[start..end]);
    }
};

pub const Thumbnail = struct {
    width: i32,
    height: i32,
    png: []const u8 = &.{},

    pub fn decode(self: Thumbnail, gpa: std.mem.Allocator) java.ImageIO.Error!java.ImageIO.Image {
        return java.ImageIO.read(gpa, self.png);
    }
};

// Stands in for ImageIO.read: only the dimensions reach observable behaviour.
pub fn readThumbnail(bytes: []const u8) ?Thumbnail {
    if (bytes.len < 24) return null;
    if (!std.mem.eql(u8, bytes[0..8], &[_]u8{ 137, 80, 78, 71, 13, 10, 26, 10 })) return null;
    if (std.mem.readInt(u32, bytes[8..12], .big) != 13) return null;
    if (!std.mem.eql(u8, bytes[12..16], "IHDR")) return null;
    const width = std.mem.readInt(u32, bytes[16..20], .big);
    const height = std.mem.readInt(u32, bytes[20..24], .big);
    if (width > std.math.maxInt(i32) or height > std.math.maxInt(i32)) return null;
    return .{ .width = @intCast(width), .height = @intCast(height), .png = bytes };
}

const gl11 = @import("GL11.zig");

pub const GL11 = struct {
    pub const GL_TEXTURE_2D: i32 = 3553;
    pub const glBindTexture = gl11.glBindTexture;
};

// The jar's resources: Class.getResourceAsStream, where a relative name is never found.
pub fn resource(path: []const u8) ?[]const u8 {
    if (!std.mem.startsWith(u8, path, "/")) return null;
    return find(assets, path[1..]);
}

fn find(comptime namespace: type, path: []const u8) ?[]const u8 {
    @setEvalBranchQuota(100_000);
    inline for (@typeInfo(namespace).@"struct".decl_names) |name| {
        const decl = @field(namespace, name);
        if (@TypeOf(decl) == type) {
            if (@typeInfo(decl) == .@"struct") {
                if (find(decl, path)) |bytes| return bytes;
            }
        } else if (@TypeOf(decl) == assets.Asset) {
            if (std.mem.eql(u8, decl.path, path)) return decl.bytes;
        }
    }
    return null;
}

texture_pack_file_name: ?[]const u8 = null,
first_description_line: ?[]const u8 = null,
second_description_line: ?[]const u8 = null,
field_6488_d: ?[]const u8 = null,
kind: Kind = .plain,

pub const Kind = enum {
    plain,
    custom,
    default,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => TexturePackBase,
            .custom => @import("TexturePackCustom.zig"),
            .default => @import("TexturePackDefault.zig"),
        };
    }
};

/// java: TexturePackBase.func_6482_a()V
pub fn func_6482_a(_: *TexturePackBase) void {}

/// java: TexturePackBase.closeTexturePackFile()V
pub fn closeTexturePackFile(_: *TexturePackBase) void {}

/// java: TexturePackBase.func_6485_a(LMinecraft;)V
pub fn func_6485_a(_: *TexturePackBase, _: *Minecraft) !void {}

/// java: TexturePackBase.func_6484_b(LMinecraft;)V
pub fn func_6484_b(_: *TexturePackBase, _: *Minecraft) void {}

/// java: TexturePackBase.bindThumbnailTexture(LMinecraft;)V
pub fn bindThumbnailTexture(_: *TexturePackBase, _: *Minecraft) error{ OutOfMemory, BufferOverflow }!void {}

/// java: TexturePackBase.getResourceAsStream(Ljava/lang/String;)Ljava/io/InputStream;
pub fn getResourceAsStream(_: *TexturePackBase, path: []const u8) ?InputStream {
    const bytes = resource(path) orelse return null;
    return .{ .bytes = bytes };
}
