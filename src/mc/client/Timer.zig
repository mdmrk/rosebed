const std = @import("std");

const int = @import("java").int;

const Timer = @This();

ticks_per_second: f32,
last_hr_time: f64 = 0,
elapsed_ticks: i32 = 0,
render_partial_ticks: f32 = 0,
timer_speed: f32 = 1.0,
elapsed_partial_ticks: f32 = 0.0,
last_sync_sys_clock: i64,
last_sync_hr_clock: i64,
field_28132_i: i64 = 0,
time_sync_adjustment: f64 = 1.0,

fn currentTimeMillis(io: std.Io) i64 {
    return @intCast(@divFloor(std.Io.Clock.now(.real, io).nanoseconds, std.time.ns_per_ms));
}

fn nanoTime(io: std.Io) i64 {
    return @truncate(std.Io.Clock.now(.awake, io).nanoseconds);
}

/// java: Timer.<init>(F)V
pub fn init(io: std.Io, ticks_per_second: f32) Timer {
    const sys = currentTimeMillis(io);
    return .{
        .ticks_per_second = ticks_per_second,
        .last_sync_sys_clock = sys,
        .last_sync_hr_clock = int.ldiv(nanoTime(io), 1000000),
    };
}

/// java: Timer.updateTimer()V
pub fn updateTimer(self: *Timer, io: std.Io) void {
    const var1 = currentTimeMillis(io);
    const var5 = int.ldiv(nanoTime(io), 1000000);
    self.updateTimerAt(var1, var5);
}

// The body of updateTimer for given readings of the two clocks, so that a test can replay it.
pub fn updateTimerAt(self: *Timer, var1: i64, var5: i64) void {
    const var3 = var1 -% self.last_sync_sys_clock;
    const var7 = @as(f64, @floatFromInt(var5)) / 1000.0;
    if (var3 > 1000) {
        self.last_hr_time = var7;
    } else if (var3 < 0) {
        self.last_hr_time = var7;
    } else {
        self.field_28132_i +%= var3;
        if (self.field_28132_i > 1000) {
            const var9 = var5 -% self.last_sync_hr_clock;
            const var11 = @as(f64, @floatFromInt(self.field_28132_i)) / @as(f64, @floatFromInt(var9));
            self.time_sync_adjustment += (var11 - self.time_sync_adjustment) * @as(f64, @as(f32, 0.2));
            self.last_sync_hr_clock = var5;
            self.field_28132_i = 0;
        }

        if (self.field_28132_i < 0) {
            self.last_sync_hr_clock = var5;
        }
    }

    self.last_sync_sys_clock = var1;
    var var13 = (var7 - self.last_hr_time) * self.time_sync_adjustment;
    self.last_hr_time = var7;
    if (var13 < 0.0) {
        var13 = 0.0;
    }

    if (var13 > 1.0) {
        var13 = 1.0;
    }

    self.elapsed_partial_ticks = @floatCast(@as(f64, self.elapsed_partial_ticks) + var13 * @as(f64, self.timer_speed) * @as(f64, self.ticks_per_second));
    self.elapsed_ticks = int.f2i(self.elapsed_partial_ticks);
    self.elapsed_partial_ticks -= @as(f32, @floatFromInt(self.elapsed_ticks));
    if (self.elapsed_ticks > 10) {
        self.elapsed_ticks = 10;
    }

    self.render_partial_ticks = self.elapsed_partial_ticks;
}
