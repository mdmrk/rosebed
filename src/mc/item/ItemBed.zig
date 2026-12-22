const Blocks = @import("../block/Blocks.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemBed = @This();

pub const Base = Item;

base: Item,

/// java: ItemBed.<init>(I)V
pub fn init(self: *ItemBed, id: i32) void {
    self.base.init(.bed, id);
}

/// java: ItemBed.onItemUse(LItemStack;LEntityPlayer;LWorld;IIII)Z
pub fn onItemUse(_: *ItemBed, stack: *ItemStack, player: *EntityPlayer, world: *World, x: i32, y_in: i32, z: i32, face: i32) bool {
    var y = y_in;
    if (face != 1) {
        return false;
    } else {
        y +%= 1;
        const bed_id = Blocks.id.blockBed;
        const direction = MathHelper.floorDouble(@as(f64, player.base.base.rotation_yaw * 4.0 / 360.0) + 0.5) & 3;
        var dx: i32 = 0;
        var dz: i32 = 0;
        if (direction == 0) {
            dz = 1;
        }

        if (direction == 1) {
            dx = -1;
        }

        if (direction == 2) {
            dz = -1;
        }

        if (direction == 3) {
            dx = 1;
        }

        if (world.isAirBlock(x, y, z) and world.isAirBlock(x +% dx, y, z +% dz) and world.isBlockNormalCube(x, y -% 1, z) and world.isBlockNormalCube(x +% dx, y -% 1, z +% dz)) {
            _ = world.setBlockAndMetadataWithNotify(x, y, z, bed_id, direction);
            _ = world.setBlockAndMetadataWithNotify(x +% dx, y, z +% dz, bed_id, direction + 8);
            stack.stack_size -%= 1;
            return true;
        } else {
            return false;
        }
    }
}
