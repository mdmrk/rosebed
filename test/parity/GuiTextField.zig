const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Field = mc.GuiTextField;

fn expectState(r: *const fixture.Record, field: *const Field) !void {
    var expected: [256]i32 = undefined;
    var actual: [256]i32 = undefined;
    for (field.text.items, actual[0..field.text.items.len]) |unit, *out| out.* = unit;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &expected), actual[0..field.text.items.len]);
    try r.expect(bool, 1, field.is_focused);
    try r.expect(i32, 2, field.cursor_counter);
}

test "text fields take keys and clicks as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var screen: mc.GuiScreen = .init();
    var font: mc.Gui.FontRenderer = .{};
    var field: ?Field = null;
    defer if (field) |*f| f.deinit();

    var it = fixture.iter(@embedFile("fixtures/GuiTextField.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            if (field) |*f| f.deinit();
            field = try .init(gpa, &screen, &font, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.args[4]["s:".len..]);
        } else if (r.is("type")) {
            try field.?.textboxKeyTyped(@intCast(r.arg(i32, 0)), r.arg(i32, 1));
        } else if (r.is("click")) {
            field.?.mouseClicked(r.arg(i32, 0), r.arg(i32, 1), 0);
        } else if (r.is("focus")) {
            field.?.setFocused(r.arg(bool, 0));
        } else if (r.is("cursor")) {
            field.?.updateCursorCounter();
        } else if (r.is("max")) {
            field.?.setMaxStringLength(r.arg(i32, 0));
        } else if (r.is("enable")) {
            field.?.is_enabled = r.arg(bool, 0);
        } else if (r.is("set")) {
            try field.?.setText(r.args[0]["s:".len..]);
        } else {
            try cov.skip(gpa, &rec);
            continue;
        }
        try expectState(r, &field.?);
    }
    try cov.finish();
}
