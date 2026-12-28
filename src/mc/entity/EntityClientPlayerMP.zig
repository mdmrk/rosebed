const std = @import("std");

const java = @import("java");

const Minecraft = @import("../client/Minecraft.zig");
const Session = @import("../client/Session.zig");
const NetClientHandler = @import("../net/NetClientHandler.zig");
const Packet = @import("../net/Packet.zig");
const Packet101CloseWindow = @import("../net/Packet101CloseWindow.zig");
const Packet10Flying = @import("../net/Packet10Flying.zig");
const Packet11PlayerPosition = @import("../net/Packet11PlayerPosition.zig");
const Packet12PlayerLook = @import("../net/Packet12PlayerLook.zig");
const Packet13PlayerLookMove = @import("../net/Packet13PlayerLookMove.zig");
const Packet14BlockDig = @import("../net/Packet14BlockDig.zig");
const Packet18Animation = @import("../net/Packet18Animation.zig");
const Packet19EntityAction = @import("../net/Packet19EntityAction.zig");
const Packet3Chat = @import("../net/Packet3Chat.zig");
const Packet9Respawn = @import("../net/Packet9Respawn.zig");
const StatBase = @import("../stats/StatBase.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityItem = @import("EntityItem.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityPlayer = @import("EntityPlayer.zig");
const EntityPlayerSP = @import("EntityPlayerSP.zig");

const int = java.int;
const oop = java.oop;

const EntityClientPlayerMP = @This();

pub const Base = EntityPlayerSP;

base: EntityPlayerSP = .{},
send_queue: *NetClientHandler = undefined,
field_9380_bx: i32 = 0,
field_21093_bh: bool = false,
old_pos_x: f64 = 0,
field_9378_bz: f64 = 0,
old_pos_y: f64 = 0,
old_pos_z: f64 = 0,
old_rotation_yaw: f32 = 0,
old_rotation_pitch: f32 = 0,
field_9382_bf: bool = false,
was_sneaking: bool = false,
field_12242_bi: i32 = 0,

fn asEntity(self: *EntityClientPlayerMP) *Entity {
    return oop.cast(Entity, self);
}

fn gpaOf(self: *EntityClientPlayerMP) std.mem.Allocator {
    return self.send_queue.gpa;
}

fn send(self: *EntityClientPlayerMP, packet: *Packet) void {
    self.send_queue.addToSendQueue(packet);
}

/// java: EntityClientPlayerMP.<init>(LMinecraft;LWorld;LSession;LNetClientHandler;)V
pub fn init(self: *EntityClientPlayerMP, mc: *Minecraft, world: *World, session: *const Session, handler: *NetClientHandler) std.mem.Allocator.Error!void {
    self.* = .{};
    try EntityPlayerSP.init(&self.base, .player_client_mp, mc, world, session, 0);
    self.send_queue = handler;
}

pub fn deinit(self: *EntityClientPlayerMP) void {
    self.base.deinit();
}

/// java: EntityClientPlayerMP.attackEntityFrom(LEntity;I)Z
pub fn attackEntityFrom(_: *EntityClientPlayerMP, _: ?*Entity, _: i32) bool {
    return false;
}

/// java: EntityClientPlayerMP.heal(I)V
pub fn heal(_: *EntityClientPlayerMP, _: i32) void {}

/// java: EntityClientPlayerMP.onUpdate()V
pub fn onUpdate(self: *EntityClientPlayerMP) void {
    const e = self.asEntity();
    if (e.world_obj.?.blockExists(MathHelper.floorDouble(e.pos_x), 64, MathHelper.floorDouble(e.pos_z))) {
        oop.super(EntityClientPlayerMP, "onUpdate", self, .{});
        self.func_4056_N();
    }
}

/// java: EntityClientPlayerMP.func_4056_N()V
pub fn func_4056_N(self: *EntityClientPlayerMP) void {
    const e = self.asEntity();
    const ticks = self.field_9380_bx;
    self.field_9380_bx +%= 1;
    if (ticks == 20) {
        self.sendInventoryChanged();
        self.field_9380_bx = 0;
    }

    const sneaking = oop.virtual(Entity, "isSneaking", e, .{});
    if (sneaking != self.was_sneaking) {
        if (sneaking) {
            const packet = Packet19EntityAction.initAction(self.gpaOf(), e, 1) catch @panic("OOM");
            self.send(&packet.base);
        } else {
            const packet = Packet19EntityAction.initAction(self.gpaOf(), e, 2) catch @panic("OOM");
            self.send(&packet.base);
        }

        self.was_sneaking = sneaking;
    }

    const dx = e.pos_x - self.old_pos_x;
    const dmin_y = e.bounding_box.min_y - self.field_9378_bz;
    const dy = e.pos_y - self.old_pos_y;
    const dz = e.pos_z - self.old_pos_z;
    const dyaw: f64 = e.rotation_yaw - self.old_rotation_yaw;
    const dpitch: f64 = e.rotation_pitch - self.old_rotation_pitch;
    var moved = dmin_y != 0.0 or dy != 0.0 or dx != 0.0 or dz != 0.0;
    const turned = dyaw != 0.0 or dpitch != 0.0;
    if (e.riding_entity != null) {
        if (turned) {
            const packet = Packet11PlayerPosition.initPosition(self.gpaOf(), e.motion_x, -999.0, -999.0, e.motion_z, e.on_ground) catch @panic("OOM");
            self.send(&packet.base.base);
        } else {
            const packet = Packet13PlayerLookMove.initPositionLook(self.gpaOf(), e.motion_x, -999.0, -999.0, e.motion_z, e.rotation_yaw, e.rotation_pitch, e.on_ground) catch @panic("OOM");
            self.send(&packet.base.base);
        }

        moved = false;
    } else if (moved and turned) {
        const packet = Packet13PlayerLookMove.initPositionLook(self.gpaOf(), e.pos_x, e.bounding_box.min_y, e.pos_y, e.pos_z, e.rotation_yaw, e.rotation_pitch, e.on_ground) catch @panic("OOM");
        self.send(&packet.base.base);
        self.field_12242_bi = 0;
    } else if (moved) {
        const packet = Packet11PlayerPosition.initPosition(self.gpaOf(), e.pos_x, e.bounding_box.min_y, e.pos_y, e.pos_z, e.on_ground) catch @panic("OOM");
        self.send(&packet.base.base);
        self.field_12242_bi = 0;
    } else if (turned) {
        const packet = Packet12PlayerLook.initLook(self.gpaOf(), e.rotation_yaw, e.rotation_pitch, e.on_ground) catch @panic("OOM");
        self.send(&packet.base.base);
        self.field_12242_bi = 0;
    } else {
        const packet = Packet10Flying.initOnGround(self.gpaOf(), e.on_ground) catch @panic("OOM");
        self.send(&packet.base);
        if (self.field_9382_bf == e.on_ground and self.field_12242_bi <= 200) {
            self.field_12242_bi += 1;
        } else {
            self.field_12242_bi = 0;
        }
    }

    self.field_9382_bf = e.on_ground;
    if (moved) {
        self.old_pos_x = e.pos_x;
        self.field_9378_bz = e.bounding_box.min_y;
        self.old_pos_y = e.pos_y;
        self.old_pos_z = e.pos_z;
    }

    if (turned) {
        self.old_rotation_yaw = e.rotation_yaw;
        self.old_rotation_pitch = e.rotation_pitch;
    }
}

/// java: EntityClientPlayerMP.dropCurrentItem()V
pub fn dropCurrentItem(self: *EntityClientPlayerMP) void {
    const packet = Packet14BlockDig.initDig(self.gpaOf(), 4, 0, 0, 0, 0) catch @panic("OOM");
    self.send(&packet.base);
}

/// java: EntityClientPlayerMP.sendInventoryChanged()V
fn sendInventoryChanged(_: *EntityClientPlayerMP) void {}

/// java: EntityClientPlayerMP.joinEntityItemWithWorld(LEntityItem;)V
pub fn joinEntityItemWithWorld(_: *EntityClientPlayerMP, _: *EntityItem) void {}

/// java: EntityClientPlayerMP.sendChatMessage(Ljava/lang/String;)V
pub fn sendChatMessage(self: *EntityClientPlayerMP, message: []const u8) anyerror!void {
    const packet = try Packet3Chat.initMessage(self.gpaOf(), message);
    self.send(&packet.base);
}

/// java: EntityClientPlayerMP.swingItem()V
pub fn swingItem(self: *EntityClientPlayerMP) void {
    oop.super(EntityClientPlayerMP, "swingItem", self, .{});
    const packet = Packet18Animation.initAnimation(self.gpaOf(), self.asEntity(), 1) catch @panic("OOM");
    self.send(&packet.base);
}

/// java: EntityClientPlayerMP.respawnPlayer()V
pub fn respawnPlayer(self: *EntityClientPlayerMP) void {
    self.sendInventoryChanged();
    const player: *EntityPlayer = &self.base.base;
    const packet = Packet9Respawn.initDimension(self.gpaOf(), int.i2b(player.dimension)) catch @panic("OOM");
    self.send(&packet.base);
}

/// java: EntityClientPlayerMP.damageEntity(I)V
pub fn damageEntity(self: *EntityClientPlayerMP, damage: i32) void {
    oop.cast(EntityLiving, self).health -%= damage;
}

/// java: EntityClientPlayerMP.closeScreen()V
pub fn closeScreen(self: *EntityClientPlayerMP) void {
    const player: *EntityPlayer = &self.base.base;
    const packet = Packet101CloseWindow.initWindow(self.gpaOf(), player.crafting_inventory.?.window_id) catch @panic("OOM");
    self.send(&packet.base);
    player.inventory.setItemStack(null);
    oop.super(EntityClientPlayerMP, "closeScreen", self, .{});
}

/// java: EntityClientPlayerMP.setHealth(I)V
pub fn setHealth(self: *EntityClientPlayerMP, health: i32) void {
    if (self.field_21093_bh) {
        oop.super(EntityClientPlayerMP, "setHealth", self, .{health});
    } else {
        oop.cast(EntityLiving, self).health = health;
        self.field_21093_bh = true;
    }
}

/// java: EntityClientPlayerMP.addStat(LStatBase;I)V
pub fn addStat(self: *EntityClientPlayerMP, found: ?*StatBase, amount: i32) void {
    if (found) |stat| {
        if (stat.field_27088_g) {
            oop.super(EntityClientPlayerMP, "addStat", self, .{ found, amount });
        }
    }
}

/// java: EntityClientPlayerMP.func_27027_b(LStatBase;I)V
pub fn func_27027_b(self: *EntityClientPlayerMP, found: ?*StatBase, amount: i32) void {
    if (found) |stat| {
        if (!stat.field_27088_g) {
            oop.super(EntityClientPlayerMP, "addStat", self, .{ found, amount });
        }
    }
}
