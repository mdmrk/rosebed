const java = @import("java");

const Blocks = @import("../block/Blocks.zig");
const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Achievement = @import("../stats/Achievement.zig");
const AchievementList = @import("../stats/AchievementList.zig");
const IInventory = @import("IInventory.zig");
const ItemStack = @import("ItemStack.zig");
const Items = @import("Items.zig");
const Slot = @import("Slot.zig");

const oop = java.oop;

const SlotCrafting = @This();

pub const Base = Slot;

base: Slot,
craft_matrix: IInventory,
the_player: *EntityPlayer,

/// java: SlotCrafting.<init>(LEntityPlayer;LIInventory;LIInventory;III)V
pub fn init(player: *EntityPlayer, craft_matrix: IInventory, inventory: IInventory, slot_index: i32, x: i32, y: i32) SlotCrafting {
    var base: Slot = .init(inventory, slot_index, x, y);
    base.kind = .crafting;
    return .{ .base = base, .the_player = player, .craft_matrix = craft_matrix };
}

/// java: SlotCrafting.isItemValid(LItemStack;)Z
pub fn isItemValid(_: *SlotCrafting, _: *ItemStack) bool {
    return false;
}

fn award(self: *SlotCrafting, achievement: ?*Achievement) void {
    oop.virtual(EntityPlayer, "addStat", self.the_player, .{ if (achievement) |a| &a.base else null, 1 });
}

/// java: SlotCrafting.onPickupFromSlot(LItemStack;)V
pub fn onPickupFromSlot(self: *SlotCrafting, stack: *ItemStack) void {
    const entity = oop.cast(Entity, self.the_player);
    stack.onCrafting(entity.world_obj.?, self.the_player);
    if (stack.item_id == Blocks.id.workbench) {
        self.award(AchievementList.buildWorkBench);
    } else if (stack.item_id == Items.id.pickaxeWood) {
        self.award(AchievementList.buildPickaxe);
    } else if (stack.item_id == Blocks.id.stoneOvenIdle) {
        self.award(AchievementList.buildFurnace);
    } else if (stack.item_id == Items.id.hoeWood) {
        self.award(AchievementList.buildHoe);
    } else if (stack.item_id == Items.id.bread) {
        self.award(AchievementList.makeBread);
    } else if (stack.item_id == Items.id.cake) {
        self.award(AchievementList.bakeCake);
    } else if (stack.item_id == Items.id.pickaxeStone) {
        self.award(AchievementList.buildBetterPickaxe);
    } else if (stack.item_id == Items.id.swordWood) {
        self.award(AchievementList.buildSword);
    }

    var i: i32 = 0;
    while (i < self.craft_matrix.getSizeInventory()) : (i += 1) {
        if (self.craft_matrix.getStackInSlot(i)) |used| {
            _ = self.craft_matrix.decrStackSize(i, 1);
            if (used.getItem().hasContainerItem()) {
                const left = entity.gpa.create(ItemStack) catch @panic("OOM");
                left.* = .initItem(used.getItem().getContainerItem().?);
                self.craft_matrix.setInventorySlotContents(i, left);
            }
        }
    }
}
