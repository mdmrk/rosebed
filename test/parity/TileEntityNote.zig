const std = @import("std");

const mc = @import("mc");
const NBTBase = mc.NBTBase;
const NBTTagCompound = mc.NBTTagCompound;
const TileEntityNote = mc.TileEntityNote;
const World = mc.World;

const fixture = @import("fixture.zig");

// Two blocks around a note block and the log of the notes it asks the world to play.
const NoteWorld = struct {
    above: i32,
    below: i32,
    y: i32,
    log: [128]u8 = undefined,
    length: usize = 0,

    fn getBlockId(ptr: *anyopaque, _: i32, y: i32, _: i32) i32 {
        const self: *NoteWorld = @ptrCast(@alignCast(ptr));
        return if (y == self.y + 1) self.above else if (y == self.y - 1) self.below else 0;
    }

    fn playNoteAt(ptr: *anyopaque, x: i32, y: i32, z: i32, instrument: i32, note: i32) void {
        const self: *NoteWorld = @ptrCast(@alignCast(ptr));
        const text = std.fmt.bufPrint(self.log[self.length..], "playNoteAt({d},{d},{d},{d},{d}) ", .{ x, y, z, instrument, note }) catch unreachable;
        self.length += text.len;
    }
};

test "note block pitch, NBT and instruments match b1.7.3" {
    const gpa = std.testing.allocator;
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    const Block = mc.Block;
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    mc.Material.clinit();
    mc.Blocks.clinit();
    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = NoteWorld.getBlockId;
    vtable.playNoteAt = NoteWorld.playNoteAt;
    var te: *TileEntityNote = undefined;
    var it = fixture.iter(@embedFile("fixtures/TileEntityNote.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            te = try TileEntityNote.init(arena.allocator());
            try r.expect(i32, 0, te.note);
            try r.expect(bool, 1, te.previous_redstone_state);
        } else if (r.is("changePitch")) {
            te.note = @intCast(r.arg(i32, 0));
            te.changePitch();
            try r.expect(i32, 0, te.note);
        } else if (r.is("read")) {
            const tag = try NBTTagCompound.init(arena.allocator());
            try tag.setByte("note", @intCast(r.arg(i32, 0)));
            te.readFromNBT(tag);
            try r.expect(i32, 0, te.note);
        } else if (r.is("write")) {
            const v = r.arg(i32, 0);
            te.note = @intCast(v);
            te.base.x_coord = v * 31;
            te.base.y_coord = v;
            te.base.z_coord = -v;
            const tag = try NBTTagCompound.init(arena.allocator());
            te.writeToNBT(tag);
            var bytes: std.Io.Writer.Allocating = .init(arena.allocator());
            try NBTBase.writeTag(&tag.base, &bytes.writer);
            try r.expectHashBytes(0, bytes.written());
        } else if (r.is("trigger")) {
            var blocks: NoteWorld = .{ .above = r.arg(i32, 0), .below = r.arg(i32, 1), .y = r.arg(i32, 4) };
            var world: World = .{ .rand = .init(0), .hooks = .{ .ptr = &blocks, .vtable = &vtable } };
            te.note = @intCast(r.arg(i32, 2));
            te.triggerNote(&world, r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5));
            try r.expect([]const u8, 0, blocks.log[0..blocks.length]);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
