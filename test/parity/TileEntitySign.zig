const std = @import("std");

const mc = @import("mc");
const NBTBase = mc.NBTBase;
const NBTTagCompound = mc.NBTTagCompound;
const TileEntitySign = mc.TileEntitySign;

const fixture = @import("fixture.zig");

// The fixture gives strings as Java chars.
fn string(arena: std.mem.Allocator, token: []const u8) ![]u8 {
    var buf: [64]i32 = undefined;
    const chars = fixture.parseArray(i32, token, &buf);
    var units: [64]u16 = undefined;
    for (chars, units[0..chars.len]) |c, *unit| unit.* = std.mem.nativeToLittle(u16, @intCast(c));
    return std.unicode.wtf16LeToWtf8Alloc(arena, units[0..chars.len]);
}

test "sign text and NBT match b1.7.3" {
    const gpa = std.testing.allocator;
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var te: *TileEntitySign = undefined;
    var it = fixture.iter(@embedFile("fixtures/TileEntitySign.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            te = try TileEntitySign.init(arena);
            try r.expect(i32, 0, te.line_being_edited);
            try r.expect(i32, 1, @intCast(te.sign_text.len));
            for (te.sign_text) |line| try r.expect([]const u8, 2, line);
        } else if (r.is("read")) {
            const tag = try NBTTagCompound.init(arena);
            try tag.setInteger("x", r.arg(i32, 0));
            const keys = [4][]const u8{ "Text1", "Text2", "Text3", "Text4" };
            for (keys, 0..) |key, line| {
                if (r.arg(bool, 1 + line * 2)) try tag.setString(key, try string(arena, r.args[2 + line * 2]));
            }
            te.readFromNBT(tag);
            try r.expect(i32, 0, te.base.x_coord);
            for (te.sign_text, 1..) |line, i| try std.testing.expectEqualStrings(try string(arena, r.rets[i]), line);
        } else if (r.is("write")) {
            const tag = try NBTTagCompound.init(arena);
            te.writeToNBT(tag);
            var bytes: std.Io.Writer.Allocating = .init(arena);
            try NBTBase.writeTag(&tag.base, &bytes.writer);
            try r.expectHashBytes(0, bytes.written());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}

test "the editable flag of a sign matches the b1.7.3 server" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    const te = try TileEntitySign.init(gpa);
    defer gpa.destroy(te);
    var it = fixture.iter(@embedFile("fixtures/TileEntitySign.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            try r.expect(bool, 0, te.getIsEditAble());
        } else if (r.is("set")) {
            te.setEditable(r.arg(bool, 0));
            try r.expect(bool, 0, te.getIsEditAble());
        } else if (r.is("read")) {
            const tag = try NBTTagCompound.init(gpa);
            defer tag.destroy();
            te.readFromNBT(tag);
            try r.expect(bool, 0, te.getIsEditAble());
            for (te.sign_text) |line| gpa.free(line);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
