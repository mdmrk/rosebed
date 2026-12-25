const java = @import("java");

const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const ItemStack = @import("../item/ItemStack.zig");
const World = @import("../world/World.zig");
const Minecraft = @import("Minecraft.zig");
const PlayerController = @import("PlayerController.zig");
const Session = @import("Session.zig");

const oop = java.oop;

const PlayerControllerTest = @This();

pub const Base = PlayerController;

base: PlayerController,

/// java: PlayerControllerTest.<init>(LMinecraft;)V
pub fn init(mc: *Minecraft) PlayerControllerTest {
    var base: PlayerController = .init(mc);
    base.kind = .controller_test;
    base.field_1064_b = true;
    return .{ .base = base };
}

/// java: PlayerControllerTest.func_6473_b(LEntityPlayer;)V
pub fn func_6473_b(self: *PlayerControllerTest, player: *EntityPlayer) void {
    for (0..9) |i| {
        const own = &self.base.mc.the_player.?.inventory.main_inventory;
        if (player.inventory.main_inventory[i] == null) {
            const stack = oop.cast(Entity, player).gpa.create(ItemStack) catch @panic("OOM");
            stack.* = .initBlock(Session.registeredBlocksList[i]);
            own[i] = stack;
        } else {
            own[i].?.stack_size = 1;
        }
    }
}

/// java: PlayerControllerTest.shouldDrawHUD()Z
pub fn shouldDrawHUD(_: *PlayerControllerTest) bool {
    return false;
}

/// java: PlayerControllerTest.func_717_a(LWorld;)V
pub fn func_717_a(self: *PlayerControllerTest, world: *World) void {
    oop.super(PlayerControllerTest, "func_717_a", self, .{world});
}

/// java: PlayerControllerTest.updateController()V
pub fn updateController(_: *PlayerControllerTest) void {}
