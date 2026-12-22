const oop = @import("java").oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const StepSound = @import("../block/StepSound.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemReed = @This();

pub const Base = Item;

base: Item,
block_id: i32, // java: field_320_a (client), field_253_a (server)

/// java: ItemReed.<init>(ILBlock;)V
pub fn init(self: *ItemReed, id: i32, block: *Block) void {
    self.base.init(.reed, id);
    self.block_id = block.block_id;
}

/// java: ItemReed.onItemUse(LItemStack;LEntityPlayer;LWorld;IIII)Z
pub fn onItemUse(self: *ItemReed, stack: *ItemStack, player: *EntityPlayer, world: *World, x_in: i32, y_in: i32, z_in: i32, face_in: i32) bool {
    var x = x_in;
    var y = y_in;
    var z = z_in;
    var face = face_in;
    if (world.getBlockId(x, y, z) == Blocks.id.snow) {
        face = 0;
    } else {
        if (face == 0) {
            y -%= 1;
        }

        if (face == 1) {
            y +%= 1;
        }

        if (face == 2) {
            z -%= 1;
        }

        if (face == 3) {
            z +%= 1;
        }

        if (face == 4) {
            x -%= 1;
        }

        if (face == 5) {
            x +%= 1;
        }
    }

    if (stack.stack_size == 0) {
        return false;
    } else {
        if (world.canBlockBePlacedAt(self.block_id, x, y, z, false, face)) {
            const block = Block.blocksList[@intCast(self.block_id)];
            if (world.setBlockWithNotify(x, y, z, self.block_id)) {
                oop.virtual(Block, "onBlockPlaced", Block.blocksList[@intCast(self.block_id)].?, .{ world, x, y, z, face });
                oop.virtual(Block, "onBlockPlacedBy", Block.blocksList[@intCast(self.block_id)].?, .{ world, x, y, z, &player.base });
                var sound_name: [StepSound.dir_buf_len]u8 = undefined;
                world.playSoundEffect(@as(f64, @as(f32, @floatFromInt(x)) + 0.5), @as(f64, @as(f32, @floatFromInt(y)) + 0.5), @as(f64, @as(f32, @floatFromInt(z)) + 0.5), block.?.step_sound.placeSoundDir(&sound_name), (block.?.step_sound.getVolume() + 1.0) / 2.0, block.?.step_sound.getPitch() * 0.8);
                stack.stack_size -%= 1;
            }
        }

        return true;
    }
}
