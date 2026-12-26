const std = @import("std");

const mc = @import("mc");
const oop = @import("java").oop;

const fixture = @import("fixture.zig");

fn materialByName(name: []const u8) *mc.Material {
    inline for (comptime std.meta.declarations(mc.Material)) |d| {
        if (comptime @TypeOf(@field(mc.Material, d)) == *mc.Material) {
            if (std.mem.eql(u8, name, d)) return @field(mc.Material, d);
        }
    }
    unreachable;
}

test "map colors and every static material answer like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    mc.Material.clinit();
    var it = fixture.iter(@embedFile("fixtures/Registry1.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("MapColor")) {
            const c = mc.MapColor.mapColorArray[@intCast(r.arg(i32, 0))];
            try r.expect(bool, 0, c != null);
            if (c) |color| {
                try r.expect(i32, 1, color.color_index);
                try r.expect(i32, 2, color.color_value);
            }
        } else if (r.is("Material")) {
            const m = materialByName(r.arg([]const u8, 0));
            const M = mc.Material;
            try r.expect(i32, 0, m.material_map_color.color_index);
            try r.expect(bool, 1, oop.virtual(M, "getIsLiquid", m, .{}));
            try r.expect(bool, 2, oop.virtual(M, "isSolid", m, .{}));
            try r.expect(bool, 3, oop.virtual(M, "getCanBlockGrass", m, .{}));
            try r.expect(bool, 4, oop.virtual(M, "getIsSolid", m, .{}));
            try r.expect(bool, 5, m.getBurning());
            try r.expect(bool, 6, m.getIsGroundCover());
            try r.expect(bool, 7, m.getIsTranslucent());
            try r.expect(bool, 8, m.getIsHarvestable());
            try r.expect(i32, 9, m.getMaterialMobility());
        } else if (!r.is("StepSound")) try cov.skip(gpa, &rec); // the next test's
    }
    try cov.finish();
}

test "step sounds build their directories like b1.7.3" {
    if (mc.side != .client) return error.SkipZigTest;
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/Registry1.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("StepSound")) {
            const name = r.arg([]const u8, 1);
            const volume = r.arg(f32, 2);
            const pitch = r.arg(f32, 3);
            var plain: mc.StepSound = .init(.plain, name, volume, pitch);
            var sand: mc.StepSoundSand = .init(name, volume, pitch);
            var stone: mc.StepSoundStone = .init(name, volume, pitch);
            const s: *mc.StepSound = switch (r.arg(i32, 0)) {
                0 => &plain,
                1 => oop.cast(mc.StepSound, &sand),
                else => oop.cast(mc.StepSound, &stone),
            };
            var buf: [mc.StepSound.dir_buf_len]u8 = undefined;
            var buf2: [mc.StepSound.dir_buf_len]u8 = undefined;
            try r.expect(f32, 0, s.getVolume());
            try r.expect(f32, 1, s.getPitch());
            try r.expect([]const u8, 2, oop.virtual(mc.StepSound, "stepSoundDir", s, .{&buf}));
            try r.expect([]const u8, 3, s.placeSoundDir(&buf2));
        } else if (!r.is("MapColor") and !r.is("Material")) try cov.skip(gpa, &rec); // the last test's
    }
    try cov.finish();
}
