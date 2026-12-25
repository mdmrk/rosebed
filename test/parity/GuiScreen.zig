const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Screen = mc.GuiScreen;
const Button = mc.GuiButton;

fn selected(screen: *const Screen) i32 {
    return if (screen.selected_button) |b| b.id else -1;
}

test "screens press and release their buttons as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var sounds: mc.SoundManager = .init(gpa);
    defer sounds.deinit();
    var game: mc.Minecraft = .{ .gpa = gpa, .snd_manager = &sounds };
    var screen: Screen = .init();
    defer screen.deinit(gpa);
    var buttons: [8]Button = undefined;
    var stale: Button = .init(99, 0, 0, "");

    var it = fixture.iter(@embedFile("fixtures/GuiScreen.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("screen")) {
            screen.deinit(gpa);
            screen = .init();
            try screen.control_list.append(gpa, &stale);
            try screen.setWorldAndResolution(&game, r.arg(i32, 0), r.arg(i32, 1));
            try r.expect(i32, 0, screen.width);
            try r.expect(i32, 1, screen.height);
            try r.expect(i32, 2, @intCast(screen.control_list.items.len));
            try r.expect(i32, 3, selected(&screen));
        } else if (r.is("button")) {
            const button = &buttons[@intCast(r.arg(i32, 0))];
            button.* = .initSized(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4), "");
            button.enabled = r.arg(bool, 5);
            try screen.control_list.append(gpa, button);
        } else if (r.is("click")) {
            try screen.mouseClicked(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
            try r.expect(i32, 0, selected(&screen));
        } else if (r.is("release")) {
            try screen.mouseMovedOrUp(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
            try r.expect(i32, 0, selected(&screen));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
