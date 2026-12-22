const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const StepSound = @import("../block/StepSound.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const EnumToolMaterial = @import("../util/EnumToolMaterial.zig").EnumToolMaterial;
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemHoe = @This();

pub const Base = Item;

base: Item,

/// java: ItemHoe.<init>(ILEnumToolMaterial;)V
pub fn init(self: *ItemHoe, id: i32, material: EnumToolMaterial) void {
    self.base.init(.hoe, id);
    self.base.max_stack_size = 1;
    _ = self.base.setMaxDamage(material.getMaxUses());
}

/// java: ItemHoe.onItemUse(LItemStack;LEntityPlayer;LWorld;IIII)Z
pub fn onItemUse(_: *ItemHoe, stack: *ItemStack, player: *EntityPlayer, world: *World, x: i32, y: i32, z: i32, face: i32) bool {
    const block_id = world.getBlockId(x, y, z);
    const above = world.getBlockId(x, y +% 1, z);
    if ((face == 0 or above != 0 or block_id != Blocks.id.grass) and block_id != Blocks.id.dirt) {
        return false;
    } else {
        const tilled = Block.blocksList[@intCast(Blocks.id.tilledField)].?;
        var sound_name: [StepSound.dir_buf_len]u8 = undefined;
        world.playSoundEffect(@as(f64, @as(f32, @floatFromInt(x)) + 0.5), @as(f64, @as(f32, @floatFromInt(y)) + 0.5), @as(f64, @as(f32, @floatFromInt(z)) + 0.5), tilled.step_sound.placeSoundDir(&sound_name), (tilled.step_sound.getVolume() + 1.0) / 2.0, tilled.step_sound.getPitch() * 0.8);
        if (world.isMultiplayerWorld()) {
            return true;
        } else {
            _ = world.setBlockWithNotify(x, y, z, tilled.block_id);
            stack.damageItem(1, &player.base.base);
            return true;
        }
    }
}

/// java: ItemHoe.isFull3D()Z
pub fn isFull3D(_: *ItemHoe) bool {
    return true;
}
