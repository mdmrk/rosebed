const Block = @import("../block/Block.zig");
const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EnumToolMaterial = @import("../util/EnumToolMaterial.zig").EnumToolMaterial;
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemTool = @This();

pub const Base = Item;

base: Item,
blocks_effective_against: []const *Block,
efficiency_on_proper_material: f32 = 4.0,
damage_vs_entity: i32,
tool_material: EnumToolMaterial,

/// java: ItemTool.<init>(IILEnumToolMaterial;[LBlock;)V
pub fn init(self: *ItemTool, kind: Item.Kind, id: i32, damage: i32, material: EnumToolMaterial, blocks: []const *Block) void {
    self.base.init(kind, id);
    self.efficiency_on_proper_material = 4.0;
    self.tool_material = material;
    self.blocks_effective_against = blocks;
    self.base.max_stack_size = 1;
    _ = self.base.setMaxDamage(material.getMaxUses());
    self.efficiency_on_proper_material = material.getEfficiencyOnProperMaterial();
    self.damage_vs_entity = damage +% material.getDamageVsEntity();
}

/// java: ItemTool.getStrVsBlock(LItemStack;LBlock;)F
pub fn getStrVsBlock(self: *ItemTool, _: *ItemStack, block: *Block) f32 {
    for (self.blocks_effective_against) |effective| {
        if (effective == block) {
            return self.efficiency_on_proper_material;
        }
    }

    return 1.0;
}

/// java: ItemTool.hitEntity(LItemStack;LEntityLiving;LEntityLiving;)Z
pub fn hitEntity(_: *ItemTool, stack: *ItemStack, _: *EntityLiving, attacker: *EntityLiving) bool {
    stack.damageItem(2, &attacker.base);
    return true;
}

/// java: ItemTool.onBlockDestroyed(LItemStack;IIIILEntityLiving;)Z
pub fn onBlockDestroyed(_: *ItemTool, stack: *ItemStack, _: i32, _: i32, _: i32, _: i32, entity: *EntityLiving) bool {
    stack.damageItem(1, &entity.base);
    return true;
}

/// java: ItemTool.getDamageVsEntity(LEntity;)I
pub fn getDamageVsEntity(self: *ItemTool, _: *Entity) i32 {
    return self.damage_vs_entity;
}

/// java: ItemTool.isFull3D()Z (client only)
pub fn isFull3D(_: *ItemTool) bool {
    return true;
}
