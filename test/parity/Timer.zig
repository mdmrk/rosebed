const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

test "the tick timer advances as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/Timer.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            const t = mc.Timer.init(std.testing.io, r.arg(f32, 0));
            try r.expect(f32, 0, t.ticks_per_second);
            try r.expect(f32, 1, t.timer_speed);
            try r.expect(f32, 2, t.elapsed_partial_ticks);
            try r.expect(f64, 3, t.time_sync_adjustment);
            try r.expect(f64, 4, t.last_hr_time);
            try r.expect(i64, 5, t.field_28132_i);
        } else if (r.is("updateTimer")) {
            var t: mc.Timer = .{
                .ticks_per_second = r.arg(f32, 0),
                .timer_speed = r.arg(f32, 1),
                .elapsed_partial_ticks = r.arg(f32, 2),
                .last_sync_sys_clock = r.arg(i64, 3),
                .last_sync_hr_clock = r.arg(i64, 4),
                .field_28132_i = r.arg(i64, 5),
                .time_sync_adjustment = r.arg(f64, 6),
                .last_hr_time = r.arg(f64, 7),
            };
            t.updateTimerAt(r.arg(i64, 8), r.arg(i64, 9));
            try r.expect(i32, 0, t.elapsed_ticks);
            try r.expect(f32, 1, t.render_partial_ticks);
            try r.expect(f32, 2, t.elapsed_partial_ticks);
            try r.expect(i64, 3, t.last_sync_hr_clock);
            try r.expect(i64, 4, t.field_28132_i);
            try r.expect(f64, 5, t.time_sync_adjustment);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
