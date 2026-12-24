const java = @import("java");

const Block = @import("../block/Block.zig");
const StepSound = @import("../block/StepSound.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Minecraft = @import("Minecraft.zig");
const PlayerController = @import("PlayerController.zig");

const oop = java.oop;

const PlayerControllerSP = @This();

pub const Base = PlayerController;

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
    var base: PlayerController = .init(mc);
    base.kind = .sp;
    return .{ .base = base };
}

/// java: PlayerControllerSP.flipPlayer(LEntityPlayer;)V
pub fn flipPlayer(_: *PlayerControllerSP, player: *EntityPlayer) void {
    player.base.base.rotation_yaw = -180.0;
}

/// java: PlayerControllerSP.sendBlockRemoved(IIII)Z
pub fn sendBlockRemoved(self: *PlayerControllerSP, x: i32, y: i32, z: i32, face: i32) bool {
    const mc = self.base.mc;
    const id = mc.the_world.?.getBlockId(x, y, z);
    const meta = mc.the_world.?.getBlockMetadata(x, y, z);
    const removed = oop.super(PlayerControllerSP, "sendBlockRemoved", self, .{ x, y, z, face });
    const held = oop.virtual(EntityPlayer, "getCurrentEquippedItem", mc.the_player.?, .{});
    const harvest = oop.virtual(EntityPlayer, "canHarvestBlock", mc.the_player.?, .{Block.blocksList[@intCast(id)].?});
    if (held) |stack| {
        stack.onDestroyBlock(id, x, y, z, mc.the_player.?);
        if (stack.stack_size == 0) {
            stack.func_1097_a(mc.the_player.?);
            oop.virtual(EntityPlayer, "destroyCurrentEquippedItem", mc.the_player.?, .{});
        }
    }

    if (removed and harvest) {
        oop.virtual(Block, "harvestBlock", Block.blocksList[@intCast(id)].?, .{ mc.the_world.?, mc.the_player.?, x, y, z, meta });
    }

    return removed;
}

/// java: PlayerControllerSP.clickBlock(IIII)V
pub fn clickBlock(self: *PlayerControllerSP, x: i32, y: i32, z: i32, face: i32) void {
    const mc = self.base.mc;
    mc.the_world.?.onBlockHit(mc.the_player, x, y, z, face);
    const id = mc.the_world.?.getBlockId(x, y, z);
    if (id > 0 and self.cur_block_damage == 0.0) {
        oop.virtual(Block, "onBlockClicked", Block.blocksList[@intCast(id)].?, .{ mc.the_world.?, x, y, z, mc.the_player.? });
    }

    if (id > 0 and oop.virtual(Block, "blockStrength", Block.blocksList[@intCast(id)].?, .{mc.the_player.?}) >= 1.0) {
        _ = oop.virtual(PlayerController, "sendBlockRemoved", &self.base, .{ x, y, z, face });
    }
}

/// java: PlayerControllerSP.resetBlockRemoving()V
pub fn resetBlockRemoving(self: *PlayerControllerSP) void {
    self.cur_block_damage = 0.0;
    self.block_hit_wait = 0;
}

/// java: PlayerControllerSP.sendBlockRemoving(IIII)V
pub fn sendBlockRemoving(self: *PlayerControllerSP, x: i32, y: i32, z: i32, face: i32) void {
    const mc = self.base.mc;
    if (self.block_hit_wait > 0) {
        self.block_hit_wait -%= 1;
    } else {
        if (x == self.field_1074_c and y == self.field_1073_d and z == self.field_1072_e) {
            const id = mc.the_world.?.getBlockId(x, y, z);
            if (id == 0) return;

            const block = Block.blocksList[@intCast(id)].?;
            self.cur_block_damage += oop.virtual(Block, "blockStrength", block, .{mc.the_player.?});
            if (@rem(self.field_1069_h, 4.0) == 0.0) {
                const sound = block.step_sound;
                var buf: [StepSound.dir_buf_len]u8 = undefined;
                const name = oop.virtual(StepSound, "placeSoundDir", sound, .{&buf});
                const volume = (oop.virtual(StepSound, "getVolume", sound, .{}) + 1.0) / 8.0;
                const pitch = oop.virtual(StepSound, "getPitch", sound, .{}) * 0.5;
                mc.snd_manager.playSound(name, @as(f32, @floatFromInt(x)) + 0.5, @as(f32, @floatFromInt(y)) + 0.5, @as(f32, @floatFromInt(z)) + 0.5, volume, pitch);
            }

            self.field_1069_h += 1.0;
            if (self.cur_block_damage >= 1.0) {
                _ = oop.virtual(PlayerController, "sendBlockRemoved", &self.base, .{ x, y, z, face });
                self.cur_block_damage = 0.0;
                self.prev_block_damage = 0.0;
                self.field_1069_h = 0.0;
                self.block_hit_wait = 5;
            }
        } else {
            self.cur_block_damage = 0.0;
            self.prev_block_damage = 0.0;
            self.field_1069_h = 0.0;
            self.field_1074_c = x;
            self.field_1073_d = y;
            self.field_1072_e = z;
        }
    }
}

/// java: PlayerControllerSP.setPartialTime(F)V
pub fn setPartialTime(self: *PlayerControllerSP, partial: f32) void {
    const mc = self.base.mc;
    if (self.cur_block_damage <= 0.0) {
        mc.ingame_gui.damage_gui_partial_time = 0.0;
        mc.render_global.damage_partial_time = 0.0;
    } else {
        const damage = self.prev_block_damage + (self.cur_block_damage - self.prev_block_damage) * partial;
        mc.ingame_gui.damage_gui_partial_time = damage;
        mc.render_global.damage_partial_time = damage;
    }
}

/// java: PlayerControllerSP.getBlockReachDistance()F
pub fn getBlockReachDistance(_: *PlayerControllerSP) f32 {
    return 4.0;
}

/// java: PlayerControllerSP.func_717_a(LWorld;)V
pub fn func_717_a(self: *PlayerControllerSP, world: *World) void {
    oop.super(PlayerControllerSP, "func_717_a", self, .{world});
}

/// java: PlayerControllerSP.updateController()V
pub fn updateController(self: *PlayerControllerSP) void {
    self.prev_block_damage = self.cur_block_damage;
    self.base.mc.snd_manager.playRandomMusicIfReady();
}
