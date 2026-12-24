const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

test "the session and its block list are those of b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    const Block = mc.Block;
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.opaqueCubeLookup = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightOpacity = @splat(0);
    Block.canBlockGrass = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();
    mc.Session.clinit();

    var it = fixture.iter(@embedFile("fixtures/Session.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            const session = mc.Session.init(r.args[0]["s:".len..], r.args[1]["s:".len..]);
            try std.testing.expectEqualStrings(r.rets[0]["s:".len..], session.username);
            try std.testing.expectEqualStrings(r.rets[1]["s:".len..], session.session_id);
            try r.expect(bool, 2, session.mp_pass_parameter == null);
        } else if (r.is("registeredBlocksList")) {
            var buf: [64]i32 = undefined;
            const expected = fixture.parseArray(i32, r.rets[0], &buf);
            var ids: [mc.Session.registeredBlocksList.len]i32 = undefined;
            for (mc.Session.registeredBlocksList, &ids) |block, *id| id.* = block.block_id;
            try std.testing.expectEqualSlices(i32, expected, &ids);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
