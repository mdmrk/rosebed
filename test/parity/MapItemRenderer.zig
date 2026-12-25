const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");
const gl = @import("gl_log.zig");

test "maps are coloured and drawn as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    gl.start();
    defer gl.stop();

    mc.MapColor.clinit();
    var settings: mc.GameSettings = .initEmpty();
    var engine: mc.Minecraft.RenderEngine = .{ .hooks = &gl.engine_hooks };
    var font: mc.FontRenderer = try .init(gpa, &settings, "/font/default.png", &engine);
    defer font.deinit();
    var renderer: mc.MapItemRenderer = .init(&font, &settings, &engine);
    // The names the fixture's engine gives out.
    font.font_texture_name = 7;
    renderer.field_28158_b = 7;

    var it = fixture.iter(@embedFile("fixtures/MapItemRenderer.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("func_28157_a")) {
            settings.anaglyph = r.arg(bool, 0);
            var name: [16]u8 = undefined;
            const data: *mc.MapData = try .init(gpa, try std.fmt.bufPrint(&name, "map_{d}", .{r.arg(i32, 1)}));
            defer data.destroy();
            const step: usize = @intCast(r.arg(i32, 2));
            const start: usize = @intCast(r.arg(i32, 3));
            for (data.colors, 0..) |*c, i| c.* = @intCast(@as(i32, @intCast((i * step + start) % 59)) - 3);
            var buf: [64]i8 = undefined;
            const markers = fixture.parseArray(i8, r.args[4], &buf);
            var i: usize = 0;
            while (i < markers.len) : (i += 4) {
                try data.coords.append(gpa, .init(data, markers[i], markers[i + 1], markers[i + 2], markers[i + 3]));
            }
            gl.text.clearRetainingCapacity();
            renderer.func_28157_a(null, &engine, data);
            var pixels: [65536]u8 = undefined;
            for (renderer.field_28159_a, 0..) |p, k| std.mem.writeInt(i32, pixels[k * 4 ..][0..4], p, .big);
            try r.expectHashBytes(0, &pixels);
            try r.expectHashBytes(1, gl.text.items);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
