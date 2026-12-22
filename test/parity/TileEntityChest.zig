const std = @import("std");

const java = @import("java");
const mc = @import("mc");
const ItemStack = mc.ItemStack;
const NBTBase = mc.NBTBase;
const NBTTagCompound = mc.NBTTagCompound;
const NBTTagList = mc.NBTTagList;
const TileEntityChest = mc.TileEntityChest;

const fixture = @import("fixture.zig");

fn triple(out: []i32, stack: ?*ItemStack) void {
    out[0..3].* = if (stack) |s| .{ s.item_id, s.stack_size, s.item_damage } else .{ -1, 0, 0 };
}

fn expectInts(r: *const fixture.Record, i: usize, actual: []const i32) !void {
    var buf: [256]i32 = undefined;
    const want = fixture.parseArray(i32, r.rets[i], &buf);
    std.testing.expectEqualSlices(i32, want, actual) catch |err| {
        std.debug.print("parity mismatch at fixture line {d}: {s}\n", .{ r.line, r.method });
        return err;
    };
}

fn expectDump(r: *const fixture.Record, i: usize, te: anytype) !void {
    var out: [36 * 3]i32 = undefined;
    for (0..te.length) |k| triple(out[k * 3 ..], te.getStackInSlot(@intCast(k)));
    try expectInts(r, i, out[0 .. te.length * 3]);
}

// The records the three inventories share. Returns false for any other record.
pub fn inventory(comptime T: type, arena: std.mem.Allocator, te: **T, r: *const fixture.Record) !bool {
    const furnace = @hasField(T, "furnace_burn_time");
    if (r.is("new")) {
        te.* = try T.init(arena);
        try r.expect(i32, 0, te.*.getSizeInventory());
        try r.expect(i32, 1, te.*.getInventoryStackLimit());
        try r.expect([]const u8, 2, te.*.getInvName());
    } else if (r.is("set")) {
        var stack: ?*ItemStack = null;
        if (r.arg(bool, 1)) {
            stack = try arena.create(ItemStack);
            stack.?.* = .init(r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4));
        }
        te.*.setInventorySlotContents(r.arg(i32, 0), stack);
        var out: [3]i32 = undefined;
        triple(&out, te.*.getStackInSlot(r.arg(i32, 0)));
        try expectInts(r, 0, &out);
    } else if (r.is("decr")) {
        var out: [6]i32 = undefined;
        triple(&out, te.*.decrStackSize(r.arg(i32, 0), r.arg(i32, 1)));
        triple(out[3..], te.*.getStackInSlot(r.arg(i32, 0)));
        try expectInts(r, 0, &out);
    } else if (r.is("write")) {
        te.*.base.x_coord = r.arg(i32, 0);
        te.*.base.y_coord = r.arg(i32, 1);
        te.*.base.z_coord = r.arg(i32, 2);
        const tag = try NBTTagCompound.init(arena);
        te.*.writeToNBT(tag);
        var bytes: std.Io.Writer.Allocating = .init(arena);
        try NBTBase.writeTag(&tag.base, &bytes.writer);
        try r.expectHashBytes(0, bytes.written());
    } else if (r.is("read")) {
        const tag = try NBTTagCompound.init(arena);
        try tag.setInteger("x", r.arg(i32, 0));
        try tag.setInteger("y", r.arg(i32, 1));
        try tag.setInteger("z", r.arg(i32, 2));
        if (furnace) {
            try tag.setShort("BurnTime", java.int.i2s(r.arg(i32, 4)));
            try tag.setShort("CookTime", java.int.i2s(r.arg(i32, 5)));
        }
        var buf: [64]i32 = undefined;
        const entries = fixture.parseArray(i32, r.args[3], &buf);
        const list = try NBTTagList.init(arena);
        var k: usize = 0;
        while (k < entries.len) : (k += 4) {
            const entry = try NBTTagCompound.init(arena);
            try entry.setByte("Slot", @intCast(entries[k]));
            const stack: ItemStack = .init(entries[k + 1], entries[k + 2], entries[k + 3]);
            _ = try stack.writeToNBT(entry);
            try list.setTag(&entry.base);
        }
        try tag.setTag("Items", &list.base);
        te.*.readFromNBT(tag);
        try r.expect(i32, 0, te.*.base.x_coord);
        try r.expect(i32, 1, te.*.base.y_coord);
        try r.expect(i32, 2, te.*.base.z_coord);
        try expectDump(r, 3, te.*);
        if (furnace) {
            try r.expect(i32, 4, te.*.furnace_burn_time);
            try r.expect(i32, 5, te.*.furnace_cook_time);
            try r.expect(i32, 6, te.*.current_item_burn_time);
        }
    } else return false;
    return true;
}

test "chest inventory and NBT match b1.7.3" {
    const gpa = std.testing.allocator;
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var te: *TileEntityChest = undefined;
    var it = fixture.iter(@embedFile("fixtures/TileEntityChest.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        if (!try inventory(TileEntityChest, arena.allocator(), &te, &rec)) try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
