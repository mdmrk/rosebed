const std = @import("std");

const Block = @import("../block/Block.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const ItemStack = @import("../item/ItemStack.zig");
const World = @import("../world/World.zig");
const WorldServer = @import("../world/WorldServer.zig");

const ItemInWorldManager = @This();

this_world: *WorldServer,
this_player: ?*EntityPlayer = null,
field_672_d: f32 = 0.0,
field_22055_d: i32 = 0,
field_22054_g: i32 = 0,
field_22053_h: i32 = 0,
field_22052_i: i32 = 0,
field_22051_j: i32 = 0,
field_22050_k: bool = false,
field_22049_l: i32 = 0,
field_22048_m: i32 = 0,
field_22047_n: i32 = 0,
field_22046_o: i32 = 0,

/// java: ItemInWorldManager.<init>(LWorldServer;)V
pub fn init(this_world: *WorldServer) ItemInWorldManager {
    return .{ .this_world = this_world };
}

/// java: ItemInWorldManager.func_328_a()V
pub fn func_328_a(self: *ItemInWorldManager) void {
    self.field_22051_j +%= 1;
    if (self.field_22050_k) {
        const var1 = self.field_22051_j -% self.field_22046_o;
        const var2 = self.this_world.base.getBlockId(self.field_22049_l, self.field_22048_m, self.field_22047_n);
        if (var2 != 0) {
            const var3 = Block.blocksList[@intCast(var2)].?;
            const var4 = var3.blockStrength(self.this_player.?) * @as(f32, @floatFromInt(var1 + 1));
            if (var4 >= @as(f32, 1.0)) {
                self.field_22050_k = false;
                _ = self.func_325_c(self.field_22049_l, self.field_22048_m, self.field_22047_n);
            }
        } else {
            self.field_22050_k = false;
        }
    }
}

/// java: ItemInWorldManager.func_324_a(IIII)V
pub fn func_324_a(self: *ItemInWorldManager, x: i32, y: i32, z: i32, face: i32) void {
    self.this_world.func_28096_a(null, x, y, z, face);
    self.field_22055_d = self.field_22051_j;
    const var5 = self.this_world.base.getBlockId(x, y, z);
    if (var5 > 0) {
        Block.blocksList[@intCast(var5)].?.onBlockClicked(&self.this_world.base, x, y, z, self.this_player.?);
    }
    if (var5 > 0 and Block.blocksList[@intCast(var5)].?.blockStrength(self.this_player.?) >= @as(f32, 1.0)) {
        _ = self.func_325_c(x, y, z);
    } else {
        self.field_22054_g = x;
        self.field_22053_h = y;
        self.field_22052_i = z;
    }
}

/// java: ItemInWorldManager.func_22045_b(III)V
pub fn func_22045_b(self: *ItemInWorldManager, x: i32, y: i32, z: i32) void {
    if (x == self.field_22054_g and y == self.field_22053_h and z == self.field_22052_i) {
        const var4 = self.field_22051_j -% self.field_22055_d;
        const var5 = self.this_world.base.getBlockId(x, y, z);
        if (var5 != 0) {
            const var6 = Block.blocksList[@intCast(var5)].?;
            const var7 = var6.blockStrength(self.this_player.?) * @as(f32, @floatFromInt(var4 + 1));
            if (var7 >= @as(f32, 0.7)) {
                _ = self.func_325_c(x, y, z);
            } else if (!self.field_22050_k) {
                self.field_22050_k = true;
                self.field_22049_l = x;
                self.field_22048_m = y;
                self.field_22047_n = z;
                self.field_22046_o = self.field_22055_d;
            }
        }
    }
    self.field_672_d = 0.0;
}

/// java: ItemInWorldManager.removeBlock(III)Z
pub fn removeBlock(self: *ItemInWorldManager, x: i32, y: i32, z: i32) bool {
    const var4 = Block.blocksList[@intCast(self.this_world.base.getBlockId(x, y, z))];
    const var5 = self.this_world.base.getBlockMetadata(x, y, z);
    const var6 = self.this_world.base.setBlockWithNotify(x, y, z, 0);
    if (var4 != null and var6) {
        var4.?.onBlockDestroyedByPlayer(&self.this_world.base, x, y, z, var5);
    }
    return var6;
}

/// java: ItemInWorldManager.func_325_c(III)Z
pub fn func_325_c(self: *ItemInWorldManager, x: i32, y: i32, z: i32) bool {
    const var4 = self.this_world.base.getBlockId(x, y, z);
    const var5 = self.this_world.base.getBlockMetadata(x, y, z);
    self.this_world.func_28101_a(self.this_player, 2001, x, y, z, var4 +% self.this_world.base.getBlockMetadata(x, y, z) *% 256);
    const var6 = self.removeBlock(x, y, z);
    const var7 = self.this_player.?.getCurrentEquippedItem();
    if (var7) |stack| {
        stack.onDestroyBlock(var4, x, y, z, self.this_player.?);
        if (stack.stack_size == 0) {
            stack.func_1097_a(self.this_player.?);
            self.this_player.?.destroyCurrentEquippedItem();
        }
    }
    const block = Block.blocksList[@intCast(var4)];
    if (var6 and self.this_player.?.canHarvestBlock(block)) {
        block.?.harvestBlock(&self.this_world.base, self.this_player.?, x, y, z, var5);
        // TODO(port: EntityPlayerMP)
        @panic("TODO(port: EntityPlayerMP)");
    }
    return var6;
}

/// java: ItemInWorldManager.func_6154_a(LEntityPlayer;LWorld;LItemStack;)Z
pub fn func_6154_a(_: *ItemInWorldManager, player: *EntityPlayer, world: *World, item: *ItemStack) bool {
    const var4 = item.stack_size;
    const var5 = item.useItemRightClick(world, player);
    if (var5 != item or var5.stack_size != var4) {
        // TODO(port: InventoryPlayer)
        @panic("TODO(port: InventoryPlayer)");
    } else {
        return false;
    }
}

/// java: ItemInWorldManager.activeBlockOrUseItem(LEntityPlayer;LWorld;LItemStack;IIII)Z
pub fn activeBlockOrUseItem(_: *ItemInWorldManager, player: *EntityPlayer, world: *World, item: ?*ItemStack, x: i32, y: i32, z: i32, face: i32) bool {
    const var8 = world.getBlockId(x, y, z);
    if (var8 > 0 and Block.blocksList[@intCast(var8)].?.blockActivated(world, x, y, z, player)) {
        return true;
    } else if (item) |stack| {
        return stack.useItem(player, world, x, y, z, face);
    } else {
        return false;
    }
}
