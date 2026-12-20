const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

fn expectName(r: *const fixture.Record, comptime E: type, value: E) !void {
    var buf: [32]u8 = undefined;
    var n: usize = 0;
    for (@tagName(value)) |c| if (c != '_') {
        buf[n] = c;
        n += 1;
    };
    var java_buf: [32]u8 = undefined;
    var m: usize = 0;
    for (r.ret([]const u8, 0)) |c| if (c != '_') {
        java_buf[m] = std.ascii.toLower(c);
        m += 1;
    };
    if (std.mem.eql(u8, buf[0..n], java_buf[0..m])) return;
    std.debug.print("parity mismatch at fixture line {d}: {s} tag {s} for java {s}\n", .{ r.line, r.method, @tagName(value), r.ret([]const u8, 0) });
    return error.ParityMismatch;
}

fn at(comptime E: type, r: *const fixture.Record) E {
    return E.values()[@intCast(r.arg(i32, 0))];
}

test "enum constants keep their ordinal order, names and fields" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/Enums.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("EnumArt")) {
            const e = at(mc.EnumArt, r);
            try expectName(r, mc.EnumArt, e);
            const f = e.fields();
            try r.expect([]const u8, 1, f.title);
            try r.expect(i32, 2, f.size_x);
            try r.expect(i32, 3, f.size_y);
            try r.expect(i32, 4, f.offset_x);
            try r.expect(i32, 5, f.offset_y);
        } else if (r.is("EnumArt.count")) {
            try r.expect(i32, 0, @intCast(mc.EnumArt.values().len));
        } else if (r.is("EnumArt.maxArtTitleLength")) {
            try r.expect(i32, 0, mc.EnumArt.max_art_title_length);
        } else if (r.is("EnumMobType")) {
            try expectName(r, mc.EnumMobType, at(mc.EnumMobType, r));
        } else if (r.is("EnumMobType.count")) {
            try r.expect(i32, 0, @intCast(mc.EnumMobType.values().len));
        } else if (r.is("EnumMovingObjectType")) {
            try expectName(r, mc.EnumMovingObjectType, at(mc.EnumMovingObjectType, r));
        } else if (r.is("EnumMovingObjectType.count")) {
            try r.expect(i32, 0, @intCast(mc.EnumMovingObjectType.values().len));
        } else if (r.is("EnumSkyBlock")) {
            const e = at(mc.EnumSkyBlock, r);
            try expectName(r, mc.EnumSkyBlock, e);
            try r.expect(i32, 1, e.fields().default_light_value);
        } else if (r.is("EnumSkyBlock.count")) {
            try r.expect(i32, 0, @intCast(mc.EnumSkyBlock.values().len));
        } else if (r.is("EnumStatus")) {
            try expectName(r, mc.EnumStatus, at(mc.EnumStatus, r));
        } else if (r.is("EnumStatus.count")) {
            try r.expect(i32, 0, @intCast(mc.EnumStatus.values().len));
        } else if (r.is("EnumToolMaterial")) {
            const e = at(mc.EnumToolMaterial, r);
            try expectName(r, mc.EnumToolMaterial, e);
            try r.expect(i32, 1, e.getHarvestLevel());
            try r.expect(i32, 2, e.getMaxUses());
            try r.expect(f32, 3, e.getEfficiencyOnProperMaterial());
            try r.expect(i32, 4, e.getDamageVsEntity());
        } else if (r.is("EnumToolMaterial.count")) {
            try r.expect(i32, 0, @intCast(mc.EnumToolMaterial.values().len));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
