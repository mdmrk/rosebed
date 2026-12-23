const std = @import("std");

const java = @import("java");

const TileEntityDispenser = @import("../block/TileEntityDispenser.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Container = @import("Container.zig");
const IInventory = @import("IInventory.zig");
const Slot = @import("Slot.zig");

const ContainerDispenser = @This();

pub const Base = Container;

base: Container,
field_21149_a: *TileEntityDispenser,

/// java: ContainerDispenser.<init>(LIInventory;LTileEntityDispenser;)V
pub fn init(gpa: std.mem.Allocator, inventory: IInventory, dispenser: *TileEntityDispenser) std.mem.Allocator.Error!*ContainerDispenser {
    const self = try gpa.create(ContainerDispenser);
    self.* = .{ .base = .init(gpa), .field_21149_a = dispenser };
    self.base.kind = .dispenser;
    const contents = IInventory.from(TileEntityDispenser, dispenser);

    for (0..3) |row| {
        for (0..3) |col| {
            const r: i32 = @intCast(row);
            const c: i32 = @intCast(col);
            self.base.addNewSlot(Slot.init(contents, c + r * 3, 62 + c * 18, 17 + r * 18));
        }
    }

    for (0..3) |row| {
        for (0..9) |col| {
            const r: i32 = @intCast(row);
            const c: i32 = @intCast(col);
            self.base.addNewSlot(Slot.init(inventory, c + r * 9 + 9, 8 + c * 18, 84 + r * 18));
        }
    }

    for (0..9) |col| {
        const c: i32 = @intCast(col);
        self.base.addNewSlot(Slot.init(inventory, c, 8 + c * 18, 142));
    }

    return self;
}

/// java: ContainerDispenser.isUsableByPlayer(LEntityPlayer;)Z
pub fn isUsableByPlayer(self: *ContainerDispenser, player: *EntityPlayer) bool {
    return self.field_21149_a.canInteractWith(player);
}
