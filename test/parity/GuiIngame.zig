const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Gui = mc.GuiIngame;

// The font of the fixture generator.
fn width(s: []const u8) i32 {
    var w: i32 = 0;
    var it = (std.unicode.Utf8View.initUnchecked(s)).iterator();
    while (it.nextCodepoint()) |c| {
        if (c != '~') w += @intCast(2 + c % 9 + @as(u21, if (c == 'W') 300 else 0));
    }
    return w;
}

fn expectState(gpa: std.mem.Allocator, r: *const fixture.Record, gui: *const Gui) !void {
    const lines = gui.chat_message_list.items;
    try r.expect(i32, 0, @intCast(lines.len));
    var text: std.ArrayList(u8) = .empty;
    defer text.deinit(gpa);
    var counters: [64]i32 = undefined;
    for (lines, 0..) |line, i| {
        counters[i] = line.update_counter;
        try text.appendSlice(gpa, line.message);
        try text.append(gpa, '\n');
    }
    try r.expectHashBytes(1, text.items);
    var expected: [64]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[2], &expected), counters[0..lines.len]);
    try r.expect(i32, 3, gui.update_counter);
    try std.testing.expectEqualStrings(r.rets[4]["s:".len..], gui.record_playing);
    try r.expect(i32, 5, gui.record_playing_up_for);
    try r.expect(bool, 6, gui.field_22065_l);
}

test "the chat log, record message and tick are those of b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    // Draws nothing here (no GL yet), but must compile.
    _ = &Gui.renderGameOverlay;

    var minecraft: mc.Minecraft = .{ .gpa = gpa };
    minecraft.font_renderer.measure = &width;
    var gui: Gui = .init(&minecraft);
    defer gui.deinit();

    var it = fixture.iter(@embedFile("fixtures/GuiIngame.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            gui.deinit();
            gui = .init(&minecraft);
        } else if (r.is("updateTick")) {
            gui.updateTick();
        } else if (r.is("clear")) {
            gui.clearChatMessages();
        } else if (r.is("look")) {
            // Nothing happened on the Java side either.
        } else if (r.is("record")) {
            gui.setRecordPlayingMessage(r.args[0]["s:".len..]);
        } else if (r.is("translate")) {
            gui.addChatMessageTranslate(r.args[0]["s:".len..]);
        } else if (r.is("add")) {
            gui.addChatMessage(r.args[0]["s:".len..]);
        } else if (r.is("hsb")) {
            try r.expect(i32, 0, Gui.hsbToRgb(r.arg(f32, 0), r.arg(f32, 1), r.arg(f32, 2)));
            continue;
        } else {
            try cov.skip(gpa, &rec);
            continue;
        }
        try expectState(gpa, r, &gui);
    }
    try cov.finish();
}
