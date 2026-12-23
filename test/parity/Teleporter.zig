const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Block = mc.Block;
const Entity = mc.Entity;
const World = mc.World;

const gpa = std.testing.allocator;

const FakeWorld = struct {
    world: World,
    mode: i32,
    cx: i32,
    cz: i32,
    portals: []const i32,
    edits: std.AutoHashMapUnmanaged([3]i32, i32) = .empty,
    log: std.ArrayList(u8) = .empty,

    fn from(p: *anyopaque) *FakeWorld {
        return @ptrCast(@alignCast(p));
    }

    fn base(w: *const FakeWorld, x: i32, y: i32, z: i32) i32 {
        if (y < 0) return 7;
        var i: usize = 0;
        while (i < w.portals.len) : (i += 3) {
            if (w.portals[i] == x and w.portals[i + 1] == y and w.portals[i + 2] == z) return 90;
        }
        return switch (w.mode) {
            0 => @intFromBool(y < 60 + @mod((x >> 3) * 5 + (z >> 3) * 3, 9)),
            1 => 1,
            // 1-wide corridors: only the second, narrower search finds room in them.
            2 => @intFromBool(!(z == w.cz + 3 and y > 40 and y < 45)),
            3 => @intFromBool(!(x == w.cx - 5 and y > 90 and y < 95)),
            4 => if (y < 50) 9 else 0,
            else => @intFromBool(y < 64 or y > 100 and @mod(x * 31 + y * 17 + z * 13, 11) == 0),
        };
    }

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const w = from(p);
        if (w.edits.count() != 0) {
            if (w.edits.get(.{ x, y, z })) |id| return id;
        }
        return w.base(x, y, z);
    }

    fn setBlockWithNotify(p: *anyopaque, x: i32, y: i32, z: i32, id: i32) bool {
        const w = from(p);
        w.log.print(gpa, "s {d} {d} {d} {d} {};", .{ x, y, z, id, w.world.editing_blocks }) catch @panic("oom");
        w.edits.put(gpa, .{ x, y, z }, id) catch @panic("oom");
        return true;
    }

    fn notify(p: *anyopaque, x: i32, y: i32, z: i32, id: i32) void {
        from(p).log.print(gpa, "n {d} {d} {d} {d};", .{ x, y, z, id }) catch @panic("oom");
    }
};

fn expectState(r: *const fixture.Record, e: *const Entity) !void {
    const doubles = [_]f64{ e.pos_x, e.pos_y, e.pos_z, e.prev_pos_y, e.last_tick_pos_y, e.motion_x, e.motion_y, e.motion_z };
    for (doubles, 3..) |v, i| try r.expect(f64, i, v);
    try r.expect(f32, 11, e.rotation_yaw);
    try r.expect(f32, 12, e.rotation_pitch);
    try r.expect(f64, 13, e.bounding_box.min_x);
    try r.expect(f64, 14, e.bounding_box.min_y);
    try r.expect(f64, 15, e.bounding_box.max_z);
}

test "portals are found and built like the real game's" {
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();

    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = FakeWorld.getBlockId;
    vtable.setBlockWithNotify = FakeWorld.setBlockWithNotify;
    vtable.notifyBlocksOfNeighborChange = FakeWorld.notify;

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/Teleporter.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        const x = r.arg(f64, 1);
        const y = r.arg(f64, 2);
        const z = r.arg(f64, 3);
        var portal_buf: [32]i32 = undefined;
        var w: FakeWorld = .{
            .world = .{ .rand = .init(0) },
            .mode = r.arg(i32, 0),
            .cx = @intFromFloat(@floor(x)),
            .cz = @intFromFloat(@floor(z)),
            .portals = fixture.parseArray(i32, r.args[7], &portal_buf),
        };
        defer w.edits.deinit(gpa);
        defer w.log.deinit(gpa);
        w.world.hooks = .{ .ptr = &w, .vtable = &vtable };

        var e: Entity = .{ .y_offset = r.arg(f32, 5) };
        e.setPosition(x, y, z);
        e.rotation_yaw = r.arg(f32, 4);
        e.rotation_pitch = 12.0;
        e.motion_x = 1.0;
        e.motion_y = -2.0;
        e.motion_z = 0.5;
        var t: mc.Teleporter = .init();
        t.field_4232_a.setSeed(r.arg(i64, 6));

        var result = true;
        if (r.is("create")) {
            result = t.func_4108_c(&w.world, &e);
        } else if (r.is("travel")) {
            t.func_4107_a(&w.world, &e);
        } else if (r.is("find")) {
            result = t.func_4106_b(&w.world, &e);
        } else {
            try cov.skip(gpa, &rec);
            continue;
        }
        try r.expect(bool, 0, result);
        try r.expectHashBytes(1, w.log.items);
        try r.expect(i32, 2, t.field_4232_a.nextIntBound(1000));
        try expectState(r, &e);
    }
    try cov.finish();
}
