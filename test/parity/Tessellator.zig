const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Tessellator = mc.Tessellator;

// What the last draw handed to GL: the uploaded bytes are its vertex pointer.
var upload: []const u8 = &.{};

fn sink(call: Tessellator.GL11.Call) void {
    switch (call) {
        .vertex_pointer => |p| upload = p.data,
        else => {},
    }
}

test "vertices are packed as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    Tessellator.GL11.sink = sink;
    defer Tessellator.GL11.sink = null;

    var t: Tessellator = try .init(gpa, 64);
    defer t.deinit(gpa);
    // The Java upload of the step being replayed, recorded ahead of the call that made it.
    var expected_upload: ?fixture.Record = null;

    var it = fixture.iter(@embedFile("fixtures/Tessellator.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            t.deinit(gpa);
            t = try .init(gpa, r.arg(i32, 0));
        } else if (r.is("upload")) {
            expected_upload = rec;
            upload = &.{};
        } else if (r.is("startDrawingQuads")) {
            t.startDrawingQuads();
        } else if (r.is("startDrawing")) {
            t.startDrawing(r.arg(i32, 0));
        } else if (r.is("draw")) {
            upload = &.{};
            t.draw();
            try checkUpload(&expected_upload, r.ret(bool, 0));
        } else if (r.is("setTextureUV")) {
            t.setTextureUV(r.arg(f64, 0), r.arg(f64, 1));
        } else if (r.is("setColorOpaque_F")) {
            t.setColorOpaque_F(r.arg(f32, 0), r.arg(f32, 1), r.arg(f32, 2));
        } else if (r.is("setColorRGBA_F")) {
            t.setColorRGBA_F(r.arg(f32, 0), r.arg(f32, 1), r.arg(f32, 2), r.arg(f32, 3));
        } else if (r.is("setColorOpaque")) {
            t.setColorOpaque(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
        } else if (r.is("setColorRGBA")) {
            t.setColorRGBA(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3));
        } else if (r.is("setColorOpaque_I")) {
            t.setColorOpaque_I(r.arg(i32, 0));
        } else if (r.is("setColorRGBA_I")) {
            t.setColorRGBA_I(r.arg(i32, 0), r.arg(i32, 1));
        } else if (r.is("disableColor")) {
            t.disableColor();
        } else if (r.is("setNormal")) {
            t.setNormal(r.arg(f32, 0), r.arg(f32, 1), r.arg(f32, 2));
        } else if (r.is("setTranslationD")) {
            t.setTranslationD(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
        } else if (r.is("setTranslationF")) {
            t.setTranslationF(r.arg(f32, 0), r.arg(f32, 1), r.arg(f32, 2));
        } else if (r.is("addVertex")) {
            upload = &.{};
            t.addVertex(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            try checkUpload(&expected_upload, r.ret(bool, 0));
        } else if (r.is("addVertexWithUV")) {
            upload = &.{};
            t.addVertexWithUV(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f64, 3), r.arg(f64, 4));
            try checkUpload(&expected_upload, r.ret(bool, 0));
        } else if (r.is("refused")) {
            // Java throws an exception that nothing catches; the port panics with its text.
            const what = r.arg([]const u8, 0);
            const call: OutOfOrder = if (std.mem.eql(u8, what, "draw")) .draw else .{ .start = r.arg(i32, 1) };
            var buffer: [256]u8 = undefined;
            try expectSaid(&t, call, try std.fmt.bufPrint(&buffer, "panic: {s}\n", .{r.ret([]const u8, 0)}));
        } else if (r.is("complain")) {
            const normal: [3]f32 = .{ r.arg(f32, 0), r.arg(f32, 1), r.arg(f32, 2) };
            var buffer: [256]u8 = undefined;
            try expectSaid(&t, .{ .normal = normal }, try std.fmt.bufPrint(&buffer, "{s}\n", .{r.ret([]const u8, 0)}));
            t.setNormal(normal[0], normal[1], normal[2]);
        } else if (r.is("state")) {
            try r.expect(i32, 0, t.raw_buffer_index);
            try r.expect(i32, 1, t.vertex_count);
            try r.expect(i32, 2, t.added_vertices);
            try r.expect(i32, 3, t.color);
            try r.expect(bool, 4, t.has_color);
            try r.expect(bool, 5, t.has_texture);
            try r.expect(bool, 6, t.has_normals);
            try r.expect(i32, 7, t.normal);
            try r.expect(bool, 8, t.is_color_disabled);
            try r.expect(bool, 9, t.is_drawing);
            try r.expect(i32, 10, t.draw_mode);
        } else if (r.is("buffer")) {
            try r.expectHashBytes(0, std.mem.sliceAsBytes(t.raw_buffer[0..@intCast(t.raw_buffer_index)]));
            try r.expect(f64, 1, t.x_offset);
            try r.expect(f64, 2, t.y_offset);
            try r.expect(f64, 3, t.z_offset);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}

const OutOfOrder = union(enum) {
    draw,
    start: i32,
    normal: [3]f32,
};

/// Makes the call in a process of its own, since it may panic, and looks for `text` in what that prints.
fn expectSaid(t: *Tessellator, call: OutOfOrder, text: []const u8) !void {
    if (@import("builtin").os.tag != .linux) return;
    const linux = std.os.linux;
    var ends: [2]linux.fd_t = undefined;
    try std.testing.expectEqual(0, linux.pipe(&ends));
    const pid: linux.pid_t = @bitCast(@as(u32, @truncate(linux.fork())));
    if (pid == 0) {
        // No core dump of a panic that is expected.
        _ = linux.prctl(@backingInt(linux.PR.SET_DUMPABLE), 0, 0, 0, 0);
        _ = linux.dup2(ends[1], 2);
        _ = linux.close(ends[0]);
        _ = linux.close(ends[1]);
        std.testing.log_level = .debug;
        switch (call) {
            .draw => t.draw(),
            .start => |mode| t.startDrawing(mode),
            .normal => |n| t.setNormal(n[0], n[1], n[2]),
        }
        linux.exit_group(0);
    }
    _ = linux.close(ends[1]);
    try std.testing.expect(pid > 0);

    var said: [8192]u8 = undefined;
    var len: usize = 0;
    const found = while (len < said.len) {
        const n: isize = @bitCast(linux.read(ends[0], said[len..].ptr, said.len - len));
        if (n <= 0) break false;
        len += @intCast(n);
        if (std.mem.indexOf(u8, said[0..len], text) != null) break true;
    } else false;
    // The stack trace that follows a panic is slow, and nobody reads it.
    _ = linux.kill(pid, .KILL);
    _ = linux.close(ends[0]);
    var status: i32 = 0;
    _ = linux.waitpid(pid, &status, 0);
    if (!found) {
        std.debug.print("expected \"{s}\", but it said \"{s}\"\n", .{ text, said[0..len] });
        return error.TestUnexpectedResult;
    }
}

fn checkUpload(expected: *?fixture.Record, flushed: bool) !void {
    try std.testing.expectEqual(flushed, expected.* != null);
    if (expected.*) |*e| {
        try e.expect(i32, 0, @intCast(upload.len));
        try e.expectHashBytes(1, upload);
        expected.* = null;
    } else try std.testing.expectEqual(0, upload.len);
}
