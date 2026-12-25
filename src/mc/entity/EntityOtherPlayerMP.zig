const std = @import("std");

const java = @import("java");

const ItemStack = @import("../item/ItemStack.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityPlayer = @import("EntityPlayer.zig");

const oop = java.oop;

const EntityOtherPlayerMP = @This();

pub const Base = EntityPlayer;

base: EntityPlayer = .{ .base = .{ .base = .{ .kind = .other_player_mp } } },
field_785_bg: i32 = 0,
field_784_bh: f64 = 0,
field_783_bi: f64 = 0,
field_782_bj: f64 = 0,
field_780_bk: f64 = 0,
field_786_bl: f64 = 0,
field_20924_a: f32 = 0.0,

/// java: EntityOtherPlayerMP.<init>(LWorld;Ljava/lang/String;)V
pub fn init(world: *World, name: []const u8) std.mem.Allocator.Error!*EntityOtherPlayerMP {
    const self = try world.gpa.create(EntityOtherPlayerMP);
    self.* = .{};
    EntityPlayer.init(&self.base, .other_player_mp, world);
    const e = oop.cast(Entity, self);
    self.base.username = try e.gpa.dupe(u8, name);
    e.y_offset = 0.0;
    e.step_height = 0.0;
    if (name.len > 0) {
        e.skin_url = try std.fmt.allocPrint(e.gpa, "http://s3.amazonaws.com/MinecraftSkins/{s}.png", .{name});
    }

    e.no_clip = true;
    self.base.field_22062_y = 0.25;
    e.render_distance_weight = 10.0;
    return self;
}

// The garbage collector's part.
pub fn deinit(self: *EntityOtherPlayerMP) void {
    const e = oop.cast(Entity, self);
    const gpa = e.gpa;
    gpa.free(self.base.username);
    if (e.skin_url) |url| gpa.free(url);
    e.skin_url = null;
    self.base.deinit();
}

/// java: EntityOtherPlayerMP.resetHeight()V
pub fn resetHeight(self: *EntityOtherPlayerMP) void {
    oop.cast(Entity, self).y_offset = 0.0;
}

/// java: EntityOtherPlayerMP.attackEntityFrom(LEntity;I)Z
pub fn attackEntityFrom(_: *EntityOtherPlayerMP, _: ?*Entity, _: i32) bool {
    return true;
}

/// java: EntityOtherPlayerMP.setPositionAndRotation2(DDDFFI)V
pub fn setPositionAndRotation2(self: *EntityOtherPlayerMP, x: f64, y: f64, z: f64, yaw: f32, pitch: f32, increments: i32) void {
    self.field_784_bh = x;
    self.field_783_bi = y;
    self.field_782_bj = z;
    self.field_780_bk = yaw;
    self.field_786_bl = pitch;
    self.field_785_bg = increments;
}

/// java: EntityOtherPlayerMP.onUpdate()V
pub fn onUpdate(self: *EntityOtherPlayerMP) void {
    self.base.field_22062_y = 0.0;
    oop.super(EntityOtherPlayerMP, "onUpdate", self, .{});
    const living = &self.base.base;
    const e = &living.base;
    living.field_705_q = living.field_704_r;
    const var1 = e.pos_x - e.prev_pos_x;
    const var3 = e.pos_z - e.prev_pos_z;
    var var5 = MathHelper.sqrtDouble(var1 * var1 + var3 * var3) * 4.0;
    if (var5 > 1.0) {
        var5 = 1.0;
    }

    living.field_704_r += (var5 - living.field_704_r) * 0.4;
    living.field_703_s += living.field_704_r;
}

/// java: EntityOtherPlayerMP.getShadowSize()F
pub fn getShadowSize(_: *EntityOtherPlayerMP) f32 {
    return 0.0;
}

/// java: EntityOtherPlayerMP.onLivingUpdate()V
pub fn onLivingUpdate(self: *EntityOtherPlayerMP) void {
    oop.super(EntityOtherPlayerMP, "updatePlayerActionState", self, .{});
    const living = &self.base.base;
    const e = &living.base;
    if (self.field_785_bg > 0) {
        const steps: f64 = @floatFromInt(self.field_785_bg);
        const var1 = e.pos_x + (self.field_784_bh - e.pos_x) / steps;
        const var3 = e.pos_y + (self.field_783_bi - e.pos_y) / steps;
        const var5 = e.pos_z + (self.field_782_bj - e.pos_z) / steps;

        var var7 = self.field_780_bk - @as(f64, e.rotation_yaw);
        while (var7 < -180.0) : (var7 += 360.0) {}

        while (var7 >= 180.0) {
            var7 -= 360.0;
        }

        e.rotation_yaw = @floatCast(@as(f64, e.rotation_yaw) + var7 / steps);
        e.rotation_pitch = @floatCast(@as(f64, e.rotation_pitch) + (self.field_786_bl - @as(f64, e.rotation_pitch)) / steps);
        self.field_785_bg -%= 1;
        oop.virtual(Entity, "setPosition", e, .{ var1, var3, var5 });
        e.setRotation(e.rotation_yaw, e.rotation_pitch);
    }

    self.base.field_775_e = self.base.field_774_f;
    var var9 = MathHelper.sqrtDouble(e.motion_x * e.motion_x + e.motion_z * e.motion_z);
    var var2 = @as(f32, @floatCast(java.StrictMath.atan(-e.motion_y * @as(f64, @as(f32, 0.2))))) * 15.0;
    if (var9 > 0.1) {
        var9 = 0.1;
    }

    if (!e.on_ground or living.health <= 0) {
        var9 = 0.0;
    }

    if (e.on_ground or living.health <= 0) {
        var2 = 0.0;
    }

    self.base.field_774_f += (var9 - self.base.field_774_f) * 0.4;
    living.field_9328_r += (var2 - living.field_9328_r) * 0.8;
}

/// java: EntityOtherPlayerMP.outfitWithItem(III)V
pub fn outfitWithItem(self: *EntityOtherPlayerMP, slot: i32, id: i32, damage: i32) void {
    var stack: ?*ItemStack = null;
    if (id >= 0) {
        stack = oop.cast(Entity, self).gpa.create(ItemStack) catch @panic("OOM");
        stack.?.* = .init(id, 1, damage);
    }

    const inventory = &self.base.inventory;
    if (slot == 0) {
        inventory.main_inventory[@intCast(inventory.current_item)] = stack;
    } else {
        inventory.armor_inventory[@intCast(slot -% 1)] = stack;
    }
}

/// java: EntityOtherPlayerMP.func_6420_o()V
pub fn func_6420_o(_: *EntityOtherPlayerMP) void {}
