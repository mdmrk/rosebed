const std = @import("std");

const oop = @import("java").oop;
const mc = @import("mc");
const NBTTagCompound = mc.NBTTagCompound;
const TileEntity = mc.TileEntity;
const TileEntityPiston = mc.TileEntityPiston;

const fixture = @import("fixture.zig");

test "tile entity NBT, ids, loading and accessors match b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var te: TileEntity = .init();
    var loaded: ?*TileEntity = null;
    defer if (loaded) |l| l.destroy(gpa);
    var it = fixture.iter(@embedFile("fixtures/TileEntity.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("init")) {
            try r.expect(i32, 0, te.x_coord);
            try r.expect(i32, 1, te.y_coord);
            try r.expect(i32, 2, te.z_coord);
            try r.expect(bool, 3, te.func_31006_g());
        } else if (r.is("noWorld")) {
            te.updateEntity();
            te.onInventoryChanged();
            try r.expect(i32, 0, te.x_coord);
            try r.expect(bool, 1, te.func_31006_g());
        } else if (r.is("readFromNBT")) {
            const tag = try NBTTagCompound.init(gpa);
            defer tag.destroy();
            const mask = r.arg(i32, 0);
            if ((mask & 1) != 0) try tag.setInteger("x", r.arg(i32, 1));
            if ((mask & 2) != 0) try tag.setInteger("y", r.arg(i32, 2));
            if ((mask & 4) != 0) try tag.setInteger("z", r.arg(i32, 3));
            te.readFromNBT(tag);
            try r.expect(i32, 0, te.x_coord);
            try r.expect(i32, 1, te.y_coord);
            try r.expect(i32, 2, te.z_coord);
        } else if (r.is("getDistanceFrom")) {
            try r.expect(f64, 0, te.getDistanceFrom(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2)));
        } else if (r.is("func_31005_i")) {
            te.func_31005_i();
            try r.expect(bool, 0, te.func_31006_g());
        } else if (r.is("func_31004_j")) {
            te.func_31004_j();
            try r.expect(bool, 0, te.func_31006_g());
        } else if (r.is("writeToNBT")) {
            // The base method alone: the subclasses that add their own data are other units.
            var sub: TileEntity = .{
                .kind = @fromBackingInt(@intCast(r.arg(i32, 0))),
                .x_coord = r.arg(i32, 1),
                .y_coord = r.arg(i32, 2),
                .z_coord = r.arg(i32, 3),
            };
            const tag = try NBTTagCompound.init(gpa);
            defer tag.destroy();
            sub.writeToNBT(tag);
            try r.expect([]const u8, 0, tag.getString("id"));
            try r.expect(i32, 1, tag.getInteger("x"));
            try r.expect(i32, 2, tag.getInteger("y"));
            try r.expect(i32, 3, tag.getInteger("z"));
        } else if (r.is("createAndLoadEntity")) {
            if (loaded) |l| l.destroy(gpa);
            loaded = null;
            const tag = try NBTTagCompound.init(gpa);
            defer tag.destroy();
            try tag.setString("id", r.arg([]const u8, 0));
            try tag.setInteger("x", r.arg(i32, 1));
            try tag.setInteger("y", r.arg(i32, 2));
            try tag.setInteger("z", r.arg(i32, 3));
            try tag.setInteger("blockId", r.arg(i32, 4));
            try tag.setInteger("blockData", r.arg(i32, 5));
            try tag.setInteger("facing", r.arg(i32, 6));
            try tag.setFloat("progress", r.arg(f32, 7));
            try tag.setBoolean("extending", r.arg(bool, 8));
            loaded = TileEntity.createAndLoadEntity(gpa, tag);
            try r.expect(bool, 0, loaded == null);
        } else if (r.is("loaded")) {
            const base = loaded.?;
            const p = oop.cast(TileEntityPiston, base);
            try r.expect(i32, 0, base.x_coord);
            try r.expect(i32, 1, base.y_coord);
            try r.expect(i32, 2, base.z_coord);
            try r.expect(i32, 3, p.getStoredBlockID());
            try r.expect(i32, 4, oop.virtual(TileEntity, "getBlockMetadata", base, .{}));
            try r.expect(i32, 5, p.func_31009_d());
            try r.expect(bool, 6, p.func_31015_b());
            try r.expect(f32, 7, p.func_31008_a(0.0));
            const written = try NBTTagCompound.init(gpa);
            defer written.destroy();
            oop.virtual(TileEntity, "writeToNBT", base, .{written});
            try r.expect([]const u8, 8, written.getString("id"));
            try r.expect(i32, 9, written.getInteger("x"));
            try r.expect(i32, 10, written.getInteger("blockId"));
            try r.expect(f32, 11, written.getFloat("progress"));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
