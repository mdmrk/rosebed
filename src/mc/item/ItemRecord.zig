const oop = @import("java").oop;

const Block = @import("../block/Block.zig");
const BlockJukeBox = @import("../block/BlockJukeBox.zig");
const Blocks = @import("../block/Blocks.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemRecord = @This();

pub const Base = Item;

base: Item,
record_name: []const u8,

/// java: ItemRecord.<init>(ILjava/lang/String;)V
pub fn init(self: *ItemRecord, id: i32, record_name: []const u8) void {
    self.base.init(.record, id);
    self.record_name = record_name;
    self.base.max_stack_size = 1;
}

/// java: ItemRecord.onItemUse(LItemStack;LEntityPlayer;LWorld;IIII)Z
pub fn onItemUse(self: *ItemRecord, stack: *ItemStack, _: *EntityPlayer, world: *World, x: i32, y: i32, z: i32, _: i32) bool {
    if (world.getBlockId(x, y, z) == Blocks.id.jukebox and world.getBlockMetadata(x, y, z) == 0) {
        if (world.isMultiplayerWorld()) {
            return true;
        } else {
            oop.cast(BlockJukeBox, Block.blocksList[@intCast(Blocks.id.jukebox)].?).ejectRecord(world, x, y, z, self.base.shifted_index);
            world.playAuxSFXFrom(null, 1005, x, y, z, self.base.shifted_index);
            stack.stack_size -%= 1;
            return true;
        }
    } else {
        return false;
    }
}
