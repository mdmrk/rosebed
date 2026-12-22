const oop = @import("java").oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const StepSound = @import("../block/StepSound.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemBlock = @This();

pub const Base = Item;

base: Item,
block_id: i32,

fn blockOf(self: *const ItemBlock) *Block {
    return Block.blocksList[@intCast(self.block_id)].?;
}

/// java: ItemBlock.<init>(I)V
pub fn init(self: *ItemBlock, id: i32) void {
    self.base.init(.block, id);
    self.block_id = id +% 256;
    _ = self.base.setIconIndex(oop.virtual(Block, "getBlockTextureFromSide", Block.blocksList[@intCast(id +% 256)].?, .{2}));
}

/// java: ItemBlock.onItemUse(LItemStack;LEntityPlayer;LWorld;IIII)Z
pub fn onItemUse(self: *ItemBlock, stack: *ItemStack, player: *EntityPlayer, world: *World, x_in: i32, y_in: i32, z_in: i32, face_in: i32) bool {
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
    } else if (y == 127 and oop.virtual(Material, "isSolid", self.blockOf().block_material, .{})) {
        return false;
    } else if (world.canBlockBePlacedAt(self.block_id, x, y, z, false, face)) {
        const block = self.blockOf();
        if (world.setBlockAndMetadataWithNotify(x, y, z, self.block_id, oop.virtual(Item, "getPlacedBlockMetadata", &self.base, .{stack.getItemDamage()}))) {
            oop.virtual(Block, "onBlockPlaced", self.blockOf(), .{ world, x, y, z, face });
            oop.virtual(Block, "onBlockPlacedBy", self.blockOf(), .{ world, x, y, z, oop.cast(EntityLiving, player) });
            var buf: [StepSound.dir_buf_len]u8 = undefined;
            world.playSoundEffect(
                @as(f32, @floatFromInt(x)) + 0.5,
                @as(f32, @floatFromInt(y)) + 0.5,
                @as(f32, @floatFromInt(z)) + 0.5,
                oop.virtual(StepSound, "placeSoundDir", block.step_sound, .{&buf}),
                (block.step_sound.getVolume() + 1.0) / 2.0,
                block.step_sound.getPitch() * 0.8,
            );
            stack.stack_size -%= 1;
        }

        return true;
    } else {
        return false;
    }
}

/// java: ItemBlock.getItemNameIS(LItemStack;)Ljava/lang/String; (client only)
pub fn getItemNameIS(self: *ItemBlock, _: *ItemStack) ?[]const u8 {
    return self.blockOf().getBlockName();
}

/// java: ItemBlock.getItemName()Ljava/lang/String;
pub fn getItemName(self: *ItemBlock) ?[]const u8 {
    return self.blockOf().getBlockName();
}
