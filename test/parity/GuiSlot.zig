const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Slot = mc.GuiSlot;
const Stats = mc.GuiSlotStats;
const StatsBlock = mc.GuiSlotStatsBlock;
const StatsItem = mc.GuiSlotStatsItem;
const StatsGeneral = mc.GuiSlotStatsGeneral;
const WorldSlot = mc.GuiWorldSlot;
const StatList = mc.StatList;
const StatCrafting = mc.StatCrafting;
const Writer = mc.StatFileWriter;

var select_calls: i32 = 0;

fn countSelect(_: *WorldSlot.GuiSelectWorld, _: i32) anyerror!void {
    select_calls += 1;
}

fn expectState(r: *const fixture.Record, slot: *const Stats) !void {
    try r.expect(i32, 0, slot.field_27268_b);
    try r.expect(i32, 1, slot.field_27271_e);
    try r.expect(i32, 2, slot.field_27270_f);
    var buf: [64]i32 = undefined;
    for (slot.field_27273_c.items, 0..) |s, i| buf[i] = s.func_25072_b();
    var expected: [64]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[3], &expected), buf[0..slot.field_27273_c.items.len]);
}

test "list scrolling, stat columns and world selection are those of b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    // Draws nothing here (no GL yet), but must compile with every override it reaches.
    _ = &Slot.drawScreen;

    defer StatList.reset();
    StatList.reset();

    var sounds: mc.SoundManager = .init(gpa);
    defer sounds.deinit();
    mc.SoundManager.clinit();
    var minecraft: mc.Minecraft = .{ .gpa = gpa, .snd_manager = &sounds };

    var writer: Writer = .{ .gpa = gpa };
    defer writer.field_25102_a.deinit(gpa);
    var font: mc.Gui.FontRenderer = .{};
    var parent: mc.GuiScreen = .init();
    var gui: Stats.GuiStats = .init(&parent, &writer);
    gui.base.mc = &minecraft;
    gui.base.font_renderer = &font;

    // A list of any size: a stats slot is a kind that keeps the base's content height.
    var plain: StatsBlock = undefined;
    plain.base.field_27273_c = .empty;
    defer plain.base.field_27273_c.deinit(gpa);

    var block_slot: ?*StatsBlock = null;
    var item_slot: ?*StatsItem = null;
    defer {
        if (block_slot) |s| s.deinit();
        if (item_slot) |s| s.deinit();
    }
    var block = false;
    var next_stat: i32 = 1;

    var world_gui: WorldSlot.GuiSelectWorld = undefined;
    var world: WorldSlot = undefined;
    var saves: [8]*mc.SaveFormatComparator = undefined;
    var world_parent: mc.GuiScreen = .init();
    var world_buttons: [3]Slot.GuiButton = undefined;

    var it = fixture.iter(@embedFile("fixtures/GuiSlot.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("base")) {
            plain.base.field_27273_c.clearRetainingCapacity();
            try plain.base.field_27273_c.appendNTimes(gpa, undefined, @intCast(r.arg(i32, 4)));
            plain.base.base = .init(.stats_block, &minecraft, r.arg(i32, 0), r.arg(i32, 1), 32, r.arg(i32, 2), r.arg(i32, 3));
            plain.base.base.func_27259_a(r.arg(bool, 5), r.arg(i32, 6));
            try r.expect(i32, 0, oop.virtual(Slot, "getContentHeight", &plain.base.base, .{}));
        } else if (r.is("at")) {
            plain.base.base.amount_scrolled = r.arg(f32, 0);
            try r.expect(i32, 0, plain.base.base.func_27256_c(r.arg(i32, 1), r.arg(i32, 2)));
        } else if (r.is("scroll")) {
            plain.base.base.amount_scrolled = r.arg(f32, 0);
            plain.base.base.registerScrollButtons(null, 4, 5);
        } else if (r.is("press")) {
            var button: Slot.GuiButton = .init(r.arg(i32, 0), 0, 0, "");
            button.enabled = r.arg(bool, 1);
            plain.base.base.actionPerformed(&button);
            try r.expect(f32, 0, plain.base.base.amount_scrolled);
        } else if (r.is("reset")) {
            block = r.arg(bool, 0);
            if (block_slot) |s| s.deinit();
            if (item_slot) |s| s.deinit();
            block_slot = null;
            item_slot = null;
            StatList.field_25158_z = @splat(null);
            StatList.field_25172_A = @splat(null);
            StatList.field_25170_B = @splat(null);
            StatList.mineBlockStatArray = @splat(null);
            StatList.field_25185_d.clearRetainingCapacity();
            StatList.field_25186_c.clearRetainingCapacity();
            writer.field_25102_a.deinit(gpa);
            writer.field_25102_a = .empty;
        } else if (r.is("row")) {
            const item = r.arg(i32, 0);
            const s = StatCrafting.init(next_stat, "s", item);
            next_stat += 1;
            const list = if (block) &StatList.field_25185_d else &StatList.field_25186_c;
            try list.append(StatList.allocator(), &s.base);
            _ = try writer.field_25102_a.put(gpa, &s.base, r.arg(i32, 1));
            if (block) StatList.mineBlockStatArray[@intCast(item)] = &s.base;
        } else if (r.is("other")) {
            const item = r.arg(i32, 1);
            const s = StatCrafting.init(next_stat, "o", item);
            next_stat += 1;
            const arrays = [_]*[32000]?*mc.StatBase{ &StatList.field_25158_z, &StatList.field_25172_A, &StatList.field_25170_B };
            arrays[@intCast(r.arg(i32, 0))][@intCast(item)] = &s.base;
            _ = try writer.field_25102_a.put(gpa, &s.base, r.arg(i32, 2));
        } else if (r.is("new")) {
            gui.base.width = r.arg(i32, 0);
            gui.base.height = r.arg(i32, 1);
            if (block) block_slot = try StatsBlock.init(&gui) else item_slot = try StatsItem.init(&gui);
            try expectState(r, if (block) &block_slot.?.base else &item_slot.?.base);
        } else if (r.is("size")) {
            const slot = if (block) &block_slot.?.base else &item_slot.?.base;
            try r.expect(i32, 0, slot.getSize());
            try r.expect(i32, 1, oop.virtual(Slot, "getContentHeight", &slot.base, .{}));
        } else if (r.is("name")) {
            const slot = if (block) &block_slot.?.base else &item_slot.?.base;
            try r.expect([]const u8, 0, oop.virtual(Stats, "func_27263_a", slot, .{r.arg(i32, 0)}));
        } else if (r.is("header")) {
            const slot = if (block) &block_slot.?.base else &item_slot.?.base;
            oop.virtual(Slot, "func_27255_a", &slot.base, .{ r.arg(i32, 0), 0 });
            try expectState(r, slot);
        } else if (r.is("sort")) {
            const slot = if (block) &block_slot.?.base else &item_slot.?.base;
            slot.func_27266_c(r.arg(i32, 0));
            try expectState(r, slot);
        } else if (r.is("cmp")) {
            const slot = if (block) &block_slot.?.base else &item_slot.?.base;
            const list = if (block) StatList.field_25185_d.items else StatList.field_25186_c.items;
            const a = oop.cast(StatCrafting, list[@intCast(r.arg(i32, 0))]);
            const b = oop.cast(StatCrafting, list[@intCast(r.arg(i32, 1))]);
            try r.expect(i32, 0, slot.field_27272_d.compare(slot.field_27272_d.ptr, a, b));
        } else if (r.is("general")) {
            StatList.field_25187_b.clearRetainingCapacity();
            for (0..@intCast(r.arg(i32, 0))) |_| {
                const s = StatCrafting.init(next_stat, "g", 0);
                next_stat += 1;
                try StatList.field_25187_b.append(StatList.allocator(), &s.base);
            }
            gui.base.width = 427;
            gui.base.height = 240;
            var general: StatsGeneral = .init(&gui);
            try r.expect(i32, 0, oop.virtual(Slot, "getSize", &general.base, .{}));
            try r.expect(i32, 1, oop.virtual(Slot, "getContentHeight", &general.base, .{}));
            try r.expect(bool, 2, oop.virtual(Slot, "isSelected", &general.base, .{0}));
            try r.expect(i32, 3, general.base.func_27256_c(213, 40));
        } else if (r.is("world")) {
            const size: usize = @intCast(r.arg(i32, 2));
            select_calls = 0;
            world_gui = .init(&world_parent);
            world_gui.base.mc = &minecraft;
            world_gui.base.width = r.arg(i32, 0);
            world_gui.base.height = r.arg(i32, 1);
            world_gui.base.font_renderer = &font;
            world_gui.save_list = saves[0..size];
            world_gui.select_world_override = &countSelect;
            for (&world_buttons) |*b| b.* = .init(0, 0, 0, "");
            world_gui.button_select = &world_buttons[0];
            world_gui.button_rename = &world_buttons[1];
            world_gui.button_delete = &world_buttons[2];
            world = .init(&world_gui);
            try r.expect(i32, 0, oop.virtual(Slot, "getSize", &world.base, .{}));
            try r.expect(i32, 1, oop.virtual(Slot, "getContentHeight", &world.base, .{}));
        } else if (r.is("click")) {
            try oop.virtual(Slot, "elementClicked", &world.base, .{ r.arg(i32, 0), r.arg(bool, 1) });
            try r.expect(bool, 0, world_gui.button_select.enabled);
            try r.expect(bool, 1, world_gui.button_rename.enabled);
            try r.expect(bool, 2, world_gui.button_delete.enabled);
            try r.expect(i32, 3, select_calls);
        } else if (r.is("selected")) {
            try r.expect(bool, 0, oop.virtual(Slot, "isSelected", &world.base, .{r.arg(i32, 0)}));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
