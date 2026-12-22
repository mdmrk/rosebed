const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EnumToolMaterial = @import("../util/EnumToolMaterial.zig").EnumToolMaterial;
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemSword = @This();

pub const Base = Item;

base: Item,
weapon_damage: i32,

/// java: ItemSword.<init>(ILEnumToolMaterial;)V
pub fn init(self: *ItemSword, id: i32, material: EnumToolMaterial) void {
    self.base.init(.sword, id);
    self.base.max_stack_size = 1;
    _ = self.base.setMaxDamage(material.getMaxUses());
    self.weapon_damage = 4 +% material.getDamageVsEntity() *% 2;
}

/// java: ItemSword.getStrVsBlock(LItemStack;LBlock;)F
pub fn getStrVsBlock(_: *ItemSword, _: *ItemStack, block: *Block) f32 {
    return if (block.block_id == Block.blocksList[@intCast(Blocks.id.web)].?.block_id) 15.0 else 1.5;
}

/// java: ItemSword.hitEntity(LItemStack;LEntityLiving;LEntityLiving;)Z
pub fn hitEntity(_: *ItemSword, stack: *ItemStack, _: *EntityLiving, attacker: *EntityLiving) bool {
    stack.damageItem(1, &attacker.base);
    return true;
}

/// java: ItemSword.onBlockDestroyed(LItemStack;IIIILEntityLiving;)Z
pub fn onBlockDestroyed(_: *ItemSword, stack: *ItemStack, _: i32, _: i32, _: i32, _: i32, entity: *EntityLiving) bool {
    stack.damageItem(2, &entity.base);
    return true;
}

/// java: ItemSword.getDamageVsEntity(LEntity;)I
pub fn getDamageVsEntity(self: *ItemSword, _: *Entity) i32 {
    return self.weapon_damage;
}

/// java: ItemSword.isFull3D()Z (client only)
pub fn isFull3D(_: *ItemSword) bool {
    return true;
}

/// java: ItemSword.canHarvestBlock(LBlock;)Z
pub fn canHarvestBlock(_: *ItemSword, block: *Block) bool {
    return block.block_id == Block.blocksList[@intCast(Blocks.id.web)].?.block_id;
}
