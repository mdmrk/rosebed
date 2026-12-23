const EntityPlayer = @import("../entity/EntityPlayer.zig");

const MovementInput = @This();

pub const Kind = enum {
    plain,
    movement_input_from_options,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => MovementInput,
            .movement_input_from_options => @import("MovementInputFromOptions.zig"),
        };
    }
};

pub const VTable = struct {
    check_key_for_movement_input: *const fn (*MovementInput, i32, bool) void,
    reset_key_state: *const fn (*MovementInput) void,
    update_player_move_state: *const fn (*MovementInput, *EntityPlayer) void,
};

const plain_vtable = VTable{
    .check_key_for_movement_input = checkKeyForMovementInput,
    .reset_key_state = resetKeyState,
    .update_player_move_state = updatePlayerMoveState,
};

kind: Kind = .plain,
move_strafe: f32 = 0.0,
move_forward: f32 = 0.0,
field_1177_c: bool = false,
jump: bool = false,
sneak: bool = false,
vtable: *const VTable = &plain_vtable,

/// java: MovementInput.<init>()V
pub fn init() MovementInput {
    return .{};
}

/// java: MovementInput.checkKeyForMovementInput(IZ)V
pub fn checkKeyForMovementInput(_: *MovementInput, _: i32, _: bool) void {}

/// java: MovementInput.resetKeyState()V
pub fn resetKeyState(_: *MovementInput) void {}

/// java: MovementInput.updatePlayerMoveState(LEntityPlayer;)V
pub fn updatePlayerMoveState(_: *MovementInput, _: *EntityPlayer) void {}

pub fn checkKey(self: *MovementInput, key_code: i32, pressed: bool) void {
    self.vtable.check_key_for_movement_input(self, key_code, pressed);
}

pub fn resetKey(self: *MovementInput) void {
    self.vtable.reset_key_state(self);
}

pub fn updatePlayerMoveStateVirtual(self: *MovementInput, player: *EntityPlayer) void {
    self.vtable.update_player_move_state(self, player);
}
