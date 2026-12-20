const std = @import("std");

const NextTickListEntry = @import("mc").NextTickListEntry;

const fixture = @import("fixture.zig");

test "scheduled ticks order by time, then by creation, and hash by position and block" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var entries: std.ArrayList(NextTickListEntry) = .empty;
    defer entries.deinit(gpa);
    NextTickListEntry.next_tick_entry_id = 0;
    var it = fixture.iter(@embedFile("fixtures/NextTickListEntry.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            var e: NextTickListEntry = .init(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3));
            _ = e.setScheduledTime(r.arg(i64, 4));
            try entries.append(gpa, e);
            try r.expect(i32, 0, e.hashCode());
        } else if (r.is("compareTo")) {
            const x = entries.items[@intCast(r.arg(i32, 0))];
            try r.expect(i32, 0, x.compareTo(entries.items[@intCast(r.arg(i32, 1))]));
        } else if (r.is("equals")) {
            const x = entries.items[@intCast(r.arg(i32, 0))];
            try r.expect(bool, 0, x.equals(entries.items[@intCast(r.arg(i32, 1))]));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
