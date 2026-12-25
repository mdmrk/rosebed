const std = @import("std");

const mc = @import("mc");
const oop = @import("java").oop;
const Block = mc.Block;
const Item = mc.Item;

const fixture = @import("fixture.zig");

fn camel(comptime name: []const u8) []const u8 {
    var out: []const u8 = "";
    var upper = false;
    for (name) |c| {
        if (c == '_') {
            upper = true;
        } else {
            out = out ++ [1]u8{if (upper) std.ascii.toUpper(c) else c};
            upper = false;
        }
    }
    return out;
}

/// The value of the Java field `name` in `self`, or in a superclass below Item.
fn extraField(comptime T: type, self: *const T, name: []const u8) ?i32 {
    if (T == Item) return null;
    inline for (comptime std.meta.fieldNames(T)) |f| {
        const F = @FieldType(T, f);
        if (F == i32 or F == bool) {
            const wanted = if (std.mem.eql(u8, name, "field_320_a"))
                "blockId"
            else if (std.mem.eql(u8, name, "field_318_a"))
                "cropId"
            else if (std.mem.eql(u8, name, "blockID"))
                "blockId"
            else
                name;
            if (std.mem.eql(u8, wanted, comptime camel(f))) {
                const v = @field(self, f);
                return if (F == bool) @intFromBool(v) else v;
            }
        }
    }
    if (@hasField(T, "base")) return extraField(@TypeOf(self.base), &self.base, name);
    return null;
}

fn expectItem(item: *Item, class: []const u8, extra: []const u8) !void {
    switch (item.kind) {
        inline else => |k| {
            const T = k.Type();
            const full = @typeName(T);
            const dot = if (std.mem.lastIndexOfScalar(u8, full, '.')) |i| i + 1 else 0;
            try std.testing.expectEqualStrings(class, full[dot..]);
            const self: *const T = if (T == Item) item else @ptrCast(@alignCast(oop.cast(T, item)));
            var it = std.mem.tokenizeScalar(u8, extra, ';');
            while (it.next()) |pair| {
                const eq = std.mem.indexOfScalar(u8, pair, '=').?;
                const value = pair[eq + 1 ..];
                const want: i32 = if (std.mem.eql(u8, value, "true")) 1 else if (std.mem.eql(u8, value, "false")) 0 else try std.fmt.parseInt(i32, value, 10);
                const got = extraField(T, self, pair[0..eq]) orelse {
                    std.debug.print("{s} has no field {s}\n", .{ class, pair[0..eq] });
                    return error.MissingField;
                };
                try std.testing.expectEqual(want, got);
            }
        },
    }
}

test "the whole block and item registry is the one of b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify, Item.itemsList };
    defer {
        mc.StatList.reset();
        Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify, Item.itemsList = saved;
    }
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.opaqueCubeLookup = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightOpacity = @splat(0);
    Block.canBlockGrass = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    Item.itemsList = @splat(null);
    mc.StatList.reset();
    mc.Items.clinit();

    var bad: usize = 0;
    var items: usize = 0;
    var it = fixture.iter(@embedFile("fixtures/Registry.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        const id: usize = @intCast(r.arg(i32, 0));
        check(r, id) catch {
            std.debug.print("{s} {d} differs\n", .{ r.method, id });
            bad += 1;
        };
        if (r.is("item")) items += 1;
    }
    var registered: usize = 0;
    for (Item.itemsList) |i| registered += @intFromBool(i != null);
    try std.testing.expectEqual(items, registered);
    try std.testing.expectEqual(0, bad);
    try cov.finish();
}

fn check(r: *const fixture.Record, id: usize) !void {
    if (r.is("noblock")) return std.testing.expectEqual(null, Block.blocksList[id]);
    if (r.is("block")) {
        const b = Block.blocksList[id] orelse return error.Missing;
        const class = r.arg([]const u8, 1);
        try std.testing.expectEqualStrings(class, if (b.kind == .plain) "Block" else @tagName(b.kind));
        try r.expect(i32, 0, b.block_index_in_texture);
        try r.expect(i32, 1, b.block_id);
        try r.expect(f32, 2, b.block_hardness);
        try r.expect(f32, 3, b.block_resistance);
        try r.expect(bool, 4, b.enable_stats);
        inline for (.{ "min_x", "min_y", "min_z", "max_x", "max_y", "max_z" }, 5..) |f, i| try r.expect(f64, i, @field(b, f));
        var dir: [mc.StepSound.dir_buf_len]u8 = undefined;
        try r.expect([]const u8, 11, oop.virtual(mc.StepSound, "stepSoundDir", b.step_sound, .{&dir}));
        try r.expect(f32, 12, b.step_sound.getVolume());
        try r.expect(f32, 13, b.step_sound.getPitch());
        try r.expect(f32, 14, b.block_particle_gravity);
        try r.expect(i32, 15, b.block_material.material_map_color.color_index);
        try r.expect(f32, 16, b.slipperiness);
        try r.expect([]const u8, 17, b.block_name orelse "null");
        try r.expect(bool, 18, Block.tickOnLoad[id]);
        try r.expect(bool, 19, Block.opaqueCubeLookup[id]);
        try r.expect(bool, 20, Block.isBlockContainer[id]);
        try r.expect(i32, 21, Block.lightOpacity[id]);
        try r.expect(bool, 22, Block.canBlockGrass[id]);
        try r.expect(i32, 23, Block.lightValue[id]);
        try r.expect(bool, 24, Block.requiresSelfNotify[id]);
        try r.expect(i32, 25, oop.virtual(Block, "getRenderType", b, .{}));
        try r.expect(bool, 26, oop.virtual(Block, "isOpaqueCube", b, .{}));
        try r.expect(bool, 27, oop.virtual(Block, "renderAsNormalBlock", b, .{}));
        return;
    }
    const t = Item.itemsList[id] orelse return error.Missing;
    try r.expect(i32, 0, t.shifted_index);
    try r.expect(i32, 1, oop.virtual(Item, "getItemStackLimit", t, .{}));
    try r.expect(i32, 2, t.getMaxDamage());
    try r.expect(i32, 3, oop.virtual(Item, "getIconFromDamage", t, .{0}));
    try r.expect(bool, 4, oop.virtual(Item, "isFull3D", t, .{}));
    try r.expect(bool, 5, t.getHasSubtypes());
    try r.expect(i32, 6, if (t.getContainerItem()) |c| c.shifted_index else -1);
    try r.expect([]const u8, 7, oop.virtual(Item, "getItemName", t, .{}) orelse "null");
    try expectItem(t, r.arg([]const u8, 1), r.ret([]const u8, 8));
}
