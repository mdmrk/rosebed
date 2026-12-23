const java = @import("java");

const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Achievement = @import("../stats/Achievement.zig");
const AchievementList = @import("../stats/AchievementList.zig");
const IInventory = @import("IInventory.zig");
const ItemStack = @import("ItemStack.zig");
const Items = @import("Items.zig");
const Slot = @import("Slot.zig");

const oop = java.oop;

const SlotFurnace = @This();

pub const Base = Slot;

base: Slot,
the_player: *EntityPlayer,

/// java: SlotFurnace.<init>(LEntityPlayer;LIInventory;III)V
pub fn init(player: *EntityPlayer, inventory: IInventory, slot_index: i32, x: i32, y: i32) SlotFurnace {
    var base: Slot = .init(inventory, slot_index, x, y);
    base.kind = .furnace;
    return .{ .base = base, .the_player = player };
}

/// java: SlotFurnace.isItemValid(LItemStack;)Z
pub fn isItemValid(_: *SlotFurnace, _: *ItemStack) bool {
    return false;
}

fn award(self: *SlotFurnace, achievement: ?*Achievement) void {
    oop.virtual(EntityPlayer, "addStat", self.the_player, .{ if (achievement) |a| &a.base else null, 1 });
}

/// java: SlotFurnace.onPickupFromSlot(LItemStack;)V
pub fn onPickupFromSlot(self: *SlotFurnace, stack: *ItemStack) void {
    stack.onCrafting(oop.cast(Entity, self.the_player).world_obj.?, self.the_player);
    if (stack.item_id == Items.id.ingotIron) {
        self.award(AchievementList.acquireIron);
    }

    if (stack.item_id == Items.id.fishCooked) {
        self.award(AchievementList.cookFish);
    }

    oop.super(SlotFurnace, "onPickupFromSlot", self, .{stack});
}
