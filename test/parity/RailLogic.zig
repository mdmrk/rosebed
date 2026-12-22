const std = @import("std");

const RailLogic = @import("mc").RailLogic;

const fixture = @import("fixture.zig");

// Only the track position and the connection list: none of these calls reads the world.
fn logicAt(r: *const fixture.Record, first: usize) RailLogic {
    return .{
        .world_obj = undefined,
        .rail = undefined,
        .is_powered_rail = false,
        .track_x = r.arg(i32, first),
        .track_y = r.arg(i32, first + 1),
        .track_z = r.arg(i32, first + 2),
    };
}

test "rail connections and their queries match b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/RailLogic.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("setConnections")) {
            var self = logicAt(r, 0);
            self.setConnections(r.arg(i32, 3));
            var buf: [9]i32 = undefined;
            const expected = fixture.parseArray(i32, r.rets[0], &buf);
            var actual: [9]i32 = undefined;
            for (self.connectedTracks(), 0..) |p, i| actual[i * 3 ..][0..3].* = .{ p.x, p.y, p.z };
            try std.testing.expectEqualSlices(i32, expected, actual[0 .. self.connectedTracks().len * 3]);
        } else if (r.is("isConnectedTo") or r.is("isInTrack")) {
            var self = logicAt(r, 0);
            self.setConnections(r.arg(i32, 3));
            const other = logicAt(r, 4);
            try r.expect(bool, 0, if (r.is("isInTrack"))
                self.isInTrack(other.track_x, other.track_y, other.track_z)
            else
                self.isConnectedTo(&other));
        } else if (r.is("handleKeyPress")) {
            var self = logicAt(r, 0);
            var buf: [9]i32 = undefined;
            const flat = fixture.parseArray(i32, r.args[3], &buf);
            while (self.tracks_len * 3 < flat.len) : (self.tracks_len += 1) {
                const p = flat[self.tracks_len * 3 ..][0..3];
                self.tracks_buf[self.tracks_len] = .init(p[0], p[1], p[2]);
            }
            const other = logicAt(r, 4);
            try r.expect(bool, 0, self.handleKeyPress(&other));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
