const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");
const gl = @import("gl_log.zig");

test "the sign draws as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    gl.start();
    defer gl.stop();

    var model: mc.SignModel = .init(gpa);
    var it = fixture.iter(@embedFile("fixtures/SignModel.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("func_887_a")) {
            gl.text.clearRetainingCapacity();
            model.renderSign();
            try r.expectHashBytes(0, gl.text.items);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
