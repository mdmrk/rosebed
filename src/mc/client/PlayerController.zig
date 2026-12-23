const std = @import("std");

const java = @import("java");

const Block = @import("../block/Block.zig");
const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const ItemStack = @import("../item/ItemStack.zig");
const Minecraft = @import("Minecraft.zig");
const World = @import("../world/World.zig");

const PlayerController = @This();

pub const Kind = enum {
    plain,
    player_controller_sp,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => PlayerController,
            .player_controller_sp => @import("PlayerControllerSP.zig"),
        };
    }
};

kind: Kind = .plain,
mc: *Minecraft,
field_1064_b: bool = false,

/// java: PlayerController.<init>(LMinecraft;)V
pub fn init(mc: *Minecraft) PlayerController {
    return .{ .mc = mc };
}

/// java: PlayerController.func_717_a(LWorld;)V
pub fn func_717_a(_: *PlayerController, _: *World) void {}

/// java: PlayerController.clickBlock(IIII)V
pub fn clickBlock(_: *PlayerController, _: i32, _: i32, _: i32, _: i32) void {
    // TODO(port: client-1) Minecraft.theWorld/thePlayer, World.onBlockHit and the vtable slot for
    // sendBlockRemoved are not reachable yet, so the body cannot be written without hiding behaviour.
    @panic("TODO(port: client-1)");
}

/// java: PlayerController.sendBlockRemoved(IIII)Z
pub fn sendBlockRemoved(_: *PlayerController, _: i32, _: i32, _: i32, _: i32) bool {
    // TODO(port: client-1) needs World.func_28106_e and a vtable call for the overridden slot.
    @panic("TODO(port: client-1)");
}

/// java: PlayerController.sendBlockRemoving(IIII)V
pub fn sendBlockRemoving(_: *PlayerController, _: i32, _: i32, _: i32, _: i32) void {}

/// java: PlayerController.resetBlockRemoving()V
pub fn resetBlockRemoving(_: *PlayerController) void {}

/// java: PlayerController.setPartialTime(F)V
pub fn setPartialTime(_: *PlayerController, _: f32) void {}

/// java: PlayerController.getBlockReachDistance()F
pub fn getBlockReachDistance(_: *PlayerController) f32 {
    return 5.0;
}

/// java: PlayerController.sendUseItem(LEntityPlayer;LWorld;LItemStack;)Z
pub fn sendUseItem(_: *PlayerController, _: *EntityPlayer, _: *World, _: *ItemStack) bool {
    // TODO(port: client-10) InventoryPlayer.mainInventory/currentItem and ItemStack.useItemRightClick
    // are not on the ported surface yet.
    @panic("TODO(port: client-10)");
}

/// java: PlayerController.flipPlayer(LEntityPlayer;)V
pub fn flipPlayer(_: *PlayerController, _: *EntityPlayer) void {}

/// java: PlayerController.updateController()V
pub fn updateController(_: *PlayerController) void {}

/// java: PlayerController.shouldDrawHUD()Z
pub fn shouldDrawHUD(_: *PlayerController) bool {
    return true;
}

/// java: PlayerController.func_6473_b(LEntityPlayer;)V
pub fn func_6473_b(_: *PlayerController, _: *EntityPlayer) void {}

/// java: PlayerController.sendPlaceBlock(LEntityPlayer;LWorld;LItemStack;IIII)Z
pub fn sendPlaceBlock(_: *PlayerController, player: *EntityPlayer, world: *World, stack: ?*ItemStack, x: i32, y: i32, z: i32, side: i32) bool {
    const id = world.getBlockId(x, y, z);
    if (id > 0) {
        const block = Block.blocksList[@intCast(id)].?;
        if (block.blockActivated(world, x, y, z, player)) return true;
    }
    if (stack) |s| return s.useItem(player, world, x, y, z, side);
    return false;
}

/// java: PlayerController.createPlayer(LWorld;)LEntityPlayer;
pub fn createPlayer(_: *PlayerController, _: std.mem.Allocator, _: *World) !*EntityPlayer {
    // TODO(port: client-10) EntityPlayerSP and Minecraft.session are not ported.
    @panic("TODO(port: client-10)");
}

/// java: PlayerController.interactWithEntity(LEntityPlayer;LEntity;)V
pub fn interactWithEntity(_: *PlayerController, player: *EntityPlayer, entity: *Entity) void {
    player.useCurrentItemOnEntity(entity);
}

/// java: PlayerController.attackEntity(LEntityPlayer;LEntity;)V
pub fn attackEntity(_: *PlayerController, player: *EntityPlayer, entity: *Entity) void {
    player.attackTargetEntityWithCurrentItem(entity);
}

/// java: PlayerController.func_27174_a(IIIZLEntityPlayer;)LItemStack;
pub fn func_27174_a(_: *PlayerController, _: i32, _: i32, _: i32, _: bool, _: *EntityPlayer) ?*ItemStack {
    // TODO(port: containers) EntityPlayer.craftingInventory is not ported.
    @panic("TODO(port: containers)");
}

/// java: PlayerController.func_20086_a(ILEntityPlayer;)V
pub fn func_20086_a(_: *PlayerController, _: i32, _: *EntityPlayer) void {
    // TODO(port: containers) EntityPlayer.craftingInventory and inventorySlots are not ported.
    @panic("TODO(port: containers)");
}
