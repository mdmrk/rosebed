const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const EntityList = mc.EntityList;

fn kindOf(class: []const u8) mc.Entity.Kind {
    if (std.mem.eql(u8, class, "EntityItem")) return .item;
    if (std.mem.eql(u8, class, "EntityFallingSand")) return .falling_sand;
    std.debug.assert(std.mem.eql(u8, class, "EntityTNTPrimed"));
    return .tnt_primed;
}

test "the registry is that of b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var ids: [EntityList.mappings.len]i32 = undefined;
    var names: [EntityList.mappings.len][]const u8 = undefined;
    var java_names: [EntityList.mappings.len][]const u8 = undefined;
    inline for (EntityList.mappings, 0..) |m, i| {
        ids[i] = m.id;
        names[i] = m.name;
        java_names[i] = m.java_name;
    }
    var world: mc.World = .{ .rand = .init(0) };

    var it = fixture.iter(@embedFile("fixtures/EntityList.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("sizes")) {
            for (0..4) |i| try r.expect(i32, i, EntityList.mappings.len);
        } else if (r.is("mapping")) {
            const i = std.mem.findScalar(i32, &ids, r.arg(i32, 0)).?;
            try r.expect([]const u8, 0, java_names[i]);
            try r.expect([]const u8, 1, names[i]);
        } else if (r.is("byClass")) {
            const entity: mc.Entity = .{ .kind = kindOf(r.arg([]const u8, 0)) };
            try r.expect([]const u8, 0, EntityList.getEntityString(&entity).?);
            try r.expect(i32, 1, EntityList.getEntityID(&entity));
        } else if (r.is("createEntityInWorld")) {
            try r.expect(bool, 0, EntityList.createEntityInWorld(r.arg([]const u8, 0), &world) == null);
        } else if (r.is("createEntityFromNBT") or r.is("createEntityFromEmptyNBT")) {
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            if (r.n_args == 1) try tag.setString("id", r.arg([]const u8, 0));
            try r.expect(bool, 0, EntityList.createEntityFromNBT(tag, &world) == null);
        } else if (r.is("createEntity")) {
            try r.expect(bool, 0, EntityList.createEntity(r.arg(i32, 0), &world) == null);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();

    const plain: mc.Entity = .{};
    try std.testing.expectEqual(null, EntityList.getEntityString(&plain));
}
