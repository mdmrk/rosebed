const std = @import("std");

const java = @import("java");
const oop = java.oop;
const client = @import("mc_options").side == .client;

const Block = @import("../block/Block.zig");
const BlockCloth = @import("../block/BlockCloth.zig");
const BlockCrops = @import("../block/BlockCrops.zig");
const BlockSapling = @import("../block/BlockSapling.zig");
const Blocks = @import("../block/Blocks.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemDye = @This();

pub const Base = Item;

base: Item,
// getItemNameIS builds its string here instead of allocating one.
name_buf: [Item.name_buf_len]u8 = undefined,

/// java: ItemDye.<clinit>()V
pub const dyeColors = [16][]const u8{ "black", "red", "green", "brown", "blue", "purple", "cyan", "silver", "gray", "pink", "lime", "yellow", "lightBlue", "magenta", "orange", "white" };
pub const field_31002_bk = [16]i32{ 1973019, 11743532, 3887386, 5320730, 2437522, 8073150, 2651799, 2651799, 4408131, 14188952, 4312372, 14602026, 6719955, 12801229, 15435844, 15790320 };

/// java: ItemDye.<init>(I)V
pub fn init(self: *ItemDye, id: i32) void {
    self.base.init(.dye, id);
    _ = self.base.setHasSubtypes(true);
    _ = self.base.setMaxDamage(0);
}

/// java: ItemDye.getIconFromDamage(I)I (client only)
pub fn getIconFromDamage(self: *ItemDye, damage: i32) i32 {
    return self.base.icon_index +% java.int.irem(damage, 8) *% 16 +% java.int.idiv(damage, 8);
}

/// java: ItemDye.getItemNameIS(LItemStack;)Ljava/lang/String; (client only)
pub fn getItemNameIS(self: *ItemDye, stack: *ItemStack) ?[]const u8 {
    const name = self.base.getItemName() orelse "null";
    return std.fmt.bufPrint(&self.name_buf, "{s}.{s}", .{ name, dyeColors[@intCast(stack.getItemDamage())] }) catch unreachable;
}

/// java: ItemDye.onItemUse(LItemStack;LEntityPlayer;LWorld;IIII)Z
pub fn onItemUse(_: *ItemDye, stack: *ItemStack, _: *EntityPlayer, world: *World, x: i32, y: i32, z: i32, _: i32) bool {
    if (stack.getItemDamage() == 15) {
        const id = world.getBlockId(x, y, z);
        if (id == Blocks.id.sapling) {
            if (!world.isMultiplayerWorld()) {
                oop.cast(BlockSapling, Block.blocksList[@intCast(Blocks.id.sapling)].?).growTree(world, x, y, z, &world.rand);
                stack.stack_size -%= 1;
            }

            return true;
        }

        if (id == Blocks.id.crops) {
            if (!world.isMultiplayerWorld()) {
                oop.cast(BlockCrops, Block.blocksList[@intCast(Blocks.id.crops)].?).fertilize(world, x, y, z);
                stack.stack_size -%= 1;
            }

            return true;
        }

        if (id == Blocks.id.grass) {
            if (!world.isMultiplayerWorld()) {
                stack.stack_size -%= 1;
                const rand = &Item.itemRand;

                var i: i32 = 0;
                attempts: while (i < 128) : (i += 1) {
                    var px = x;
                    var py = y +% 1;
                    var pz = z;

                    var step: i32 = 0;
                    while (step < @divTrunc(i, 16)) : (step += 1) {
                        px +%= rand.nextIntBound(3) - 1;
                        const rise = rand.nextIntBound(3) - 1;
                        py +%= java.int.idiv(rise * rand.nextIntBound(3), 2);
                        pz +%= rand.nextIntBound(3) - 1;
                        if (world.getBlockId(px, py -% 1, pz) != Blocks.id.grass or world.isBlockNormalCube(px, py, pz)) {
                            continue :attempts;
                        }
                    }

                    if (world.getBlockId(px, py, pz) == 0) {
                        if (rand.nextIntBound(10) != 0) {
                            _ = world.setBlockAndMetadataWithNotify(px, py, pz, Blocks.id.tallGrass, 1);
                        } else if (rand.nextIntBound(3) != 0) {
                            _ = world.setBlockWithNotify(px, py, pz, Blocks.id.plantYellow);
                        } else {
                            _ = world.setBlockWithNotify(px, py, pz, Blocks.id.plantRed);
                        }
                    }
                }
            }

            return true;
        }
    }

    return false;
}

/// java: ItemDye.saddleEntity(LItemStack;LEntityLiving;)V
pub fn saddleEntity(_: *ItemDye, stack: *ItemStack, entity: *EntityLiving) void {
    if (EntitySheep.from(entity)) |sheep| {
        const color = if (client) BlockCloth.func_21034_c(stack.getItemDamage()) else BlockCloth.func_21033_c(stack.getItemDamage());
        if (!sheep.getSheared() and sheep.getFleeceColor() != color) {
            sheep.setFleeceColor(color);
            stack.stack_size -%= 1;
        }
    }
}

// TODO(port: entities-2) `instanceof EntitySheep` and its fleece (server name of getSheared: func_21069_f_).
const EntitySheep = struct {
    fn from(_: *EntityLiving) ?*EntitySheep {
        @panic("TODO(port: entities-2)");
    }
    fn getSheared(_: *EntitySheep) bool {
        @panic("TODO(port: entities-2)");
    }
    fn getFleeceColor(_: *EntitySheep) i32 {
        @panic("TODO(port: entities-2)");
    }
    fn setFleeceColor(_: *EntitySheep, _: i32) void {
        @panic("TODO(port: entities-2)");
    }
};
