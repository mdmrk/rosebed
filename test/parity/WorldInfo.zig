const std = @import("std");

const java = @import("java");
const mc = @import("mc");
const WorldInfo = mc.WorldInfo;
const NBTTagCompound = mc.NBTTagCompound;

const fixture = @import("fixture.zig");

var buffer: [8192]i8 = undefined;

fn bytesArg(token: []const u8) []const u8 {
    return std.mem.sliceAsBytes(fixture.parseArray(i8, token, &buffer));
}

fn readCompound(gpa: std.mem.Allocator, bytes: []const u8) !*NBTTagCompound {
    var reader: std.Io.Reader = .fixed(bytes);
    const tag = try mc.NBTBase.readTag(gpa, &reader);
    return java.oop.cast(NBTTagCompound, tag);
}

fn expectTag(gpa: std.mem.Allocator, expected: []const u8, tag: *NBTTagCompound) !void {
    defer tag.destroy();
    try tag.setLong("LastPlayed", 0);
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try mc.NBTBase.writeTag(&tag.base, &out.writer);
    try std.testing.expectEqualSlices(u8, bytesArg(expected), out.written());
}

test "world infos are read, changed and written as b1.7.3 does" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var info: WorldInfo = try .initSeed(gpa, 0, "");
    defer info.deinit();

    var it = fixture.iter(@embedFile("fixtures/WorldInfo.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("read")) {
            const tag = try readCompound(gpa, bytesArg(r.args[0]));
            defer tag.destroy();
            const next: WorldInfo = try .init(gpa, tag);
            info.deinit();
            info = next;
        } else if (r.is("initSeed")) {
            const next: WorldInfo = try .initSeed(gpa, r.arg(i64, 0), bytesArg(r.args[1]));
            info.deinit();
            info = next;
        } else if (r.is("copy")) {
            const next: WorldInfo = try .initCopy(gpa, &info);
            info.deinit();
            info = next;
        } else if (r.is("getters")) {
            try r.expect(i64, 0, info.getRandomSeed());
            try r.expect(i32, 1, info.getSpawnX());
            try r.expect(i32, 2, info.getSpawnY());
            try r.expect(i32, 3, info.getSpawnZ());
            try r.expect(i64, 4, info.getWorldTime());
            try r.expect(i64, 5, info.getLastTimePlayed());
            try r.expect(i64, 6, info.getSizeOnDisk());
            try r.expect(i32, 7, info.getDimension());
            try r.expect(i32, 8, info.getSaveVersion());
            try r.expect(bool, 9, info.getRaining());
            try r.expect(i32, 10, info.getRainTime());
            try r.expect(bool, 11, info.getThundering());
            try r.expect(i32, 12, info.getThunderTime());
            try std.testing.expectEqualStrings(bytesArg(r.rets[13]), info.getWorldName());
            try r.expect(bool, 14, info.getPlayerNBTTagCompound() != null);
        } else if (r.is("getNBTTagCompound")) {
            try expectTag(gpa, r.rets[0], try info.getNBTTagCompound(gpa, io));
        } else if (r.is("getNBTTagCompoundWithPlayer")) {
            try expectTag(gpa, r.rets[0], try info.getNBTTagCompoundWithPlayer(gpa, io, &.{}));
        } else if (r.is("set")) {
            const a = r.arg(i32, 0);
            const b = r.arg(i32, 1);
            const c = r.arg(i32, 2);
            info.setSpawnX(a);
            info.setSpawnY(b);
            info.setSpawnZ(c);
            info.setWorldTime(r.arg(i64, 3));
            info.setSizeOnDisk(r.arg(i64, 4));
            try info.setWorldName(bytesArg(r.args[5]));
            info.setSaveVersion(b);
            info.setRaining((a & 1) != 0);
            info.setRainTime(c);
            info.setThundering((b & 1) != 0);
            info.setThunderTime(a);
        } else if (r.is("setSpawn")) {
            info.setSpawn(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
        } else if (r.is("setPlayer")) {
            info.setPlayerNBTTagCompound(try readCompound(gpa, bytesArg(r.args[0])));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
