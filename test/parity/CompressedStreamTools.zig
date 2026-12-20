const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const CompressedStreamTools = mc.CompressedStreamTools;

fn writeRaw(gpa: std.mem.Allocator, tag: *mc.NBTTagCompound) ![]u8 {
    var buf: std.Io.Writer.Allocating = .init(gpa);
    errdefer buf.deinit();
    try CompressedStreamTools.func_1139_a(tag, &buf.writer);
    return buf.toOwnedSlice();
}

fn bytesOf(gpa: std.mem.Allocator, r: *const fixture.Record) ![]u8 {
    var buf: [8192]i8 = undefined;
    const signed = fixture.parseArray(i8, r.args[0], &buf);
    const out = try gpa.alloc(u8, signed.len);
    for (signed, out) |s, *o| o.* = @bitCast(s);
    return out;
}

test "gzipped and raw compounds match b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/CompressedStreamTools.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("readGz")) {
            const gz = try bytesOf(gpa, r);
            defer gpa.free(gz);
            var reader: std.Io.Reader = .fixed(gz);
            const tag = try CompressedStreamTools.func_1138_a(gpa, &reader);
            defer tag.base.deinit();
            const raw = try writeRaw(gpa, tag);
            defer gpa.free(raw);
            try r.expectHashBytes(0, raw);

            // The Zig deflater writes other bytes than Java's: only the content has to survive.
            var packed_buf: [32768]u8 = undefined;
            var sink: std.Io.Writer = .fixed(&packed_buf);
            try CompressedStreamTools.writeGzippedCompoundToOutputStream(tag, &sink);
            var again_reader: std.Io.Reader = .fixed(sink.buffered());
            const again = try CompressedStreamTools.func_1138_a(gpa, &again_reader);
            defer again.base.deinit();
            const raw2 = try writeRaw(gpa, again);
            defer gpa.free(raw2);
            try r.expectHashBytes(0, raw2);
        } else if (r.is("readRaw")) {
            const bytes = try bytesOf(gpa, r);
            defer gpa.free(bytes);
            var reader: std.Io.Reader = .fixed(bytes);
            const tag = try CompressedStreamTools.func_1141_a(gpa, &reader);
            defer tag.base.deinit();
            const raw = try writeRaw(gpa, tag);
            defer gpa.free(raw);
            try r.expectHashBytes(0, raw);
        } else if (r.is("readGzFails")) {
            const gz = try bytesOf(gpa, r);
            defer gpa.free(gz);
            var reader: std.Io.Reader = .fixed(gz);
            if (CompressedStreamTools.func_1138_a(gpa, &reader)) |tag| {
                tag.base.deinit();
                try r.expect(bool, 0, false);
            } else |_| {}
        } else if (r.is("readRawFails")) {
            const bytes = try bytesOf(gpa, r);
            defer gpa.free(bytes);
            var reader: std.Io.Reader = .fixed(bytes);
            if (CompressedStreamTools.func_1141_a(gpa, &reader)) |tag| {
                tag.base.deinit();
                try r.expect(bool, 0, false);
            } else |_| {}
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
