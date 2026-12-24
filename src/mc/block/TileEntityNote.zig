const std = @import("std");

const java = @import("java");

const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const World = @import("../world/World.zig");
const Material = @import("Material.zig");
const TileEntity = @import("TileEntity.zig");

const TileEntityNote = @This();

pub const Base = TileEntity;

base: TileEntity,
note: i8 = 0,
previous_redstone_state: bool = false,

/// java: TileEntityNote.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*TileEntityNote {
    const self = try gpa.create(TileEntityNote);
    self.* = .{ .base = .init() };
    self.base.kind = .note;
    return self;
}

/// java: TileEntityNote.writeToNBT(LNBTTagCompound;)V
pub fn writeToNBT(self: *TileEntityNote, var1: *NBTTagCompound) void {
    self.base.writeToNBT(var1);
    var1.setByte("note", self.note) catch @panic("OOM");
}

/// java: TileEntityNote.readFromNBT(LNBTTagCompound;)V
pub fn readFromNBT(self: *TileEntityNote, var1: *NBTTagCompound) void {
    self.base.readFromNBT(var1);
    self.note = var1.getByte("note");
    if (self.note < 0) {
        self.note = 0;
    }

    if (self.note > 24) {
        self.note = 24;
    }
}

/// java: TileEntityNote.changePitch()V
pub fn changePitch(self: *TileEntityNote) void {
    self.note = java.int.i2b(java.int.irem(@as(i32, self.note) + 1, 25));
    self.base.onInventoryChanged();
}

/// java: TileEntityNote.triggerNote(LWorld;III)V
pub fn triggerNote(self: *TileEntityNote, var1: *World, var2: i32, var3: i32, var4: i32) void {
    if (var1.getBlockMaterial(var2, var3 +% 1, var4) == Material.air) {
        const var5 = var1.getBlockMaterial(var2, var3 -% 1, var4);
        var var6: i8 = 0;
        if (var5 == Material.rock) {
            var6 = 1;
        }

        if (var5 == Material.sand) {
            var6 = 2;
        }

        if (var5 == Material.glass) {
            var6 = 3;
        }

        if (var5 == Material.wood) {
            var6 = 4;
        }

        java.oop.virtual(World, "playNoteAt", var1, .{ var2, var3, var4, var6, self.note });
    }
}
