const std = @import("std");

const java = @import("java");

const nio = java.nio;
const int = java.int;
const Image = java.ImageIO.Image;

const GameSettings = @import("GameSettings.zig");
const GLAllocation = @import("GLAllocation.zig");
const TexturePackBase = @import("TexturePackBase.zig");
const TexturePackList = @import("TexturePackList.zig");

const RenderEngine = @This();

// TODO(port: GL11)
pub const GL11 = struct {
    pub const GL_TEXTURE_2D: i32 = 3553;
    pub const GL_UNSIGNED_BYTE: i32 = 5121;
    pub const GL_RGBA: i32 = 6408;
    pub const GL_NEAREST: i32 = 9728;
    pub const GL_LINEAR: i32 = 9729;
    pub const GL_NEAREST_MIPMAP_LINEAR: i32 = 9986;
    pub const GL_TEXTURE_MAG_FILTER: i32 = 10240;
    pub const GL_TEXTURE_MIN_FILTER: i32 = 10241;
    pub const GL_TEXTURE_WRAP_S: i32 = 10242;
    pub const GL_TEXTURE_WRAP_T: i32 = 10243;
    pub const GL_CLAMP: i32 = 10496;
    pub const GL_REPEAT: i32 = 10497;

    // `data` is the image buffer from its position to its limit.
    pub const Call = union(enum) {
        bind_texture: struct { target: i32, texture: i32 },
        tex_parameteri: struct { target: i32, pname: i32, param: i32 },
        tex_image_2d: struct { target: i32, level: i32, internal_format: i32, width: i32, height: i32, border: i32, format: i32, type: i32, data: []const u8 },
        tex_sub_image_2d: struct { target: i32, level: i32, x: i32, y: i32, width: i32, height: i32, format: i32, type: i32, data: []const u8 },
        delete_textures: []const i32,
    };

    // Receives the calls until there is a GL context to send them to.
    pub var sink: ?*const fn (Call) void = null;

    fn emit(call: Call) void {
        const f = sink orelse @panic("TODO(port: GL11)");
        f(call);
    }

    fn glBindTexture(target: i32, texture: i32) void {
        emit(.{ .bind_texture = .{ .target = target, .texture = texture } });
    }
    fn glTexParameteri(target: i32, pname: i32, param: i32) void {
        emit(.{ .tex_parameteri = .{ .target = target, .pname = pname, .param = param } });
    }
    fn glTexImage2D(target: i32, level: i32, internal_format: i32, width: i32, height: i32, border: i32, format: i32, kind: i32, data: []const u8) void {
        emit(.{ .tex_image_2d = .{ .target = target, .level = level, .internal_format = internal_format, .width = width, .height = height, .border = border, .format = format, .type = kind, .data = data } });
    }
    fn glTexSubImage2D(target: i32, level: i32, x: i32, y: i32, width: i32, height: i32, format: i32, kind: i32, data: []const u8) void {
        emit(.{ .tex_sub_image_2d = .{ .target = target, .level = level, .x = x, .y = y, .width = width, .height = height, .format = format, .type = kind, .data = data } });
    }
    fn glDeleteTextures(names: *const nio.IntBuffer) void {
        emit(.{ .delete_textures = names.data[@intCast(names.position)..@intCast(names.limit)] });
    }
};

// TODO(port: texturefx) only the fields and methods RenderEngine uses
pub const TextureFX = struct {
    image_data: [1024]u8 = @splat(0),
    icon_index: i32,
    anaglyph_enabled: bool = false,
    texture_id: i32 = 0,
    tile_size: i32 = 1,
    tile_image: i32 = 0,
    on_tick: ?*const fn (*TextureFX) void = null,

    pub fn onTick(self: *TextureFX) void {
        if (self.on_tick) |f| f(self);
    }

    pub fn bindImage(self: *TextureFX, engine: *RenderEngine) void {
        if (self.tile_image == 0) {
            GL11.glBindTexture(GL11.GL_TEXTURE_2D, engine.getTexture("/terrain.png"));
        } else if (self.tile_image == 1) {
            GL11.glBindTexture(GL11.GL_TEXTURE_2D, engine.getTexture("/gui/items.png"));
        }
    }
};

// ThreadDownloadImageData is na: nothing downloads, so `image` stays null.
pub const ThreadDownloadImageData = struct {
    image: ?Image = null,
    reference_count: i32 = 1,
    texture_name: i32 = -1,
    texture_setup_complete: bool = false,
};

// ImageBuffer is na.
pub const ImageBuffer = opaque {};

// Lets a test stand in for the engine, as a Java subclass would.
pub const Hooks = struct {
    getTexture: ?*const fn (*RenderEngine, []const u8) i32 = null,
    allocateAndSetupTexture: ?*const fn (*RenderEngine, Image) i32 = null,
    deleteTexture: ?*const fn (*RenderEngine, i32) void = null,
    bindTexture: ?*const fn (*RenderEngine, i32) void = null,
    func_28150_a: ?*const fn (*RenderEngine, []const i32, i32, i32, i32) void = null,
    refreshTextures: ?*const fn (*RenderEngine) void = null,
    getResourceAsStream: ?*const fn ([]const u8) ?TexturePackBase.InputStream = null,
};

pub var use_mipmaps: bool = false;

// The black pixels of "missingtex" as Java 8 draws it in its default font at (1, 10), one row
// per word from the top, bit x for column x.
const missing_text = [_]u64{
    0x0000000010002000,
    0x0000200000000000,
    0x0000200000000000,
    0x119cf78e93cf2774,
    0x09222449904124cc,
    0x0622244890412444,
    0x063e244891862444,
    0x0602244892082444,
    0x0902244892082444,
    0x11bcc78893cf2444,
    0x0000040000000000,
    0x0000040000000000,
    0x000003c000000000,
};

gpa: std.mem.Allocator = std.heap.smp_allocator,
texture_map: java.HashMap([]const u8, i32, java.StringContext) = .empty,
field_28151_c: java.HashMap([]const u8, []i32, java.StringContext) = .empty,
texture_name_to_image_map: java.HashMap(i32, Image, java.IntegerContext) = .empty,
single_int_buffer: nio.IntBuffer = .{ .data = &.{}, .limit = 0 },
image_data: nio.ByteBuffer = .{ .data = &.{}, .limit = 0 },
texture_list: std.ArrayList(*TextureFX) = .empty,
url_to_image_data_map: java.HashMap([]const u8, *ThreadDownloadImageData, java.StringContext) = .empty,
options: ?*const GameSettings = null,
clamp_texture: bool = false,
blur_texture: bool = false,
texture_pack: ?*TexturePackList = null,
missing_texture_image: Image = .{ .width = 0, .height = 0, .rgb = &.{} },
hooks: ?*const Hooks = null,

/// java: RenderEngine.<clinit>()V
pub fn clinit() void {
    use_mipmaps = false;
}

/// java: RenderEngine.<init>(LTexturePackList;LGameSettings;)V
pub fn init(gpa: std.mem.Allocator, texture_pack: ?*TexturePackList, options: ?*const GameSettings) error{ IllegalArgument, OutOfMemory }!RenderEngine {
    var self: RenderEngine = .{ .gpa = gpa };
    errdefer self.deinit();
    self.single_int_buffer = try GLAllocation.createDirectIntBuffer(gpa, 1);
    self.image_data = try GLAllocation.createDirectByteBuffer(gpa, 1048576);
    self.missing_texture_image = .{ .width = 64, .height = 64, .rgb = try gpa.alloc(i32, 64 * 64) };
    self.texture_pack = texture_pack;
    self.options = options;
    @memset(self.missing_texture_image.rgb, -1);
    for (missing_text, 0..) |row, y| {
        for (0..64) |x| {
            if ((row >> @intCast(x)) & 1 != 0) self.missing_texture_image.rgb[y * 64 + x] = -16777216;
        }
    }
    return self;
}

pub fn deinit(self: *RenderEngine) void {
    const gpa = self.gpa;
    var textures = self.texture_map.iterator();
    while (textures.next()) |node| gpa.free(node.key);
    self.texture_map.deinit(gpa);
    var pixels = self.field_28151_c.iterator();
    while (pixels.next()) |node| {
        gpa.free(node.key);
        gpa.free(node.value);
    }
    self.field_28151_c.deinit(gpa);
    var images = self.texture_name_to_image_map.iterator();
    while (images.next()) |node| node.value.deinit(gpa);
    self.texture_name_to_image_map.deinit(gpa);
    var downloads = self.url_to_image_data_map.iterator();
    while (downloads.next()) |node| {
        gpa.free(node.key);
        gpa.destroy(node.value);
    }
    self.url_to_image_data_map.deinit(gpa);
    self.texture_list.deinit(gpa);
    self.single_int_buffer.deinit(gpa);
    self.image_data.deinit(gpa);
    self.missing_texture_image.deinit(gpa);
}

fn resourceStream(self: *RenderEngine, pack: ?*TexturePackBase, path: []const u8) ?TexturePackBase.InputStream {
    if (self.hooks) |h| if (h.getResourceAsStream) |f| return f(path);
    return java.oop.virtual(TexturePackBase, "getResourceAsStream", pack.?, .{path});
}

fn selectedTexturePack(self: *RenderEngine) ?*TexturePackBase {
    return if (self.texture_pack) |list| list.selected_texture_pack else null;
}

// Java catches IOException and nothing else; the other exceptions end the game.
fn crash(err: anyerror) noreturn {
    std.debug.panic("RenderEngine: {s}", .{@errorName(err)});
}

/// java: RenderEngine.func_28149_a(Ljava/lang/String;)[I
pub fn func_28149_a(self: *RenderEngine, var1: []const u8) []i32 {
    const var2 = self.selectedTexturePack();
    if (self.field_28151_c.get(var1)) |var3| return var3;
    const var3 = self.loadPixels(var2, var1) catch |err| switch (err) {
        error.IOException => blk: {
            std.log.warn("{s}: {s}", .{ var1, @errorName(err) });
            break :blk self.func_28148_b(self.missing_texture_image) catch |e| crash(e);
        },
        else => crash(err),
    };
    const key = self.gpa.dupe(u8, var1) catch |e| crash(e);
    _ = self.field_28151_c.put(self.gpa, key, var3) catch |e| crash(e);
    return var3;
}

fn loadPixels(self: *RenderEngine, var2: ?*TexturePackBase, var1: []const u8) ![]i32 {
    if (std.mem.startsWith(u8, var1, "##")) {
        const source = try self.readTextureImage(self.resourceStream(var2, var1[2..]));
        defer source.deinit(self.gpa);
        const unwrapped = try self.unwrapImageByColumns(source);
        defer unwrapped.deinit(self.gpa);
        return self.func_28148_b(unwrapped);
    } else if (std.mem.startsWith(u8, var1, "%clamp%")) {
        self.clamp_texture = true;
        const image = try self.readTextureImage(self.resourceStream(var2, var1[7..]));
        defer image.deinit(self.gpa);
        const var3 = try self.func_28148_b(image);
        self.clamp_texture = false;
        return var3;
    } else if (std.mem.startsWith(u8, var1, "%blur%")) {
        self.blur_texture = true;
        const image = try self.readTextureImage(self.resourceStream(var2, var1[6..]));
        defer image.deinit(self.gpa);
        const var3 = try self.func_28148_b(image);
        self.blur_texture = false;
        return var3;
    } else {
        const var7 = self.resourceStream(var2, var1);
        if (var7 == null) return self.func_28148_b(self.missing_texture_image);
        const image = try self.readTextureImage(var7);
        defer image.deinit(self.gpa);
        return self.func_28148_b(image);
    }
}

/// java: RenderEngine.func_28148_b(Ljava/awt/image/BufferedImage;)[I
fn func_28148_b(self: *RenderEngine, var1: Image) error{OutOfMemory}![]i32 {
    return self.gpa.dupe(i32, var1.rgb);
}

/// java: RenderEngine.func_28147_a(Ljava/awt/image/BufferedImage;[I)[I
fn func_28147_a(_: *RenderEngine, var1: Image, var2: []i32) error{ArrayIndexOutOfBounds}![]i32 {
    if (var2.len < var1.rgb.len) return error.ArrayIndexOutOfBounds;
    @memcpy(var2[0..var1.rgb.len], var1.rgb);
    return var2;
}

/// java: RenderEngine.getTexture(Ljava/lang/String;)I
pub fn getTexture(self: *RenderEngine, var1: []const u8) i32 {
    if (self.hooks) |h| if (h.getTexture) |f| return f(self, var1);
    const var2 = self.selectedTexturePack();
    if (self.texture_map.get(var1)) |var3| return var3;
    const var6 = self.loadTexture(var2, var1) catch |err| switch (err) {
        error.IOException => blk: {
            std.log.warn("{s}: {s}", .{ var1, @errorName(err) });
            GLAllocation.generateTextureNames(self.gpa, &self.single_int_buffer) catch |e| crash(e);
            const var4 = self.single_int_buffer.get(0);
            self.setupTexture(self.missing_texture_image, var4) catch |e| crash(e);
            break :blk var4;
        },
        else => crash(err),
    };
    const key = self.gpa.dupe(u8, var1) catch |e| crash(e);
    _ = self.texture_map.put(self.gpa, key, var6) catch |e| crash(e);
    return var6;
}

fn loadTexture(self: *RenderEngine, var2: ?*TexturePackBase, var1: []const u8) !i32 {
    self.single_int_buffer.clear();
    try GLAllocation.generateTextureNames(self.gpa, &self.single_int_buffer);
    const var6 = self.single_int_buffer.get(0);
    if (std.mem.startsWith(u8, var1, "##")) {
        const source = try self.readTextureImage(self.resourceStream(var2, var1[2..]));
        defer source.deinit(self.gpa);
        const unwrapped = try self.unwrapImageByColumns(source);
        defer unwrapped.deinit(self.gpa);
        try self.setupTexture(unwrapped, var6);
    } else if (std.mem.startsWith(u8, var1, "%clamp%")) {
        self.clamp_texture = true;
        const image = try self.readTextureImage(self.resourceStream(var2, var1[7..]));
        defer image.deinit(self.gpa);
        try self.setupTexture(image, var6);
        self.clamp_texture = false;
    } else if (std.mem.startsWith(u8, var1, "%blur%")) {
        self.blur_texture = true;
        const image = try self.readTextureImage(self.resourceStream(var2, var1[6..]));
        defer image.deinit(self.gpa);
        try self.setupTexture(image, var6);
        self.blur_texture = false;
    } else {
        const var7 = self.resourceStream(var2, var1);
        if (var7 == null) {
            try self.setupTexture(self.missing_texture_image, var6);
        } else {
            const image = try self.readTextureImage(var7);
            defer image.deinit(self.gpa);
            try self.setupTexture(image, var6);
        }
    }
    return var6;
}

// AlphaMath.c's tables: the rounding of a source-over blit onto a transparent pixel.
fn mul8(a: u32, b: u32) u32 {
    if (a == 0 or b == 0) return 0;
    return ((1 << 23) + a * 0x010101 * b) >> 24;
}

fn div8(a: u32, v: u32) u32 {
    if (v >= a) return 255;
    const inc: u32 = @intCast(((0xff << 24) + @as(u64, a / 2)) / a);
    return ((1 << 23) + v * inc) >> 24;
}

fn drawOnTransparent(argb: i32) i32 {
    const s: u32 = @bitCast(argb);
    const a = s >> 24;
    if (a == 0) return 0;
    if (a == 255) return argb;
    var out = a << 24;
    for ([_]u5{ 16, 8, 0 }) |shift| out |= div8(a, mul8(a, (s >> shift) & 255)) << shift;
    return @bitCast(out);
}

/// java: RenderEngine.unwrapImageByColumns(Ljava/awt/image/BufferedImage;)Ljava/awt/image/BufferedImage;
fn unwrapImageByColumns(self: *RenderEngine, var1: Image) error{ IllegalArgument, OutOfMemory }!Image {
    const var2 = int.idiv(var1.width, 16);
    const height = var1.height *% var2;
    if (height <= 0) return error.IllegalArgument;
    const var3: Image = .{ .width = 16, .height = height, .rgb = try self.gpa.alloc(i32, @intCast(16 * height)) };
    const width: usize = @intCast(var1.width);
    const rows: usize = @intCast(var1.height);
    for (0..@intCast(var2)) |var5| {
        for (0..rows) |y| {
            for (0..16) |x| {
                var3.rgb[(var5 * rows + y) * 16 + x] = drawOnTransparent(var1.rgb[y * width + var5 * 16 + x]);
            }
        }
    }
    return var3;
}

/// java: RenderEngine.allocateAndSetupTexture(Ljava/awt/image/BufferedImage;)I
pub fn allocateAndSetupTexture(self: *RenderEngine, var1: Image) i32 {
    if (self.hooks) |h| if (h.allocateAndSetupTexture) |f| return f(self, var1);
    self.single_int_buffer.clear();
    GLAllocation.generateTextureNames(self.gpa, &self.single_int_buffer) catch |e| crash(e);
    const var2 = self.single_int_buffer.get(0);
    self.setupTexture(var1, var2) catch |e| crash(e);
    // The map holds its own copy: Java's reference keeps the caller's image alive.
    var copy = var1;
    copy.rgb = self.gpa.dupe(i32, var1.rgb) catch |e| crash(e);
    const old = self.texture_name_to_image_map.put(self.gpa, var2, copy) catch |e| crash(e);
    if (old) |image| image.deinit(self.gpa);
    return var2;
}

fn setParameters(self: *const RenderEngine) void {
    if (use_mipmaps) {
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_MIN_FILTER, GL11.GL_NEAREST_MIPMAP_LINEAR);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_MAG_FILTER, GL11.GL_NEAREST);
    } else {
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_MIN_FILTER, GL11.GL_NEAREST);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_MAG_FILTER, GL11.GL_NEAREST);
    }

    if (self.blur_texture) {
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_MIN_FILTER, GL11.GL_LINEAR);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_MAG_FILTER, GL11.GL_LINEAR);
    }

    if (self.clamp_texture) {
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_WRAP_S, GL11.GL_CLAMP);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_WRAP_T, GL11.GL_CLAMP);
    } else {
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_WRAP_S, GL11.GL_REPEAT);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_WRAP_T, GL11.GL_REPEAT);
    }
}

// ARGB pixels to the RGBA bytes GL takes, greyed for anaglyph.
fn toBytes(self: *const RenderEngine, pixels: []const i32, out: []u8) error{ArrayIndexOutOfBounds}!void {
    if (out.len / 4 < pixels.len) return error.ArrayIndexOutOfBounds;
    for (pixels, 0..) |pixel, i| {
        const a = (pixel >> 24) & 255;
        var r = (pixel >> 16) & 255;
        var g = (pixel >> 8) & 255;
        var b = pixel & 255;
        if (self.options != null and self.options.?.anaglyph) {
            const grey = @divTrunc(r * 30 + g * 59 + b * 11, 100);
            const green = @divTrunc(r * 30 + g * 70, 100);
            const blue = @divTrunc(r * 30 + b * 70, 100);
            r = grey;
            g = green;
            b = blue;
        }
        out[i * 4 + 0] = @intCast(r);
        out[i * 4 + 1] = @intCast(g);
        out[i * 4 + 2] = @intCast(b);
        out[i * 4 + 3] = @intCast(a);
    }
}

// imageData.clear(), put(bytes), position(0).limit(bytes.length)
fn load(self: *RenderEngine, bytes: []const u8) error{BufferOverflow}!void {
    if (bytes.len > self.image_data.data.len) return error.BufferOverflow;
    @memcpy(self.image_data.data[0..bytes.len], bytes);
    self.image_data.position = 0;
    self.image_data.limit = @intCast(bytes.len);
}

fn buffered(self: *const RenderEngine) []const u8 {
    return self.image_data.data[@intCast(self.image_data.position)..@intCast(self.image_data.limit)];
}

fn getInt(self: *const RenderEngine, index: i32) i32 {
    const limited = self.image_data.data[0..@intCast(self.image_data.limit)];
    return std.mem.readInt(i32, limited[@intCast(index)..][0..4], .native);
}

fn putInt(self: *RenderEngine, index: i32, value: i32) void {
    const limited = self.image_data.data[0..@intCast(self.image_data.limit)];
    std.mem.writeInt(i32, limited[@intCast(index)..][0..4], value, .native);
}

// One mip level made in place from the one before it, `width` pixels wide.
fn halve(self: *RenderEngine, width: i32, new_width: i32, new_height: i32, comptime blend: fn (*const RenderEngine, i32, i32) i32) void {
    var x: i32 = 0;
    while (x < new_width) : (x += 1) {
        var y: i32 = 0;
        while (y < new_height) : (y += 1) {
            const a = self.getInt((x * 2 + 0 + (y * 2 + 0) * width) * 4);
            const b = self.getInt((x * 2 + 1 + (y * 2 + 0) * width) * 4);
            const c = self.getInt((x * 2 + 1 + (y * 2 + 1) * width) * 4);
            const d = self.getInt((x * 2 + 0 + (y * 2 + 1) * width) * 4);
            const colour = blend(self, blend(self, a, b), blend(self, c, d));
            self.putInt((x + y * new_width) * 4, colour);
        }
    }
}

/// java: RenderEngine.setupTexture(Ljava/awt/image/BufferedImage;I)V
pub fn setupTexture(self: *RenderEngine, var1: Image, var2: i32) error{ OutOfMemory, BufferOverflow }!void {
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, var2);
    self.setParameters();

    const var3 = var1.width;
    const var4 = var1.height;
    const var6 = try self.gpa.alloc(u8, var1.rgb.len * 4);
    defer self.gpa.free(var6);
    self.toBytes(var1.rgb, var6) catch unreachable;

    try self.load(var6);
    GL11.glTexImage2D(GL11.GL_TEXTURE_2D, 0, GL11.GL_RGBA, var3, var4, 0, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, self.buffered());
    if (use_mipmaps) {
        var var7: i32 = 1;
        while (var7 <= 4) : (var7 += 1) {
            const var8 = int.ishr(var3, var7 - 1);
            const var9 = int.ishr(var3, var7);
            const var10 = int.ishr(var4, var7);
            self.halve(var8, var9, var10, weightedAverageColor);
            GL11.glTexImage2D(GL11.GL_TEXTURE_2D, var7, GL11.GL_RGBA, var9, var10, 0, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, self.buffered());
        }
    }
}

/// java: RenderEngine.func_28150_a([IIII)V
pub fn func_28150_a(self: *RenderEngine, var1: []const i32, var2: i32, var3: i32, var4: i32) void {
    if (self.hooks) |h| if (h.func_28150_a) |f| return f(self, var1, var2, var3, var4);
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, var4);
    self.setParameters();

    const var5 = self.gpa.alloc(u8, @intCast(var2 *% var3 *% 4)) catch |e| crash(e);
    defer self.gpa.free(var5);
    @memset(var5, 0);
    self.toBytes(var1, var5) catch |e| crash(e);

    self.load(var5) catch |e| crash(e);
    GL11.glTexSubImage2D(GL11.GL_TEXTURE_2D, 0, 0, 0, var2, var3, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, self.buffered());
}

/// java: RenderEngine.deleteTexture(I)V
pub fn deleteTexture(self: *RenderEngine, var1: i32) void {
    if (self.hooks) |h| if (h.deleteTexture) |f| return f(self, var1);
    if (self.texture_name_to_image_map.remove(self.gpa, var1)) |image| image.deinit(self.gpa);
    self.single_int_buffer.clear();
    self.single_int_buffer.put(var1) catch |e| crash(e);
    self.single_int_buffer.flip();
    GL11.glDeleteTextures(&self.single_int_buffer);
}

/// java: RenderEngine.getTextureForDownloadableImage(Ljava/lang/String;Ljava/lang/String;)I
pub fn getTextureForDownloadableImage(self: *RenderEngine, var1: []const u8, var2: ?[]const u8) i32 {
    const found = self.url_to_image_data_map.get(var1);
    if (found) |var3| {
        if (var3.image != null and !var3.texture_setup_complete) {
            if (var3.texture_name < 0) {
                var3.texture_name = self.allocateAndSetupTexture(var3.image.?);
            } else {
                self.setupTexture(var3.image.?, var3.texture_name) catch |e| crash(e);
            }

            var3.texture_setup_complete = true;
        }
    }

    if (found) |var3| if (var3.texture_name >= 0) return var3.texture_name;
    return if (var2) |fallback| self.getTexture(fallback) else -1;
}

/// java: RenderEngine.obtainImageData(Ljava/lang/String;LImageBuffer;)LThreadDownloadImageData;
pub fn obtainImageData(self: *RenderEngine, var1: []const u8, _: ?*ImageBuffer) ?*ThreadDownloadImageData {
    const var3 = self.url_to_image_data_map.get(var1);
    if (var3) |data| {
        data.reference_count +%= 1;
    } else {
        const data = self.gpa.create(ThreadDownloadImageData) catch |e| crash(e);
        data.* = .{};
        const key = self.gpa.dupe(u8, var1) catch |e| crash(e);
        _ = self.url_to_image_data_map.put(self.gpa, key, data) catch |e| crash(e);
    }
    return var3;
}

/// java: RenderEngine.releaseImageData(Ljava/lang/String;)V
pub fn releaseImageData(self: *RenderEngine, var1: []const u8) void {
    const var2 = self.url_to_image_data_map.get(var1) orelse return;
    var2.reference_count -%= 1;
    if (var2.reference_count == 0) {
        if (var2.texture_name >= 0) {
            self.deleteTexture(var2.texture_name);
        }

        var it = self.url_to_image_data_map.iterator();
        while (it.next()) |node| {
            if (node.value != var2) continue;
            const key = node.key;
            it.remove(self.gpa);
            self.gpa.free(key);
            self.gpa.destroy(var2);
            break;
        }
    }
}

/// java: RenderEngine.registerTextureFX(LTextureFX;)V
pub fn registerTextureFX(self: *RenderEngine, var1: *TextureFX) void {
    self.texture_list.append(self.gpa, var1) catch |e| crash(e);
    var1.onTick();
}

/// java: RenderEngine.updateDynamicTextures()V
pub fn updateDynamicTextures(self: *RenderEngine) void {
    var var1: usize = 0;
    while (var1 < self.texture_list.items.len) : (var1 += 1) {
        const var2 = self.texture_list.items[var1];
        var2.anaglyph_enabled = self.options.?.anaglyph;
        var2.onTick();
        self.load(&var2.image_data) catch |e| crash(e);
        var2.bindImage(self);

        var var3: i32 = 0;
        while (var3 < var2.tile_size) : (var3 += 1) {
            var var4: i32 = 0;
            while (var4 < var2.tile_size) : (var4 += 1) {
                GL11.glTexSubImage2D(GL11.GL_TEXTURE_2D, 0, int.irem(var2.icon_index, 16) *% 16 +% var3 *% 16, int.idiv(var2.icon_index, 16) *% 16 +% var4 *% 16, 16, 16, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, self.buffered());
                if (use_mipmaps) {
                    var var5: i32 = 1;
                    while (var5 <= 4) : (var5 += 1) {
                        const var6 = int.ishr(16, var5 - 1);
                        const var7 = int.ishr(16, var5);
                        self.halve(var6, var7, var7, averageColor);
                        GL11.glTexSubImage2D(GL11.GL_TEXTURE_2D, var5, int.irem(var2.icon_index, 16) *% var7, int.idiv(var2.icon_index, 16) *% var7, var7, var7, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, self.buffered());
                    }
                }
            }
        }
    }

    var1 = 0;
    while (var1 < self.texture_list.items.len) : (var1 += 1) {
        const var2 = self.texture_list.items[var1];
        if (var2.texture_id > 0) {
            self.load(&var2.image_data) catch |e| crash(e);
            GL11.glBindTexture(GL11.GL_TEXTURE_2D, var2.texture_id);
            GL11.glTexSubImage2D(GL11.GL_TEXTURE_2D, 0, 0, 0, 16, 16, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, self.buffered());
            if (use_mipmaps) {
                var var3: i32 = 1;
                while (var3 <= 4) : (var3 += 1) {
                    const var4 = int.ishr(16, var3 - 1);
                    const var5 = int.ishr(16, var3);
                    self.halve(var4, var5, var5, averageColor);
                    GL11.glTexSubImage2D(GL11.GL_TEXTURE_2D, var3, 0, 0, var5, var5, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, self.buffered());
                }
            }
        }
    }
}

/// java: RenderEngine.averageColor(II)I
pub fn averageColor(_: *const RenderEngine, var1: i32, var2: i32) i32 {
    const var3 = ((var1 & -16777216) >> 24) & 255;
    const var4 = ((var2 & -16777216) >> 24) & 255;
    return int.ishl((var3 + var4) >> 1, 24) +% (((var1 & 16711422) +% (var2 & 16711422)) >> 1);
}

/// java: RenderEngine.weightedAverageColor(II)I
pub fn weightedAverageColor(_: *const RenderEngine, var1: i32, var2: i32) i32 {
    var var3 = ((var1 & -16777216) >> 24) & 255;
    var var4 = ((var2 & -16777216) >> 24) & 255;
    var var5: i32 = 255;
    if (var3 + var4 == 0) {
        var3 = 1;
        var4 = 1;
        var5 = 0;
    }

    const var6 = ((var1 >> 16) & 255) * var3;
    const var7 = ((var1 >> 8) & 255) * var3;
    const var8 = (var1 & 255) * var3;
    const var9 = ((var2 >> 16) & 255) * var4;
    const var10 = ((var2 >> 8) & 255) * var4;
    const var11 = (var2 & 255) * var4;
    const var12 = int.idiv(var6 + var9, var3 + var4);
    const var13 = int.idiv(var7 + var10, var3 + var4);
    const var14 = int.idiv(var8 + var11, var3 + var4);
    return int.ishl(var5, 24) | int.ishl(var12, 16) | int.ishl(var13, 8) | var14;
}

/// java: RenderEngine.refreshTextures()V
pub fn refreshTextures(self: *RenderEngine) void {
    if (self.hooks) |h| if (h.refreshTextures) |f| return f(self);
    const var1 = self.selectedTexturePack();

    var images = self.texture_name_to_image_map.iterator();
    while (images.next()) |node| {
        self.setupTexture(node.value, node.key) catch |e| crash(e);
    }

    var downloads = self.url_to_image_data_map.iterator();
    while (downloads.next()) |node| node.value.texture_setup_complete = false;

    var textures = self.texture_map.iterator();
    while (textures.next()) |node| {
        self.refreshTexture(var1, node.key) catch |err| switch (err) {
            error.IOException => std.log.warn("{s}: {s}", .{ node.key, @errorName(err) }),
            else => crash(err),
        };
    }

    var pixels = self.field_28151_c.iterator();
    while (pixels.next()) |node| {
        self.refreshPixels(var1, node.key) catch |err| switch (err) {
            error.IOException => std.log.warn("{s}: {s}", .{ node.key, @errorName(err) }),
            else => crash(err),
        };
    }
}

// The image of one refresh loop's key, with the flags its prefix sets.
fn reload(self: *RenderEngine, var1: ?*TexturePackBase, var9: []const u8) !Image {
    if (std.mem.startsWith(u8, var9, "##")) {
        const source = try self.readTextureImage(self.resourceStream(var1, var9[2..]));
        defer source.deinit(self.gpa);
        return self.unwrapImageByColumns(source);
    } else if (std.mem.startsWith(u8, var9, "%clamp%")) {
        self.clamp_texture = true;
        return self.readTextureImage(self.resourceStream(var1, var9[7..]));
    } else if (std.mem.startsWith(u8, var9, "%blur%")) {
        self.blur_texture = true;
        return self.readTextureImage(self.resourceStream(var1, var9[6..]));
    }
    return self.readTextureImage(self.resourceStream(var1, var9));
}

fn refreshTexture(self: *RenderEngine, pack: ?*TexturePackBase, key: []const u8) !void {
    const var4 = try self.reload(pack, key);
    defer var4.deinit(self.gpa);
    try self.setupTexture(var4, self.texture_map.get(key).?);
    self.blur_texture = false;
    self.clamp_texture = false;
}

fn refreshPixels(self: *RenderEngine, pack: ?*TexturePackBase, key: []const u8) !void {
    const var4 = try self.reload(pack, key);
    defer var4.deinit(self.gpa);
    _ = try self.func_28147_a(var4, self.field_28151_c.get(key).?);
    self.blur_texture = false;
    self.clamp_texture = false;
}

/// java: RenderEngine.readTextureImage(Ljava/io/InputStream;)Ljava/awt/image/BufferedImage;
fn readTextureImage(self: *RenderEngine, var1: ?TexturePackBase.InputStream) error{ IllegalArgument, IOException, OutOfMemory }!Image {
    var stream = var1 orelse return error.IllegalArgument;
    defer stream.close();
    return java.ImageIO.read(self.gpa, stream.bytes);
}

/// java: RenderEngine.bindTexture(I)V
pub fn bindTexture(self: *RenderEngine, var1: i32) void {
    if (self.hooks) |h| if (h.bindTexture) |f| return f(self, var1);
    if (var1 >= 0) {
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, var1);
    }
}
