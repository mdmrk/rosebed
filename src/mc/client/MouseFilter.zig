const MouseFilter = @This();

field_22388_a: f32 = 0,
field_22387_b: f32 = 0,
field_22389_c: f32 = 0,

/// java: MouseFilter.<init>()V
pub fn init() MouseFilter {
    return .{};
}

/// java: MouseFilter.func_22386_a(FF)F
pub fn func_22386_a(self: *MouseFilter, delta: f32, factor: f32) f32 {
    var var1 = delta;
    self.field_22388_a += var1;
    var1 = (self.field_22388_a - self.field_22387_b) * factor;
    self.field_22389_c += (var1 - self.field_22389_c) * 0.5;
    if ((var1 > 0.0 and var1 > self.field_22389_c) or (var1 < 0.0 and var1 < self.field_22389_c)) {
        var1 = self.field_22389_c;
    }
    self.field_22387_b += var1;
    return var1;
}
