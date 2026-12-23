const oop = @import("java").oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const TileEntitySign = @import("../block/TileEntitySign.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemSign = @This();

pub const Base = Item;

base: Item,

/// java: ItemSign.<init>(I)V
pub fn init(self: *ItemSign, id: i32) void {
    self.base.init(.sign, id);
    self.base.max_stack_size = 1;
}

/// java: ItemSign.onItemUse(LItemStack;LEntityPlayer;LWorld;IIII)Z
pub fn onItemUse(_: *ItemSign, stack: *ItemStack, player: *EntityPlayer, world: *World, x_in: i32, y_in: i32, z_in: i32, face: i32) bool {
    var x = x_in;
    var y = y_in;
    var z = z_in;
    if (face == 0) {
        return false;
    } else if (!oop.virtual(Material, "isSolid", world.getBlockMaterial(x, y, z), .{})) {
        return false;
    } else {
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

        const post = Block.blocksList[@intCast(Blocks.id.signPost)].?;
        if (!oop.virtual(Block, "canPlaceBlockAt", post, .{ world, x, y, z })) {
            return false;
        } else {
            if (face == 1) {
                _ = world.setBlockAndMetadataWithNotify(x, y, z, post.block_id, MathHelper.floorDouble(@as(f64, (player.base.base.rotation_yaw + 180.0) * 16.0 / 360.0) + 0.5) & 15);
            } else {
                _ = world.setBlockAndMetadataWithNotify(x, y, z, Blocks.id.signWall, face);
            }

            stack.stack_size -%= 1;
            if (world.getBlockTileEntity(x, y, z)) |tile| {
                oop.virtual(EntityPlayer, "displayGUIEditSign", player, .{oop.cast(TileEntitySign, tile)});
            }

            return true;
        }
    }
}
