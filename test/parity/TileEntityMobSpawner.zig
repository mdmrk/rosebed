const std = @import("std");

const java = @import("java");
const mc = @import("mc");
const NBTBase = mc.NBTBase;
const NBTTagCompound = mc.NBTTagCompound;
const TileEntityMobSpawner = mc.TileEntityMobSpawner;
const World = mc.World;

const fixture = @import("fixture.zig");

test "mob spawner fields, NBT and delay match b1.7.3" {
    const gpa = std.testing.allocator;
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var te: *TileEntityMobSpawner = undefined;
    var it = fixture.iter(@embedFile("fixtures/TileEntityMobSpawner.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            te = try TileEntityMobSpawner.init(arena.allocator());
            try r.expect(i32, 0, te.delay);
            try r.expect([]const u8, 1, te.getMobID());
            try r.expect(f64, 2, te.yaw);
            try r.expect(f64, 3, te.yaw2);
        } else if (r.is("write")) {
            te.setMobID(r.arg([]const u8, 0));
            te.delay = r.arg(i32, 1);
            te.base.x_coord = r.arg(i32, 2);
            te.base.y_coord = r.arg(i32, 3);
            te.base.z_coord = r.arg(i32, 4);
            const tag = try NBTTagCompound.init(arena.allocator());
            te.writeToNBT(tag);
            var bytes: std.Io.Writer.Allocating = .init(arena.allocator());
            try NBTBase.writeTag(&tag.base, &bytes.writer);
            try r.expect([]const u8, 0, te.getMobID());
            try r.expectHashBytes(1, bytes.written());
        } else if (r.is("read")) {
            const mask = r.arg(i32, 0);
            const tag = try NBTTagCompound.init(arena.allocator());
            if ((mask & 1) != 0) try tag.setString("EntityId", r.arg([]const u8, 1));
            if ((mask & 2) != 0) try tag.setShort("Delay", java.int.i2s(r.arg(i32, 2)));
            te.readFromNBT(tag);
            try r.expect([]const u8, 0, te.getMobID());
            try r.expect(i32, 1, te.delay);
        } else if (r.is("updateDelay")) {
            var world: World = .{ .rand = .init(r.arg(i32, 0)) };
            te.base.world_obj = &world;
            defer te.base.world_obj = null;
            te.updateDelay();
            try r.expect(i32, 0, te.delay);
            te.updateDelay();
            try r.expect(i32, 1, te.delay);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
