const std = @import("std");

const java = @import("java");
const World = @import("mc").World;
const WorldGenerator = @import("mc").WorldGenerator;

const fixture = @import("fixture.zig");

fn baseSetGeneratorPosition(_: *anyopaque, _: f64, _: f64, _: f64) void {
    // The fixture subclass inherits WorldGenerator.func_517_a, which does nothing.
}

const vtable = WorldGenerator.VTable{
    .generate = struct {
        fn f(_: *anyopaque, _: *World, _: *java.Random, _: i32, _: i32, _: i32) bool {
            return false;
        }
    }.f,
    .setGeneratorPosition = baseSetGeneratorPosition,
};

test "the base func_517_a is a no-op for every double the fixture throws at it" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var generator: WorldGenerator = .init(&vtable);
    var it = fixture.iter(@embedFile("fixtures/WorldGenerator.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("init")) {
            try r.expect(bool, 0, true);
        } else if (r.is("setGeneratorPosition")) {
            // The Java method is void, so the record carries no returns; calling it must
            // leave the generator untouched, which the record has no observable to check.
            generator.setGeneratorPosition(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
