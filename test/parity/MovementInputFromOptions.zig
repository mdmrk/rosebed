const std = @import("std");

const MovementInputFromOptions = @import("mc").MovementInputFromOptions;
const GameSettings = @import("mc").GameSettings;
const KeyBinding = @import("mc").KeyBinding;
const EntityPlayer = @import("mc").EntityPlayer;

const fixture = @import("fixture.zig");

fn expectState(r: *const fixture.Record, options: *MovementInputFromOptions, _: *EntityPlayer) !void {
    try r.expect(i32, 0, @bitCast(options.base.move_strafe));
    try r.expect(i32, 1, @bitCast(options.base.move_forward));
    try r.expect(i32, 2, @intFromBool(options.base.jump));
    try r.expect(i32, 3, @intFromBool(options.base.sneak));
    try r.expect(i32, 4, @intFromBool(options.base.field_1177_c));
}

test "movement keys, resets and the derived move state match b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var settings = GameSettings{
        .key_bind_forward = .{ .key_code = 0 },
        .key_bind_back = .{ .key_code = 1 },
        .key_bind_left = .{ .key_code = 2 },
        .key_bind_right = .{ .key_code = 3 },
        .key_bind_jump = .{ .key_code = 4 },
        .key_bind_sneak = .{ .key_code = 5 },
    };
    var options = MovementInputFromOptions.init(&settings);
    var player: EntityPlayer = .{};
    var it = fixture.iter(@embedFile("fixtures/MovementInputFromOptions.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("reset")) {
            options.base.resetKey();
            options.base.updatePlayerMoveStateVirtual(&player);
            try expectState(r, &options, &player);
        } else if (r.is("check")) {
            const code = r.arg(i32, 0);
            const pressed = r.arg(i32, 1) != 0;
            options.base.checkKey(code, pressed);
            options.base.updatePlayerMoveStateVirtual(&player);
            try expectState(r, &options, &player);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
