const std = @import("std");

const assets = @import("assets");
const java = @import("java");

const int = java.int;
const nio = java.nio;

const ChatAllowedCharacters = @import("../misc/ChatAllowedCharacters.zig");
const GameSettings = @import("GameSettings.zig");
const GLAllocation = @import("GLAllocation.zig");
const RenderEngine = @import("Minecraft.zig").RenderEngine;
const Tessellator = @import("Tessellator.zig");

const FontRenderer = @This();

const gl11 = @import("GL11.zig");

pub const GL11 = struct {
    pub const GL_COMPILE: i32 = 4864;
    pub const GL_TEXTURE_2D: i32 = 3553;

    pub const Call = union(enum) {
        new_list: struct { list: i32, mode: i32 },
        end_list,
        call_lists: []const i32,
        push_matrix,
        pop_matrix,
        translatef: [3]f32,
        color3f: [3]f32,
        color4f: [4]f32,
        bind_texture: struct { target: i32, texture: i32 },
    };

    // Receives the calls in place of the GL context.
    pub var sink: ?*const fn (Call) void = null;

    fn emit(call: Call) void {
        const f = sink orelse {
            _ = gl11.dispatch(call);
            return;
        };
        f(call);
    }

    fn glNewList(list: i32, mode: i32) void {
        emit(.{ .new_list = .{ .list = list, .mode = mode } });
    }
    fn glEndList() void {
        emit(.end_list);
    }
    fn glCallLists(lists: *const nio.IntBuffer) void {
        emit(.{ .call_lists = lists.data[@intCast(lists.position)..@intCast(lists.limit)] });
    }
    fn glPushMatrix() void {
        emit(.push_matrix);
    }
    fn glPopMatrix() void {
        emit(.pop_matrix);
    }
    fn glTranslatef(x: f32, y: f32, z: f32) void {
        emit(.{ .translatef = .{ x, y, z } });
    }
    fn glColor3f(r: f32, g: f32, b: f32) void {
        emit(.{ .color3f = .{ r, g, b } });
    }
    fn glColor4f(r: f32, g: f32, b: f32, a: f32) void {
        emit(.{ .color4f = .{ r, g, b, a } });
    }
    fn glBindTexture(target: i32, texture: i32) void {
        emit(.{ .bind_texture = .{ .target = target, .texture = texture } });
    }
};

gpa: std.mem.Allocator = std.heap.smp_allocator,
char_width: [256]i32 = @splat(0),
font_texture_name: i32 = 0,
font_display_lists: i32 = 0,
buffer: nio.IntBuffer = .{ .data = &.{}, .limit = 0 },
// Lets a test stand its own font in, as a Java subclass overriding getStringWidth would.
measure: ?*const fn ([]const u8) i32 = null,
// The same for renderString.
draw: ?*const fn ([]const u8, i32, i32, i32, bool) void = null,

/// java: FontRenderer.<init>(LGameSettings;Ljava/lang/String;LRenderEngine;)V
pub fn init(gpa: std.mem.Allocator, settings: *const GameSettings, path: []const u8, engine: *RenderEngine) !FontRenderer {
    var self: FontRenderer = .{ .gpa = gpa };
    self.buffer = try GLAllocation.createDirectIntBuffer(gpa, 1024);
    errdefer self.deinit();

    if (!std.mem.eql(u8, path, "/font/default.png")) return error.IOException;
    const var4 = try java.ImageIO.read(gpa, assets.font.default_png.bytes);
    defer var4.deinit(gpa);
    const var5 = var4.width;
    const var7 = var4.rgb;

    for (0..256) |index| {
        const var8: i32 = @intCast(index);
        const var9 = int.irem(var8, 16);
        const var10 = int.idiv(var8, 16);

        var var11: i32 = 7;
        while (var11 >= 0) : (var11 -= 1) {
            const var12 = var9 *% 8 +% var11;
            var var13 = true;

            var var14: i32 = 0;
            while (var14 < 8 and var13) : (var14 += 1) {
                const var15 = (var10 *% 8 +% var14) *% var5;
                const var16 = var7[@intCast(var12 +% var15)] & 255;
                if (var16 > 0) {
                    var13 = false;
                }
            }

            if (!var13) {
                break;
            }
        }

        if (var8 == 32) {
            var11 = 2;
        }

        self.char_width[index] = var11 + 2;
    }

    self.font_texture_name = try engine.allocateAndSetupTexture(var4);
    self.font_display_lists = try GLAllocation.generateDisplayLists(gpa, 288);
    const var19 = &Tessellator.instance;

    for (0..256) |index| {
        const var9: i32 = @intCast(index);
        GL11.glNewList(self.font_display_lists +% var9, GL11.GL_COMPILE);
        var19.startDrawingQuads();
        const var10: f32 = @floatFromInt(int.irem(var9, 16) * 8);
        const var11: f32 = @floatFromInt(int.idiv(var9, 16) * 8);
        const var20: f32 = 7.99;
        const var21: f32 = 0.0;
        const var23: f32 = 0.0;
        const size: f32 = 0.0 + var20;
        var19.addVertexWithUV(0.0, size, 0.0, var10 / 128.0 + var21, (var11 + var20) / 128.0 + var23);
        var19.addVertexWithUV(size, size, 0.0, (var10 + var20) / 128.0 + var21, (var11 + var20) / 128.0 + var23);
        var19.addVertexWithUV(size, 0.0, 0.0, (var10 + var20) / 128.0 + var21, var11 / 128.0 + var23);
        var19.addVertexWithUV(0.0, 0.0, 0.0, var10 / 128.0 + var21, var11 / 128.0 + var23);
        var19.draw();
        GL11.glTranslatef(@floatFromInt(self.char_width[index]), 0.0, 0.0);
        GL11.glEndList();
    }

    var var9: i32 = 0;
    while (var9 < 32) : (var9 += 1) {
        const var10 = ((var9 >> 3) & 1) * 85;
        var var11 = ((var9 >> 2) & 1) * 170 + var10;
        var var12 = ((var9 >> 1) & 1) * 170 + var10;
        var var22 = ((var9 >> 0) & 1) * 170 + var10;
        if (var9 == 6) {
            var11 += 85;
        }

        const var24 = var9 >= 16;
        if (settings.anaglyph) {
            const var15 = int.idiv(var11 * 30 + var12 * 59 + var22 * 11, 100);
            const var16 = int.idiv(var11 * 30 + var12 * 70, 100);
            const var17 = int.idiv(var11 * 30 + var22 * 70, 100);
            var11 = var15;
            var12 = var16;
            var22 = var17;
        }

        if (var24) {
            var11 = int.idiv(var11, 4);
            var12 = int.idiv(var12, 4);
            var22 = int.idiv(var22, 4);
        }

        GL11.glNewList(self.font_display_lists +% 256 +% var9, GL11.GL_COMPILE);
        GL11.glColor3f(@as(f32, @floatFromInt(var11)) / 255.0, @as(f32, @floatFromInt(var12)) / 255.0, @as(f32, @floatFromInt(var22)) / 255.0);
        GL11.glEndList();
    }

    return self;
}

pub fn deinit(self: *FontRenderer) void {
    if (self.buffer.data.len != 0) self.buffer.deinit(self.gpa);
    self.buffer = .{ .data = &.{}, .limit = 0 };
}

/// java: FontRenderer.drawStringWithShadow(Ljava/lang/String;III)V
pub fn drawStringWithShadow(self: *FontRenderer, var1: []const u8, var2: i32, var3: i32, var4: i32) void {
    self.renderString(var1, var2 +% 1, var3 +% 1, var4, true);
    self.drawString(var1, var2, var3, var4);
}

/// java: FontRenderer.drawString(Ljava/lang/String;III)V
pub fn drawString(self: *FontRenderer, var1: []const u8, var2: i32, var3: i32, var4: i32) void {
    self.renderString(var1, var2, var3, var4, false);
}

// var1.toLowerCase().charAt(index), as far as a colour code can tell: U+0130 lowers to two
// chars, which shifts everything after it, and no other char lowers into a hex digit.
fn lowerCharAt(text: []const u8, index: i32) u16 {
    var it: java.string.Utf16Iterator = .{ .bytes = text };
    var at: i32 = 0;
    while (it.next()) |c| {
        if (c == 0x130) {
            if (at == index) return 'i';
            if (at + 1 == index) return 0x307;
            at += 2;
        } else {
            if (at == index) return if (c >= 'A' and c <= 'Z') c + 32 else c;
            at += 1;
        }
    }
    unreachable;
}

fn flushWhenFull(self: *FontRenderer) void {
    if (self.buffer.remaining() == 0) {
        self.buffer.flip();
        GL11.glCallLists(&self.buffer);
        self.buffer.clear();
    }
}

fn put(self: *FontRenderer, list: i32) void {
    // Never full: flushWhenFull runs after every put.
    self.buffer.put(list) catch unreachable;
}

/// java: FontRenderer.renderString(Ljava/lang/String;IIIZ)V
pub fn renderString(self: *FontRenderer, var1: []const u8, var2: i32, var3: i32, color: i32, var5: bool) void {
    if (self.draw) |draw| return draw(var1, var2, var3, color, var5);
    var var4 = color;
    if (var5) {
        const alpha = var4 & -16777216;
        var4 = (var4 & 16579836) >> 2;
        var4 +%= alpha;
    }

    GL11.glBindTexture(GL11.GL_TEXTURE_2D, self.font_texture_name);
    const var10 = @as(f32, @floatFromInt((var4 >> 16) & 255)) / 255.0;
    const var7 = @as(f32, @floatFromInt((var4 >> 8) & 255)) / 255.0;
    const var8 = @as(f32, @floatFromInt(var4 & 255)) / 255.0;
    var var9 = @as(f32, @floatFromInt((var4 >> 24) & 255)) / 255.0;
    if (var9 == 0.0) {
        var9 = 1.0;
    }

    GL11.glColor4f(var10, var7, var8, var9);
    self.buffer.clear();
    GL11.glPushMatrix();
    GL11.glTranslatef(@floatFromInt(var2), @floatFromInt(var3), 0.0);

    var it: java.string.Utf16Iterator = .{ .bytes = var1 };
    var current = it.next();
    var var6: i32 = 0;
    while (current != null) {
        while (current == 167) {
            var peek = it;
            if (peek.next() == null) break;
            it = peek;
            const code = lowerCharAt(var1, var6 + 1);
            var var11: i32 = 15;
            if (std.mem.indexOfScalar(u16, std.unicode.utf8ToUtf16LeStringLiteral("0123456789abcdef"), code)) |i| {
                var11 = @intCast(i);
            }

            self.put(self.font_display_lists +% 256 +% var11 +% @as(i32, if (var5) 16 else 0));
            self.flushWhenFull();
            current = it.next();
            var6 += 2;
        }

        if (current) |c| {
            if (std.mem.indexOfScalar(u16, ChatAllowedCharacters.allowedCharacters, c)) |var11| {
                self.put(self.font_display_lists +% @as(i32, @intCast(var11)) +% 32);
            }
        }

        self.flushWhenFull();
        current = it.next();
        var6 += 1;
    }

    self.buffer.flip();
    GL11.glCallLists(&self.buffer);
    GL11.glPopMatrix();
}

/// java: FontRenderer.getStringWidth(Ljava/lang/String;)I
pub fn getStringWidth(self: *const FontRenderer, var1: []const u8) i32 {
    if (self.measure) |measure| return measure(var1);
    var var2: i32 = 0;
    var it: java.string.Utf16Iterator = .{ .bytes = var1 };
    while (it.next()) |c| {
        if (c == 167) {
            _ = it.next();
        } else {
            if (std.mem.indexOfScalar(u16, ChatAllowedCharacters.allowedCharacters, c)) |var4| {
                var2 +%= self.char_width[var4 + 32];
            }
        }
    }

    return var2;
}

// How many strings String.split gives for a one-char separator: trailing empty ones are dropped,
// unless there is no separator at all.
fn splitCount(text: []const u8, separator: u8) usize {
    if (std.mem.indexOfScalar(u8, text, separator) == null) return 1;
    var parts = std.mem.splitScalar(u8, text, separator);
    var n: usize = 0;
    var count: usize = 0;
    while (parts.next()) |part| {
        n += 1;
        if (part.len != 0) count = n;
    }
    return count;
}

// String.trim().length() == 0
fn blank(text: []const u8) bool {
    for (text) |c| {
        if (c > ' ') return false;
    }
    return true;
}

// The end of the character starting at i. A surrogate pair has no width, so cutting only between
// code points gives the lines Java's cutting between chars gives.
fn charEnd(text: []const u8, i: usize) usize {
    return @min(text.len, i + (std.unicode.utf8ByteSequenceLength(text[i]) catch 1));
}

// The lines func_27278_a and func_27277_a wrap a paragraph into.
const Lines = struct {
    font: *const FontRenderer,
    // The paragraph and one space more: every line is then a slice of it.
    text: []const u8,
    words: std.mem.SplitIterator(u8, .scalar),
    count: usize,
    taken: usize = 0,
    width: i32,
    line: []const u8 = "",
    state: enum { word, cut, rest } = .word,

    fn endOf(self: *const Lines, word: []const u8) usize {
        return @intFromPtr(word.ptr) - @intFromPtr(self.text.ptr) + word.len;
    }

    fn next(self: *Lines) ?[]const u8 {
        while (true) {
            switch (self.state) {
                .word => {
                    if (self.taken >= self.count) return null;
                    const first = self.words.next().?;
                    self.taken += 1;
                    const start = self.endOf(first) - first.len;
                    var end = self.endOf(first) + 1;
                    while (self.taken < self.count) {
                        var ahead = self.words;
                        const word_end = self.endOf(ahead.next().?);
                        if (!(self.font.getStringWidth(self.text[start..word_end]) < self.width)) break;
                        self.words = ahead;
                        self.taken += 1;
                        end = word_end + 1;
                    }
                    self.line = self.text[start..end];
                    self.state = .cut;
                },
                .cut => {
                    if (!(self.font.getStringWidth(self.line) > self.width)) {
                        self.state = .rest;
                        continue;
                    }
                    var var10: usize = 0;
                    while (self.font.getStringWidth(self.line[0..charEnd(self.line, var10)]) <= self.width) {
                        var10 = charEnd(self.line, var10);
                    }
                    const head = self.line[0..var10];
                    self.line = self.line[var10..];
                    if (!blank(head)) return head;
                },
                .rest => {
                    self.state = .word;
                    if (!blank(self.line)) return self.line;
                },
            }
        }
    }
};

fn wrap(self: *const FontRenderer, text: []const u8, width: i32) Lines {
    const padded = std.mem.concat(self.gpa, u8, &.{ text, " " }) catch @panic("out of memory");
    return .{
        .font = self,
        .text = padded,
        .words = std.mem.splitScalar(u8, padded[0..text.len], ' '),
        .count = splitCount(text, ' '),
        .width = width,
    };
}

/// java: FontRenderer.func_27278_a(Ljava/lang/String;IIII)V
pub fn func_27278_a(self: *FontRenderer, var1: []const u8, var2: i32, y: i32, var4: i32, var5: i32) void {
    var var3 = y;
    const var6 = splitCount(var1, '\n');
    if (var6 > 1) {
        var parts = std.mem.splitScalar(u8, var1, '\n');
        for (0..var6) |_| {
            const part = parts.next().?;
            self.func_27278_a(part, var2, var3, var4, var5);
            var3 +%= self.func_27277_a(part, var4);
        }
    } else {
        var lines = self.wrap(var1, var4);
        defer self.gpa.free(lines.text);
        while (lines.next()) |line| {
            self.drawString(line, var2, var3, var5);
            var3 +%= 8;
        }
    }
}

// The height of the text wrapped to a width.
/// java: FontRenderer.func_27277_a(Ljava/lang/String;I)I
pub fn func_27277_a(self: *const FontRenderer, var1: []const u8, var2: i32) i32 {
    const var3 = splitCount(var1, '\n');
    if (var3 > 1) {
        var var9: i32 = 0;
        var parts = std.mem.splitScalar(u8, var1, '\n');
        for (0..var3) |_| {
            var9 +%= self.func_27277_a(parts.next().?, var2);
        }

        return var9;
    } else {
        var var6: i32 = 0;
        var lines = self.wrap(var1, var2);
        defer self.gpa.free(lines.text);
        while (lines.next()) |_| {
            var6 +%= 8;
        }

        if (var6 < 8) {
            var6 +%= 8;
        }

        return var6;
    }
}
