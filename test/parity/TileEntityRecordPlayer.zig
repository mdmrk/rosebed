const std = @import("std");

const mc = @import("mc");
const NBTBase = mc.NBTBase;
const NBTTagCompound = mc.NBTTagCompound;
const TileEntityRecordPlayer = mc.TileEntityRecordPlayer;

const fixture = @import("fixture.zig");

test "record player NBT matches b1.7.3" {
    const gpa = std.testing.allocator;
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var te: *TileEntityRecordPlayer = undefined;
    var it = fixture.iter(@embedFile("fixtures/TileEntityRecordPlayer.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            te = try TileEntityRecordPlayer.init(arena.allocator());
            try r.expect(i32, 0, te.record);
        } else if (r.is("read")) {
            const tag = try NBTTagCompound.init(arena.allocator());
            try tag.setInteger("x", r.arg(i32, 0));
            try tag.setInteger("y", r.arg(i32, 1));
            try tag.setInteger("z", r.arg(i32, 2));
            if (r.arg(bool, 3)) try tag.setInteger("Record", r.arg(i32, 4));
            te.readFromNBT(tag);
            try r.expect(i32, 0, te.base.x_coord);
            try r.expect(i32, 1, te.base.y_coord);
            try r.expect(i32, 2, te.base.z_coord);
            try r.expect(i32, 3, te.record);
        } else if (r.is("write")) {
            const tag = try NBTTagCompound.init(arena.allocator());
            te.writeToNBT(tag);
            var bytes: std.Io.Writer.Allocating = .init(arena.allocator());
            try NBTBase.writeTag(&tag.base, &bytes.writer);
            try r.expectHashBytes(0, bytes.written());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
