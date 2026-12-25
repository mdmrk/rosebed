const std = @import("std");

const java = @import("java");

const TileEntityDispenser = @import("../block/TileEntityDispenser.zig");
const TileEntityFurnace = @import("../block/TileEntityFurnace.zig");
const TileEntitySign = @import("../block/TileEntitySign.zig");
const Minecraft = @import("../client/Minecraft.zig");
const MouseFilter = @import("../client/MouseFilter.zig");
const MovementInput = @import("../client/MovementInput.zig");
const MovementInputFromOptions = @import("../client/MovementInputFromOptions.zig");
const Session = @import("../client/Session.zig");
const IInventory = @import("../item/IInventory.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const Achievement = @import("../stats/Achievement.zig");
const AchievementList = @import("../stats/AchievementList.zig");
const StatBase = @import("../stats/StatBase.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityPickupFX = @import("EntityPickupFX.zig");
const EntityPlayer = @import("EntityPlayer.zig");
const InventoryPlayer = @import("InventoryPlayer.zig");

const int = java.int;
const oop = java.oop;

const EntityPlayerSP = @This();

pub const Base = EntityPlayer;

base: EntityPlayer = .{},
movement_input: ?*MovementInput = null,
// Where Java's new MovementInputFromOptions lives.
options_input: ?MovementInputFromOptions = null,
mc: *Minecraft = undefined,
field_21903_bj: MouseFilter = .{},
field_21904_bk: MouseFilter = .{},
field_21902_bl: MouseFilter = .{},
// Stands for the override of the probe player of a parity test.
chat_hook: ?*const fn (*EntityPlayerSP, []const u8) void = null,

fn asEntity(self: *EntityPlayerSP) *Entity {
    return &self.base.base.base;
}

fn living(self: *EntityPlayerSP) *EntityLiving {
    return &self.base.base;
}

fn display(self: *EntityPlayerSP, screen: ?*Minecraft.GuiScreen) void {
    self.mc.displayGuiScreen(screen) catch |e| std.debug.panic("displayGuiScreen: {s}", .{@errorName(e)});
}

/// java: EntityPlayerSP.<init>(LMinecraft;LWorld;LSession;I)V
pub fn init(self: *EntityPlayerSP, kind: Entity.Kind, mc: *Minecraft, world: *World, session: *const Session, dimension: i32) std.mem.Allocator.Error!void {
    self.* = .{};
    self.base.init(kind, world);
    self.mc = mc;
    self.base.dimension = dimension;
    if (session.username.len > 0) {
        const e = self.asEntity();
        e.skin_url = try std.fmt.allocPrint(e.gpa, "http://s3.amazonaws.com/MinecraftSkins/{s}.png", .{session.username});
    }

    self.base.username = session.username;
}

// The garbage collector's part.
pub fn deinit(self: *EntityPlayerSP) void {
    const e = self.asEntity();
    if (e.skin_url) |url| e.gpa.free(url);
    e.skin_url = null;
    self.base.deinit();
}

// Java's `movementInput = new MovementInputFromOptions(...)`.
pub fn setMovementInput(self: *EntityPlayerSP, input: MovementInputFromOptions) void {
    self.options_input = input;
    self.movement_input = &self.options_input.?.base;
}

/// java: EntityPlayerSP.moveEntity(DDD)V
pub fn moveEntity(self: *EntityPlayerSP, x: f64, y: f64, z: f64) void {
    oop.super(EntityPlayerSP, "moveEntity", self, .{ x, y, z });
}

/// java: EntityPlayerSP.updatePlayerActionState()V
pub fn updatePlayerActionState(self: *EntityPlayerSP) void {
    oop.super(EntityPlayerSP, "updatePlayerActionState", self, .{});
    const input = self.movement_input.?;
    self.living().move_strafing = input.move_strafe;
    self.living().move_forward = input.move_forward;
    self.living().is_jumping = input.jump;
}

/// java: EntityPlayerSP.onLivingUpdate()V
pub fn onLivingUpdate(self: *EntityPlayerSP) void {
    const mc = self.mc;
    const player = &self.base;
    const e = self.asEntity();
    if (!mc.stat_file_writer.hasAchievementUnlocked(AchievementList.openInventory.?)) {
        mc.gui_achievement.queueAchievementInformation(AchievementList.openInventory.?) catch @panic("OOM");
    }

    player.prev_time_in_portal = player.time_in_portal;
    if (player.in_portal) {
        if (!e.world_obj.?.multiplayer_world and e.riding_entity != null) {
            oop.virtual(Entity, "mountEntity", e, .{null});
        }

        if (mc.current_screen != null) {
            self.display(null);
        }

        if (player.time_in_portal == 0.0) {
            mc.snd_manager.playSoundFX("portal.trigger", 1.0, e.rand.nextFloat() * 0.4 + 0.8);
        }

        player.time_in_portal += 0.0125;
        if (player.time_in_portal >= 1.0) {
            player.time_in_portal = 1.0;
            if (!e.world_obj.?.multiplayer_world) {
                player.time_until_portal = 10;
                mc.snd_manager.playSoundFX("portal.travel", 1.0, e.rand.nextFloat() * 0.4 + 0.8);
                mc.usePortal() catch |err| std.debug.panic("usePortal: {s}", .{@errorName(err)});
            }
        }

        player.in_portal = false;
    } else {
        if (player.time_in_portal > 0.0) {
            player.time_in_portal -= 0.05;
        }

        if (player.time_in_portal < 0.0) {
            player.time_in_portal = 0.0;
        }
    }

    if (player.time_until_portal > 0) {
        player.time_until_portal -%= 1;
    }

    const input = self.movement_input.?;
    input.updatePlayerMoveStateVirtual(player);
    if (input.sneak and e.y_size < 0.2) {
        e.y_size = 0.2;
    }

    self.pushOut(-1.0, 1.0);
    self.pushOut(-1.0, -1.0);
    self.pushOut(1.0, -1.0);
    self.pushOut(1.0, 1.0);
    oop.super(EntityPlayerSP, "onLivingUpdate", self, .{});
}

// One of the four corner calls of onLivingUpdate; the position and box are read anew for each.
fn pushOut(self: *EntityPlayerSP, side_x: f64, side_z: f64) void {
    const e = self.asEntity();
    const x = e.pos_x + side_x * (@as(f64, e.width) * 0.35);
    const z = e.pos_z + side_z * (@as(f64, e.width) * 0.35);
    _ = oop.virtual(Entity, "pushOutOfBlocks", e, .{ x, e.bounding_box.min_y + 0.5, z });
}

/// java: EntityPlayerSP.resetPlayerKeyState()V
pub fn resetPlayerKeyState(self: *EntityPlayerSP) void {
    self.movement_input.?.resetKey();
}

/// java: EntityPlayerSP.handleKeyPress(IZ)V
pub fn handleKeyPress(self: *EntityPlayerSP, key: i32, pressed: bool) void {
    self.movement_input.?.checkKey(key, pressed);
}

/// java: EntityPlayerSP.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityPlayerSP, tag: *NBTTagCompound) void {
    oop.super(EntityPlayerSP, "writeEntityToNBT", self, .{tag});
    tag.setInteger("Score", self.base.score) catch @panic("OOM");
}

/// java: EntityPlayerSP.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityPlayerSP, tag: *NBTTagCompound) void {
    oop.super(EntityPlayerSP, "readEntityFromNBT", self, .{tag});
    self.base.score = tag.getInteger("Score");
}

/// java: EntityPlayerSP.closeScreen()V
pub fn closeScreen(self: *EntityPlayerSP) void {
    oop.super(EntityPlayerSP, "closeScreen", self, .{});
    self.display(null);
}

/// java: EntityPlayerSP.displayGUIEditSign(LTileEntitySign;)V
pub fn displayGUIEditSign(self: *EntityPlayerSP, sign: *TileEntitySign) void {
    self.display(self.mc.newEditSign(sign));
}

/// java: EntityPlayerSP.displayGUIChest(LIInventory;)V
pub fn displayGUIChest(self: *EntityPlayerSP, chest: ?IInventory) void {
    const own = IInventory.from(InventoryPlayer, &self.base.inventory);
    self.display(self.mc.newChest(own, chest.?) catch @panic("OOM"));
}

/// java: EntityPlayerSP.displayWorkbenchGUI(III)V
pub fn displayWorkbenchGUI(self: *EntityPlayerSP, x: i32, y: i32, z: i32) void {
    self.display(self.mc.newCrafting(&self.base.inventory, self.asEntity().world_obj.?, x, y, z) catch @panic("OOM"));
}

/// java: EntityPlayerSP.displayGUIFurnace(LTileEntityFurnace;)V
pub fn displayGUIFurnace(self: *EntityPlayerSP, furnace: *TileEntityFurnace) void {
    self.display(self.mc.newFurnace(&self.base.inventory, furnace) catch @panic("OOM"));
}

/// java: EntityPlayerSP.displayGUIDispenser(LTileEntityDispenser;)V
pub fn displayGUIDispenser(self: *EntityPlayerSP, dispenser: *TileEntityDispenser) void {
    self.display(self.mc.newDispenser(&self.base.inventory, dispenser) catch @panic("OOM"));
}

/// java: EntityPlayerSP.onItemPickup(LEntity;I)V
pub fn onItemPickup(self: *EntityPlayerSP, entity: *Entity, _: i32) void {
    self.mc.effect_renderer.addEffect(EntityPickupFX.init(self.mc.the_world.?, entity, oop.cast(Entity, self), -0.5).base.handle());
}

/// java: EntityPlayerSP.getPlayerArmorValue()I
pub fn getPlayerArmorValue(self: *EntityPlayerSP) i32 {
    return self.base.inventory.getTotalArmorValue();
}

/// java: EntityPlayerSP.sendChatMessage(Ljava/lang/String;)V
pub fn sendChatMessage(self: *EntityPlayerSP, message: []const u8) anyerror!void {
    if (self.chat_hook) |hook| hook(self, message);
}

/// java: EntityPlayerSP.isSneaking()Z
pub fn isSneaking(self: *EntityPlayerSP) bool {
    return self.movement_input.?.sneak and !self.base.sleeping;
}

/// java: EntityPlayerSP.setHealth(I)V
pub fn setHealth(self: *EntityPlayerSP, health: i32) void {
    const body = self.living();
    const damage = body.health -% health;
    if (damage <= 0) {
        body.health = health;
        if (damage < 0) {
            body.base.hearts_life = int.idiv(body.hearts_halves_life, 2);
        }
    } else {
        body.field_9346_af = damage;
        body.prev_health = body.health;
        body.base.hearts_life = body.hearts_halves_life;
        oop.virtual(EntityLiving, "damageEntity", body, .{damage});
        body.max_hurt_time = 10;
        body.hurt_time = 10;
    }
}

/// java: EntityPlayerSP.respawnPlayer()V
pub fn respawnPlayer(self: *EntityPlayerSP) void {
    self.mc.respawn(false, 0) catch |e| std.debug.panic("respawn: {s}", .{@errorName(e)});
}

/// java: EntityPlayerSP.func_6420_o()V
pub fn func_6420_o(_: *EntityPlayerSP) void {}

/// java: EntityPlayerSP.addChatMessage(Ljava/lang/String;)V
pub fn addChatMessage(self: *EntityPlayerSP, key: []const u8) void {
    self.mc.ingame_gui.addChatMessageTranslate(key);
}

/// java: EntityPlayerSP.addStat(LStatBase;I)V
pub fn addStat(self: *EntityPlayerSP, found: ?*StatBase, amount: i32) void {
    const stat = found orelse return;
    if (oop.virtual(StatBase, "func_25067_a", stat, .{})) {
        const achievement = oop.cast(Achievement, stat);
        const writer = self.mc.stat_file_writer;
        if (achievement.parent_achievement == null or writer.hasAchievementUnlocked(achievement.parent_achievement.?)) {
            if (!writer.hasAchievementUnlocked(achievement)) {
                self.mc.gui_achievement.queueTakenAchievement(achievement);
            }

            writer.readStat(stat, amount) catch @panic("OOM");
        }
    } else {
        self.mc.stat_file_writer.readStat(stat, amount) catch @panic("OOM");
    }
}

/// java: EntityPlayerSP.isBlockTranslucent(III)Z
fn isBlockTranslucent(self: *EntityPlayerSP, x: i32, y: i32, z: i32) bool {
    return self.asEntity().world_obj.?.isBlockNormalCube(x, y, z);
}

/// java: EntityPlayerSP.pushOutOfBlocks(DDD)Z
pub fn pushOutOfBlocks(self: *EntityPlayerSP, px: f64, py: f64, pz: f64) bool {
    const x = MathHelper.floorDouble(px);
    const y = MathHelper.floorDouble(py);
    const z = MathHelper.floorDouble(pz);
    const fx = px - @as(f64, @floatFromInt(x));
    const fz = pz - @as(f64, @floatFromInt(z));
    if (self.isBlockTranslucent(x, y, z) or self.isBlockTranslucent(x, y +% 1, z)) {
        const west = !self.isBlockTranslucent(x -% 1, y, z) and !self.isBlockTranslucent(x -% 1, y +% 1, z);
        const east = !self.isBlockTranslucent(x +% 1, y, z) and !self.isBlockTranslucent(x +% 1, y +% 1, z);
        const north = !self.isBlockTranslucent(x, y, z -% 1) and !self.isBlockTranslucent(x, y +% 1, z -% 1);
        const south = !self.isBlockTranslucent(x, y, z +% 1) and !self.isBlockTranslucent(x, y +% 1, z +% 1);
        var side: i8 = -1;
        var best: f64 = 9999.0;
        if (west and fx < best) {
            best = fx;
            side = 0;
        }

        if (east and 1.0 - fx < best) {
            best = 1.0 - fx;
            side = 1;
        }

        if (north and fz < best) {
            best = fz;
            side = 4;
        }

        if (south and 1.0 - fz < best) {
            best = 1.0 - fz;
            side = 5;
        }

        const speed: f32 = 0.1;
        const e = self.asEntity();
        if (side == 0) e.motion_x = @as(f64, -speed);
        if (side == 1) e.motion_x = @as(f64, speed);
        if (side == 4) e.motion_z = @as(f64, -speed);
        if (side == 5) e.motion_z = @as(f64, speed);
    }

    return false;
}
