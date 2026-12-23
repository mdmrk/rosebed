const std = @import("std");

const PlayerController = @import("mc").PlayerController;
const PlayerControllerSP = @import("mc").PlayerControllerSP;

const fixture = @import("fixture.zig");

test "the state-free answers of both controllers match b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var base = PlayerController.init(undefined);
    var sp = PlayerControllerSP.init(undefined);
    var it = fixture.iter(@embedFile("fixtures/PlayerController.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("getBlockReachDistance")) {
            try r.expect(f32, 0, base.getBlockReachDistance());
        } else if (r.is("shouldDrawHUD")) {
            try r.expect(bool, 0, base.shouldDrawHUD());
        } else if (r.is("getReachDistance")) {
            try r.expect(f32, 0, sp.getBlockReachDistance());
        } else if (r.is("afterReset")) {
            sp.resetBlockRemoving();
            try r.expect(f32, 0, sp.getBlockReachDistance());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
