const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

// The GL, input and image classes of this unit have no fixture; this makes them compile.
comptime {
    for (.{ "init", "func_27100_a", "func_27099_b", "drawRect", "drawGradientRect", "drawCenteredString", "drawString", "drawTexturedModalRect" }) |name| _ = &@field(mc.Gui, name);
    for (.{ "init", "grabMouseCursor", "ungrabMouseCursor", "mouseXYChange" }) |name| _ = &@field(mc.MouseHelper, name);
    for (.{ "clinit", "init", "saveScreenshot" }) |name| _ = &@field(mc.ScreenShotHelper, name);
}

test "the mouse smoothing is that of b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var filter: mc.MouseFilter = .init();
    var it = fixture.iter(@embedFile("fixtures/MouseFilter.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            filter = .init();
        } else if (r.is("func_22386_a")) {
            try r.expect(f32, 0, filter.func_22386_a(r.arg(f32, 0), r.arg(f32, 1)));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
