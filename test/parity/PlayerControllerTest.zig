const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Block = mc.Block;
const Controller = mc.PlayerControllerTest;
const Player = mc.EntityPlayer;

test "the test controller fills the hotbar as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    mc.Material.clinit();
    mc.Blocks.clinit();
    mc.Session.clinit();

    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var game: mc.Minecraft = .{};
    var controller: Controller = .init(&game);

    var it = fixture.iter(@embedFile("fixtures/PlayerControllerTest.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            try r.expect(bool, 0, controller.base.field_1064_b);
            try r.expect(bool, 1, controller.shouldDrawHUD());
        } else if (r.is("fill")) {
            const same = r.arg(bool, 0);
            var mine_buf: [9]i32 = undefined;
            var theirs_buf: [9]i32 = undefined;
            const mine = fixture.parseArray(i32, r.args[1], &mine_buf);
            const theirs = fixture.parseArray(i32, r.args[2], &theirs_buf);
            var own: Player = .{};
            own.base.base.gpa = arena.allocator();
            var other: Player = .{};
            other.base.base.gpa = arena.allocator();
            var stacks: [18]mc.ItemStack = undefined;
            for (0..9) |i| {
                if (mine[i] > 0) {
                    stacks[i] = .init(280, mine[i], 3);
                    own.inventory.main_inventory[i] = &stacks[i];
                }
                if (!same and theirs[i] > 0) {
                    stacks[9 + i] = .init(280, theirs[i], 0);
                    other.inventory.main_inventory[i] = &stacks[9 + i];
                }
            }
            game.the_player = &own;
            controller.func_6473_b(if (same) &own else &other);
            var result: [27]i32 = @splat(0);
            for (0..9) |i| {
                const stack = own.inventory.main_inventory[i] orelse continue;
                result[i * 3 ..][0..3].* = .{ stack.item_id, stack.stack_size, stack.item_damage };
            }
            var expected: [27]i32 = undefined;
            try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &expected), &result);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
