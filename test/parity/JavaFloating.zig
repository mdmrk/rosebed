const std = @import("std");

const FloatingDecimal = @import("java").FloatingDecimal;

const fixture = @import("fixture.zig");

test "Double.toString and Float.toString print JDK 8's digits" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/JavaFloating.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const text = if (rec.is("Double.toString"))
            try FloatingDecimal.toString(gpa, rec.arg(f64, 0))
        else
            try FloatingDecimal.toString(gpa, rec.arg(f32, 0));
        defer gpa.free(text);
        std.testing.expectEqualStrings(rec.ret([]const u8, 0), text) catch |err| {
            std.debug.print("fixture line {d}: {s}\n", .{ rec.line, rec.args[0] });
            return err;
        };
    }
    try cov.finish();
}
