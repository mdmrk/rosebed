const java = @import("java");

const Blocks = @import("../block/Blocks.zig");
const IInventory = @import("IInventory.zig");
const ItemArmor = @import("ItemArmor.zig");
const ItemStack = @import("ItemStack.zig");
const Slot = @import("Slot.zig");

const oop = java.oop;

const SlotArmor = @This();

// TODO(port: containers)
pub const ContainerPlayer = opaque {};

pub const Base = Slot;

base: Slot,
armor_type: i32,
inventory: ?*ContainerPlayer,

/// java: SlotArmor.<init>(LContainerPlayer;LIInventory;IIII)V
pub fn init(container: ?*ContainerPlayer, inventory: IInventory, slot_index: i32, x: i32, y: i32, armor_type: i32) SlotArmor {
    var base: Slot = .init(inventory, slot_index, x, y);
    base.kind = .armor;
    return .{ .base = base, .inventory = container, .armor_type = armor_type };
}

/// java: SlotArmor.getSlotStackLimit()I
pub fn getSlotStackLimit(_: *SlotArmor) i32 {
    return 1;
}

/// java: SlotArmor.isItemValid(LItemStack;)Z
pub fn isItemValid(self: *SlotArmor, stack: *ItemStack) bool {
    return if (oop.instanceOf(ItemArmor, stack.getItem()))
        oop.cast(ItemArmor, stack.getItem()).armor_type == self.armor_type
    else if (stack.getItem().shifted_index == Blocks.id.pumpkin)
        self.armor_type == 0
    else
        false;
}
