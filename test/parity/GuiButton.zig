const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Button = mc.GuiButton;

test "buttons hover and take clicks as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var game: mc.Minecraft = .{};
    var button: Button = .init(0, 0, 0, "");

    var it = fixture.iter(@embedFile("fixtures/GuiButton.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new") or r.is("newSized")) {
            button = if (r.is("new"))
                .init(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), "a")
            else
                .initSized(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4), "b");
            try r.expect(i32, 0, button.width);
            try r.expect(i32, 1, button.height);
            try r.expect(bool, 2, button.enabled);
            try r.expect(bool, 3, button.enabled2);
        } else if (r.is("getHoverState")) {
            button.enabled = r.arg(bool, 0);
            try r.expect(i32, 0, button.getHoverState(r.arg(bool, 1)));
        } else if (r.is("mousePressed")) {
            try r.expect(bool, 0, try button.mousePressed(&game, r.arg(i32, 0), r.arg(i32, 1)));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
