const std = @import("std");

const java = @import("java");

const Block = @import("../block/Block.zig");
const StepSound = @import("../block/StepSound.zig");
const Entity = @import("../entity/Entity.zig");
const EntityClientPlayerMP = @import("../entity/EntityClientPlayerMP.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Container = @import("../item/Container.zig");
const ItemStack = @import("../item/ItemStack.zig");
const NetClientHandler = @import("../net/NetClientHandler.zig");
const Packet102WindowClick = @import("../net/Packet102WindowClick.zig");
const Packet14BlockDig = @import("../net/Packet14BlockDig.zig");
const Packet15Place = @import("../net/Packet15Place.zig");
const Packet16BlockItemSwitch = @import("../net/Packet16BlockItemSwitch.zig");
const Packet7UseEntity = @import("../net/Packet7UseEntity.zig");
const World = @import("../world/World.zig");
const Minecraft = @import("Minecraft.zig");
const PlayerController = @import("PlayerController.zig");

const oop = java.oop;

const PlayerControllerMP = @This();

pub const Base = PlayerController;

base: PlayerController,
current_block_x: i32 = -1,
current_block_y: i32 = -1,
current_block_z: i32 = -1,
cur_block_damage: f32 = 0.0,
prev_block_damage: f32 = 0.0,
field_9441_h: f32 = 0.0,
block_hit_delay: i32 = 0,
is_hitting_block: bool = false,
net_client_handler: *NetClientHandler,
current_player_item: i32 = 0,

/// java: PlayerControllerMP.<init>(LMinecraft;LNetClientHandler;)V
pub fn init(mc: *Minecraft, net_client_handler: *NetClientHandler) PlayerControllerMP {
    var base: PlayerController = .init(mc);
    base.kind = .mp;
    return .{ .base = base, .net_client_handler = net_client_handler };
}

// Java's addToSendQueue of a `new` packet.
fn send(self: *PlayerControllerMP, made: anytype) void {
    const packet = made catch @panic("OOM");
    self.net_client_handler.addToSendQueue(&packet.base);
}

/// java: PlayerControllerMP.flipPlayer(LEntityPlayer;)V
pub fn flipPlayer(_: *PlayerControllerMP, player: *EntityPlayer) void {
    player.base.base.rotation_yaw = -180.0;
}

/// java: PlayerControllerMP.sendBlockRemoved(IIII)Z
pub fn sendBlockRemoved(self: *PlayerControllerMP, x: i32, y: i32, z: i32, face: i32) bool {
    const mc = self.base.mc;
    const id = mc.the_world.?.getBlockId(x, y, z);
    const removed = oop.super(PlayerControllerMP, "sendBlockRemoved", self, .{ x, y, z, face });
    const held = oop.virtual(EntityPlayer, "getCurrentEquippedItem", mc.the_player.?, .{});
    if (held) |stack| {
        stack.onDestroyBlock(id, x, y, z, mc.the_player.?);
        if (stack.stack_size == 0) {
            stack.func_1097_a(mc.the_player.?);
            oop.virtual(EntityPlayer, "destroyCurrentEquippedItem", mc.the_player.?, .{});
        }
    }

    return removed;
}

/// java: PlayerControllerMP.clickBlock(IIII)V
pub fn clickBlock(self: *PlayerControllerMP, x: i32, y: i32, z: i32, face: i32) void {
    const mc = self.base.mc;
    if (!self.is_hitting_block or x != self.current_block_x or y != self.current_block_y or z != self.current_block_z) {
        self.send(Packet14BlockDig.initDig(self.net_client_handler.gpa, 0, x, y, z, face));
        const id = mc.the_world.?.getBlockId(x, y, z);
        if (id > 0 and self.cur_block_damage == 0.0) {
            oop.virtual(Block, "onBlockClicked", Block.blocksList[@intCast(id)].?, .{ mc.the_world.?, x, y, z, mc.the_player.? });
        }

        if (id > 0 and oop.virtual(Block, "blockStrength", Block.blocksList[@intCast(id)].?, .{mc.the_player.?}) >= 1.0) {
            _ = oop.virtual(PlayerController, "sendBlockRemoved", &self.base, .{ x, y, z, face });
        } else {
            self.is_hitting_block = true;
            self.current_block_x = x;
            self.current_block_y = y;
            self.current_block_z = z;
            self.cur_block_damage = 0.0;
            self.prev_block_damage = 0.0;
            self.field_9441_h = 0.0;
        }
    }
}

/// java: PlayerControllerMP.resetBlockRemoving()V
pub fn resetBlockRemoving(self: *PlayerControllerMP) void {
    self.cur_block_damage = 0.0;
    self.is_hitting_block = false;
}

/// java: PlayerControllerMP.sendBlockRemoving(IIII)V
pub fn sendBlockRemoving(self: *PlayerControllerMP, x: i32, y: i32, z: i32, face: i32) void {
    const mc = self.base.mc;
    if (self.is_hitting_block) {
        self.syncCurrentPlayItem();
        if (self.block_hit_delay > 0) {
            self.block_hit_delay -%= 1;
        } else {
            if (x == self.current_block_x and y == self.current_block_y and z == self.current_block_z) {
                const id = mc.the_world.?.getBlockId(x, y, z);
                if (id == 0) {
                    self.is_hitting_block = false;
                    return;
                }

                const block = Block.blocksList[@intCast(id)].?;
                self.cur_block_damage += oop.virtual(Block, "blockStrength", block, .{mc.the_player.?});
                if (@rem(self.field_9441_h, 4.0) == 0.0) {
                    const sound = block.step_sound;
                    var buf: [StepSound.dir_buf_len]u8 = undefined;
                    const name = oop.virtual(StepSound, "placeSoundDir", sound, .{&buf});
                    const volume = (oop.virtual(StepSound, "getVolume", sound, .{}) + 1.0) / 8.0;
                    const pitch = oop.virtual(StepSound, "getPitch", sound, .{}) * 0.5;
                    mc.snd_manager.playSound(name, @as(f32, @floatFromInt(x)) + 0.5, @as(f32, @floatFromInt(y)) + 0.5, @as(f32, @floatFromInt(z)) + 0.5, volume, pitch);
                }

                self.field_9441_h += 1.0;
                if (self.cur_block_damage >= 1.0) {
                    self.is_hitting_block = false;
                    self.send(Packet14BlockDig.initDig(self.net_client_handler.gpa, 2, x, y, z, face));
                    _ = oop.virtual(PlayerController, "sendBlockRemoved", &self.base, .{ x, y, z, face });
                    self.cur_block_damage = 0.0;
                    self.prev_block_damage = 0.0;
                    self.field_9441_h = 0.0;
                    self.block_hit_delay = 5;
                }
            } else {
                oop.virtual(PlayerController, "clickBlock", &self.base, .{ x, y, z, face });
            }
        }
    }
}

/// java: PlayerControllerMP.setPartialTime(F)V
pub fn setPartialTime(self: *PlayerControllerMP, partial: f32) void {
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

/// java: PlayerControllerMP.getBlockReachDistance()F
pub fn getBlockReachDistance(_: *PlayerControllerMP) f32 {
    return 4.0;
}

/// java: PlayerControllerMP.func_717_a(LWorld;)V
pub fn func_717_a(self: *PlayerControllerMP, world: *World) void {
    oop.super(PlayerControllerMP, "func_717_a", self, .{world});
}

/// java: PlayerControllerMP.updateController()V
pub fn updateController(self: *PlayerControllerMP) void {
    self.syncCurrentPlayItem();
    self.prev_block_damage = self.cur_block_damage;
    self.base.mc.snd_manager.playRandomMusicIfReady();
}

/// java: PlayerControllerMP.syncCurrentPlayItem()V
fn syncCurrentPlayItem(self: *PlayerControllerMP) void {
    const current = self.base.mc.the_player.?.inventory.current_item;
    if (current != self.current_player_item) {
        self.current_player_item = current;
        self.send(Packet16BlockItemSwitch.initId(self.net_client_handler.gpa, self.current_player_item));
    }
}

// The packet is serialized later, with the stack as it is by then.
fn sendPlace(self: *PlayerControllerMP, player: *EntityPlayer, x: i32, y: i32, z: i32, face: i32) void {
    const held = player.inventory.getCurrentItem();
    const packet = Packet15Place.initPlace(self.net_client_handler.gpa, x, y, z, face, if (held) |stack| stack.* else null) catch @panic("OOM");
    packet.held = held;
    self.net_client_handler.addToSendQueue(&packet.base);
}

/// java: PlayerControllerMP.sendPlaceBlock(LEntityPlayer;LWorld;LItemStack;IIII)Z
pub fn sendPlaceBlock(self: *PlayerControllerMP, player: *EntityPlayer, world: *World, stack: ?*ItemStack, x: i32, y: i32, z: i32, face: i32) bool {
    self.syncCurrentPlayItem();
    self.sendPlace(player, x, y, z, face);
    return oop.super(PlayerControllerMP, "sendPlaceBlock", self, .{ player, world, stack, x, y, z, face });
}

/// java: PlayerControllerMP.sendUseItem(LEntityPlayer;LWorld;LItemStack;)Z
pub fn sendUseItem(self: *PlayerControllerMP, player: *EntityPlayer, world: *World, stack: *ItemStack) bool {
    self.syncCurrentPlayItem();
    self.sendPlace(player, -1, -1, -1, 255);
    return oop.super(PlayerControllerMP, "sendUseItem", self, .{ player, world, stack });
}

/// java: PlayerControllerMP.createPlayer(LWorld;)LEntityPlayer;
pub fn createPlayer(self: *PlayerControllerMP, world: *World) std.mem.Allocator.Error!*EntityPlayer {
    const mc = self.base.mc;
    const player = try world.gpa.create(EntityClientPlayerMP);
    try player.init(mc, world, mc.session.?, self.net_client_handler);
    return &player.base.base;
}

/// java: PlayerControllerMP.attackEntity(LEntityPlayer;LEntity;)V
pub fn attackEntity(self: *PlayerControllerMP, player: *EntityPlayer, target: *Entity) void {
    self.syncCurrentPlayItem();
    self.send(Packet7UseEntity.initUse(self.net_client_handler.gpa, player.base.base.entity_id, target.entity_id, 1));
    oop.virtual(EntityPlayer, "attackTargetEntityWithCurrentItem", player, .{target});
}

/// java: PlayerControllerMP.interactWithEntity(LEntityPlayer;LEntity;)V
pub fn interactWithEntity(self: *PlayerControllerMP, player: *EntityPlayer, target: *Entity) void {
    self.syncCurrentPlayItem();
    self.send(Packet7UseEntity.initUse(self.net_client_handler.gpa, player.base.base.entity_id, target.entity_id, 0));
    oop.virtual(EntityPlayer, "useCurrentItemOnEntity", player, .{target});
}

/// java: PlayerControllerMP.func_27174_a(IIIZLEntityPlayer;)LItemStack;
pub fn func_27174_a(self: *PlayerControllerMP, window_id: i32, slot: i32, button: i32, shift: bool, player: *EntityPlayer) ?ItemStack {
    const action = oop.virtual(Container, "func_20111_a", player.crafting_inventory.?, .{&player.inventory});
    const result = oop.super(PlayerControllerMP, "func_27174_a", self, .{ window_id, slot, button, shift, player });
    self.send(Packet102WindowClick.initClick(self.net_client_handler.gpa, window_id, slot, button, shift, result, action));
    return result;
}

/// java: PlayerControllerMP.func_20086_a(ILEntityPlayer;)V
pub fn func_20086_a(_: *PlayerControllerMP, _: i32, _: *EntityPlayer) void {}
