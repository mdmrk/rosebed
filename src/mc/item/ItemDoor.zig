const oop = @import("java").oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemDoor = @This();

pub const Base = Item;

base: Item,
door_material: *Material,

/// java: ItemDoor.<init>(ILMaterial;)V
pub fn init(self: *ItemDoor, id: i32, material: *Material) void {
    self.base.init(.door, id);
    self.door_material = material;
    self.base.max_stack_size = 1;
}

/// java: ItemDoor.onItemUse(LItemStack;LEntityPlayer;LWorld;IIII)Z
pub fn onItemUse(self: *ItemDoor, stack: *ItemStack, player: *EntityPlayer, world: *World, x: i32, y_in: i32, z: i32, face: i32) bool {
    var y = y_in;
    if (face != 1) {
        return false;
    } else {
        y +%= 1;
        const door = Block.blocksList[@intCast(if (self.door_material == Material.wood) Blocks.id.doorWood else Blocks.id.doorSteel)].?;

        if (!oop.virtual(Block, "canPlaceBlockAt", door, .{ world, x, y, z })) {
            return false;
        } else {
            var direction = MathHelper.floorDouble(@as(f64, (player.base.base.rotation_yaw + 180.0) * 4.0 / 360.0) - 0.5) & 3;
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

            const left = @as(i32, @intFromBool(world.isBlockNormalCube(x -% dx, y, z -% dz))) + @intFromBool(world.isBlockNormalCube(x -% dx, y +% 1, z -% dz));
            const right = @as(i32, @intFromBool(world.isBlockNormalCube(x +% dx, y, z +% dz))) + @intFromBool(world.isBlockNormalCube(x +% dx, y +% 1, z +% dz));
            const door_left = world.getBlockId(x -% dx, y, z -% dz) == door.block_id or world.getBlockId(x -% dx, y +% 1, z -% dz) == door.block_id;
            const door_right = world.getBlockId(x +% dx, y, z +% dz) == door.block_id or world.getBlockId(x +% dx, y +% 1, z +% dz) == door.block_id;
            var mirrored = false;
            if (door_left and !door_right) {
                mirrored = true;
            } else if (right > left) {
                mirrored = true;
            }

            if (mirrored) {
                direction = (direction - 1) & 3;
                direction += 4;
            }

            world.editing_blocks = true;
            _ = world.setBlockAndMetadataWithNotify(x, y, z, door.block_id, direction);
            _ = world.setBlockAndMetadataWithNotify(x, y +% 1, z, door.block_id, direction + 8);
            world.editing_blocks = false;
            world.notifyBlocksOfNeighborChange(x, y, z, door.block_id);
            world.notifyBlocksOfNeighborChange(x, y +% 1, z, door.block_id);
            stack.stack_size -%= 1;
            return true;
        }
    }
}
