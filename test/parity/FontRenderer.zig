const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");
const gl = @import("gl_log.zig");

// The UTF-16 chars of the fixture as the WTF-8 a Zig string holds.
fn string(token: []const u8, buf: []u8) []const u8 {
    var chars: [8192]u16 = undefined;
    var numbers: [8192]i32 = undefined;
    const values = fixture.parseArray(i32, token, &numbers);
    for (values, chars[0..values.len]) |v, *c| c.* = @intCast(v);
    return buf[0..std.unicode.wtf16LeToWtf8(buf, chars[0..values.len])];
}

test "text is measured, wrapped and drawn as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    gl.start();
    defer gl.stop();

    var settings: mc.GameSettings = .initEmpty();
    var engine: mc.Minecraft.RenderEngine = .{ .hooks = &gl.engine_hooks };
    var font: mc.FontRenderer = .{};
    defer font.deinit();

    var buf: [16384]u8 = undefined;
    var it = fixture.iter(@embedFile("fixtures/FontRenderer.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        gl.text.clearRetainingCapacity();
        if (r.is("init")) {
            font.deinit();
            gl.lists = 0;
            settings.anaglyph = r.arg(bool, 0);
            font = try .init(gpa, &settings, "/font/default.png", &engine);
            var widths: [256]i32 = undefined;
            try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &widths), &font.char_width);
            try r.expectHashBytes(1, gl.text.items);
            // The fixture's engine names the font texture 7.
            font.font_texture_name = 7;
        } else if (r.is("getStringWidth")) {
            try r.expect(i32, 0, font.getStringWidth(string(r.args[0], &buf)));
        } else if (r.is("drawString")) {
            font.drawString(string(r.args[0], &buf), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3));
            try r.expectHashBytes(0, gl.text.items);
        } else if (r.is("drawStringWithShadow")) {
            font.drawStringWithShadow(string(r.args[0], &buf), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3));
            try r.expectHashBytes(0, gl.text.items);
        } else if (r.is("renderString")) {
            font.renderString(string(r.args[0], &buf), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(bool, 4));
            try r.expectHashBytes(0, gl.text.items);
        } else if (r.is("func_27277_a")) {
            try r.expect(i32, 0, font.func_27277_a(string(r.args[0], &buf), r.arg(i32, 1)));
        } else if (r.is("func_27278_a")) {
            font.func_27278_a(string(r.args[0], &buf), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4));
            try r.expectHashBytes(0, gl.text.items);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
