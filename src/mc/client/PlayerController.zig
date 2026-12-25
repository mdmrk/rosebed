const std = @import("std");

const java = @import("java");

const Block = @import("../block/Block.zig");
const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Container = @import("../item/Container.zig");
const ItemStack = @import("../item/ItemStack.zig");
const World = @import("../world/World.zig");
const Minecraft = @import("Minecraft.zig");

const oop = java.oop;

const PlayerController = @This();

pub const Kind = enum {
    plain,
    sp,
    controller_test,
    mp,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => PlayerController,
            .sp => @import("PlayerControllerSP.zig"),
            .controller_test => @import("PlayerControllerTest.zig"),
            .mp => @import("PlayerControllerMP.zig"),
        };
    }
};

kind: Kind = .plain,
mc: *Minecraft,
field_1064_b: bool = false,
/// What a Java subclass does with a container screen's calls (a test's).
window_override: ?*const WindowOverride = null,

pub const WindowOverride = struct {
    click: *const fn (i32, i32, i32, bool, *EntityPlayer) void,
    close: *const fn (i32, *EntityPlayer) void,
};

/// java: PlayerController.<init>(LMinecraft;)V
pub fn init(mc: *Minecraft) PlayerController {
    return .{ .mc = mc };
}

/// java: PlayerController.func_717_a(LWorld;)V
pub fn func_717_a(_: *PlayerController, _: *World) void {}

/// java: PlayerController.clickBlock(IIII)V
pub fn clickBlock(self: *PlayerController, x: i32, y: i32, z: i32, face: i32) void {
    self.mc.the_world.?.onBlockHit(self.mc.the_player, x, y, z, face);
    _ = oop.virtual(PlayerController, "sendBlockRemoved", self, .{ x, y, z, face });
}

/// java: PlayerController.sendBlockRemoved(IIII)Z
pub fn sendBlockRemoved(self: *PlayerController, x: i32, y: i32, z: i32, _: i32) bool {
    const world = self.mc.the_world.?;
    const found = Block.blocksList[@intCast(world.getBlockId(x, y, z))];
    world.playAuxSFX(2001, x, y, z, found.?.block_id +% world.getBlockMetadata(x, y, z) *% 256);
    const meta = world.getBlockMetadata(x, y, z);
    const removed = world.setBlockWithNotify(x, y, z, 0);
    if (found) |block| {
        if (removed) oop.virtual(Block, "onBlockDestroyedByPlayer", block, .{ world, x, y, z, meta });
    }

    return removed;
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
pub fn sendUseItem(_: *PlayerController, player: *EntityPlayer, world: *World, stack: *ItemStack) bool {
    const size = stack.stack_size;
    const result = stack.useItemRightClick(world, player);
    if (result != stack or result.stack_size != size) {
        const current: usize = @intCast(player.inventory.current_item);
        player.inventory.main_inventory[current] = result;
        if (result.stack_size == 0) {
            player.inventory.main_inventory[current] = null;
        }

        return true;
    } else {
        return false;
    }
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
pub fn sendPlaceBlock(_: *PlayerController, player: *EntityPlayer, world: *World, stack: ?*ItemStack, x: i32, y: i32, z: i32, face: i32) bool {
    const id = world.getBlockId(x, y, z);
    if (id > 0 and oop.virtual(Block, "blockActivated", Block.blocksList[@intCast(id)].?, .{ world, x, y, z, player })) return true;
    return if (stack) |held| held.useItem(player, world, x, y, z, face) else false;
}

pub fn createPlayer(self: *PlayerController, world: *World) std.mem.Allocator.Error!*EntityPlayer {
    // TODO(port: client-10) EntityPlayerSP: only what its constructor sets on EntityPlayer
    const player = try world.gpa.create(EntityPlayer);
    player.* = .{};
    player.init(.player, world);
    if (self.mc.session.?.username.len > 0) player.username = self.mc.session.?.username;
    player.dimension = world.worldProvider().world_type;
    return player;
}

/// java: PlayerController.interactWithEntity(LEntityPlayer;LEntity;)V
pub fn interactWithEntity(_: *PlayerController, player: *EntityPlayer, target: *Entity) void {
    oop.virtual(EntityPlayer, "useCurrentItemOnEntity", player, .{target});
}

/// java: PlayerController.attackEntity(LEntityPlayer;LEntity;)V
pub fn attackEntity(_: *PlayerController, player: *EntityPlayer, target: *Entity) void {
    oop.virtual(EntityPlayer, "attackTargetEntityWithCurrentItem", player, .{target});
}

/// java: PlayerController.func_27174_a(IIIZLEntityPlayer;)LItemStack;
pub fn func_27174_a(self: *PlayerController, window: i32, slot: i32, button: i32, shift: bool, player: *EntityPlayer) ?ItemStack {
    if (self.window_override) |override| {
        override.click(window, slot, button, shift, player);
        return null;
    }
    return oop.virtual(Container, "func_27280_a", player.crafting_inventory.?, .{ slot, button, shift, player });
}

/// java: PlayerController.func_20086_a(ILEntityPlayer;)V
pub fn func_20086_a(self: *PlayerController, window: i32, player: *EntityPlayer) void {
    if (self.window_override) |override| return override.close(window, player);
    oop.virtual(Container, "onCraftGuiClosed", player.crafting_inventory.?, .{player});
    player.crafting_inventory = player.inventory_slots;
}
