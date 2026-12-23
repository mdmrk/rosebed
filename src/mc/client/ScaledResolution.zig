const java = @import("java");
const GameSettings = @import("GameSettings.zig");

const ScaledResolution = @This();

scaled_width: i32 = 0,
scaled_height: i32 = 0,
field_25121_a: f64 = 0.0,
field_25120_b: f64 = 0.0,
scale_factor: i32 = 1,

/// java: ScaledResolution.<init>(LGameSettings;II)V
pub fn init(game_settings: *GameSettings, width: i32, height: i32) ScaledResolution {
    var self = ScaledResolution{};
    self.scaled_width = width;
    self.scaled_height = height;
    self.scale_factor = 1;
    var gui_scale: i32 = game_settings.gui_scale;
    if (gui_scale == 0) gui_scale = 1000;
    while (self.scale_factor < gui_scale and
        @divTrunc(self.scaled_width, self.scale_factor +% 1) >= 320 and
        @divTrunc(self.scaled_height, self.scale_factor +% 1) >= 240)
    {
        self.scale_factor +%= 1;
    }
    self.field_25121_a = @as(f64, @floatFromInt(self.scaled_width)) / @as(f64, @floatFromInt(self.scale_factor));
    self.field_25120_b = @as(f64, @floatFromInt(self.scaled_height)) / @as(f64, @floatFromInt(self.scale_factor));
    self.scaled_width = java.int.d2i(java.Math.ceil(self.field_25121_a));
    self.scaled_height = java.int.d2i(java.Math.ceil(self.field_25120_b));
    return self;
}

/// java: ScaledResolution.getScaledWidth()I
pub fn getScaledWidth(self: *const ScaledResolution) i32 {
    return self.scaled_width;
}

/// java: ScaledResolution.getScaledHeight()I
pub fn getScaledHeight(self: *const ScaledResolution) i32 {
    return self.scaled_height;
}
