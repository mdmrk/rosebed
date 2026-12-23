const GameSettings = @import("GameSettings.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const MovementInput = @import("MovementInput.zig");

const MovementInputFromOptions = @This();

pub const Base = MovementInput;

base: MovementInput = .{ .vtable = &vtable },
movement_key_states: [10]bool = @as([10]bool, @splat(false)),
game_settings: *GameSettings,

const vtable = MovementInput.VTable{
    .check_key_for_movement_input = checkKeyForMovementInput,
    .reset_key_state = resetKeyState,
    .update_player_move_state = updatePlayerMoveState,
};

/// java: MovementInputFromOptions.<init>(LGameSettings;)V
pub fn init(game_settings: *GameSettings) MovementInputFromOptions {
    var self = MovementInputFromOptions{ .game_settings = game_settings };
    self.base.kind = .movement_input_from_options;
    return self;
}

/// java: MovementInputFromOptions.checkKeyForMovementInput(IZ)V
fn checkKeyForMovementInput(self: *MovementInput, key_code: i32, pressed: bool) void {
    const sub: *MovementInputFromOptions = @fieldParentPtr("base", self);
    var index: i8 = -1;
    if (key_code == sub.game_settings.key_bind_forward.key_code) index = 0;
    if (key_code == sub.game_settings.key_bind_back.key_code) index = 1;
    if (key_code == sub.game_settings.key_bind_left.key_code) index = 2;
    if (key_code == sub.game_settings.key_bind_right.key_code) index = 3;
    if (key_code == sub.game_settings.key_bind_jump.key_code) index = 4;
    if (key_code == sub.game_settings.key_bind_sneak.key_code) index = 5;
    if (index >= 0) {
        sub.movement_key_states[@intCast(index)] = pressed;
    }
}

/// java: MovementInputFromOptions.resetKeyState()V
fn resetKeyState(self: *MovementInput) void {
    const sub: *MovementInputFromOptions = @fieldParentPtr("base", self);
    var i: i32 = 0;
    while (i < 10) : (i += 1) {
        sub.movement_key_states[@intCast(i)] = false;
    }
}

/// java: MovementInputFromOptions.updatePlayerMoveState(LEntityPlayer;)V
fn updatePlayerMoveState(self: *MovementInput, _: *EntityPlayer) void {
    const sub: *MovementInputFromOptions = @fieldParentPtr("base", self);
    self.move_strafe = 0.0;
    self.move_forward = 0.0;
    if (sub.movement_key_states[0]) {
        self.move_forward += 1.0;
    }
    if (sub.movement_key_states[1]) {
        self.move_forward -= 1.0;
    }
    if (sub.movement_key_states[2]) {
        self.move_strafe += 1.0;
    }
    if (sub.movement_key_states[3]) {
        self.move_strafe -= 1.0;
    }
    self.jump = sub.movement_key_states[4];
    self.sneak = sub.movement_key_states[5];
    if (self.sneak) {
        self.move_strafe = @floatCast(@as(f64, self.move_strafe) * @as(f64, 0.3));
        self.move_forward = @floatCast(@as(f64, self.move_forward) * @as(f64, 0.3));
    }
}
