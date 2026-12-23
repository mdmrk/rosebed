const World = @import("../world/World.zig");
const std = @import("std");

const java = @import("java");

const Block = @import("../block/Block.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const ItemStack = @import("../item/ItemStack.zig");
const Minecraft = @import("Minecraft.zig");
const PlayerController = @import("PlayerController.zig");

const PlayerControllerSP = @This();

pub const Base = PlayerController;

pub const Kind = enum {
    sp,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .sp => PlayerControllerSP,
        };
    }
};

kind: Kind = .sp,
base: PlayerController,
field_1074_c: i32 = -1,
field_1073_d: i32 = -1,
field_1072_e: i32 = -1,
cur_block_damage: f32 = 0.0,
prev_block_damage: f32 = 0.0,
field_1069_h: f32 = 0.0,
block_hit_wait: i32 = 0,

/// java: PlayerControllerSP.<init>(LMinecraft;)V
pub fn init(mc: *Minecraft) PlayerControllerSP {
    var self = PlayerControllerSP{ .base = PlayerController.init(mc) };
    self.base.kind = .player_controller_sp;
    return self;
}

/// java: PlayerControllerSP.flipPlayer(LEntityPlayer;)V
pub fn flipPlayer(_: *PlayerControllerSP, player: *EntityPlayer) void {
    player.base.base.rotation_yaw = -180.0;
}

/// java: PlayerControllerSP.sendBlockRemoved(IIII)Z
pub fn sendBlockRemoved(_: *PlayerControllerSP, _: i32, _: i32, _: i32, _: i32) bool {
    // TODO(port: client-1) needs Minecraft.thePlayer/theWorld and EntityPlayer.destroyCurrentEquippedItem.
    @panic("TODO(port: client-1)");
}

/// java: PlayerControllerSP.clickBlock(IIII)V
pub fn clickBlock(_: *PlayerControllerSP, _: i32, _: i32, _: i32, _: i32) void {
    // TODO(port: client-1) needs Minecraft.theWorld/thePlayer.
    @panic("TODO(port: client-1)");
}

/// java: PlayerControllerSP.resetBlockRemoving()V
pub fn resetBlockRemoving(self: *PlayerControllerSP) void {
    self.cur_block_damage = 0.0;
    self.block_hit_wait = 0;
}

/// java: PlayerControllerSP.sendBlockRemoving(IIII)V
pub fn sendBlockRemoving(_: *PlayerControllerSP, _: i32, _: i32, _: i32, _: i32) void {
    // TODO(port: sound) Minecraft.sndManager (playSound) and Minecraft.theWorld/thePlayer are not ported.
    @panic("TODO(port: sound)");
}

/// java: PlayerControllerSP.setPartialTime(F)V
pub fn setPartialTime(_: *PlayerControllerSP, _: f32) void {
    // TODO(port: GuiIngame) Minecraft.ingameGUI.damageGuiPartialTime and renderGlobal.damagePartialTime.
    @panic("TODO(port: GuiIngame)");
}

/// java: PlayerControllerSP.getBlockReachDistance()F
pub fn getBlockReachDistance(_: *PlayerControllerSP) f32 {
    return 4.0;
}

/// java: PlayerControllerSP.func_717_a(LWorld;)V
pub fn func_717_a(self: *PlayerControllerSP, world: *World) void {
    self.base.func_717_a(world);
}

/// java: PlayerControllerSP.updateController()V
pub fn updateController(_: *PlayerControllerSP) void {
    // TODO(port: sound) Minecraft.sndManager.playRandomMusicIfReady is not ported.
    @panic("TODO(port: sound)");
}
