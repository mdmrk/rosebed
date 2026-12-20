const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const NBTBase = mc.NBTBase;
const NBTTagCompound = mc.NBTTagCompound;
const NBTTagList = mc.NBTTagList;

const Compound = struct { tag: *NBTTagCompound, attached: bool = false };
const List = struct { tag: *NBTTagList, attached: bool = false };

fn unescape(gpa: std.mem.Allocator, s: []const u8) ![]u8 {
    var out: std.ArrayList(u8) = .empty;
    var i: usize = 0;
    while (i < s.len) : (i += 1) {
        if (s[i] == '\\') {
            i += 1;
            try out.append(gpa, switch (s[i]) {
                't' => '\t',
                'n' => '\n',
                else => s[i],
            });
        } else try out.append(gpa, s[i]);
    }
    return out.toOwnedSlice(gpa);
}

fn escape(gpa: std.mem.Allocator, s: []const u8) ![]u8 {
    var out: std.ArrayList(u8) = .empty;
    for (s) |ch| switch (ch) {
        '\t' => try out.appendSlice(gpa, "\\t"),
        '\n' => try out.appendSlice(gpa, "\\n"),
        '\\' => try out.appendSlice(gpa, "\\\\"),
        else => try out.append(gpa, ch),
    };
    return out.toOwnedSlice(gpa);
}

fn tagToString(gpa: std.mem.Allocator, tag: *NBTBase) ![]u8 {
    switch (tag.kind) {
        inline else => |k| {
            const T = k.Type();
            return java.oop.cast(T, tag).toString(gpa);
        },
    }
}

fn order(gpa: std.mem.Allocator, c: *NBTTagCompound) ![]u8 {
    var out: std.ArrayList(u8) = .empty;
    for (c.values()) |entry| {
        try out.appendSlice(gpa, entry.tag.getKey());
        try out.append(gpa, ',');
    }
    return out.toOwnedSlice(gpa);
}

fn expectString(r: *const fixture.Record, i: usize, gpa: std.mem.Allocator, actual: []const u8) !void {
    const escaped = try escape(gpa, actual);
    defer gpa.free(escaped);
    try r.expect([]const u8, i, escaped);
}

fn expectBytes(r: *const fixture.Record, i: usize, actual: []const u8) !void {
    try r.expectHashBytes(i, actual);
}

fn write(gpa: std.mem.Allocator, tag: *NBTBase) ![]u8 {
    var buf: std.Io.Writer.Allocating = .init(gpa);
    errdefer buf.deinit();
    try NBTBase.writeTag(tag, &buf.writer);
    return buf.toOwnedSlice();
}

test "tags are built, queried, ordered, written and read back like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var arrays: std.ArrayList([]i8) = .empty;
    defer {
        for (arrays.items) |a| gpa.free(a);
        arrays.deinit(gpa);
    }
    var comps: std.ArrayList(Compound) = .empty;
    defer {
        for (comps.items) |c| if (!c.attached) c.tag.base.deinit();
        comps.deinit(gpa);
    }
    var lists: std.ArrayList(List) = .empty;
    defer {
        for (lists.items) |l| if (!l.attached) l.tag.base.deinit();
        lists.deinit(gpa);
    }

    var it = fixture.iter(@embedFile("fixtures/NBTBase.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("createTagOfType")) {
            const t: i8 = @intCast(r.arg(i32, 0));
            const made = try NBTBase.createTagOfType(gpa, t);
            defer if (made) |m| m.deinit();
            try r.expect(i32, 0, if (made) |m| java.oop.virtual(NBTBase, "getType", m, .{}) else -1);
        } else if (r.is("getTagName")) {
            try r.expect([]const u8, 0, NBTBase.getTagName(@intCast(r.arg(i32, 0))));
        } else if (r.is("writeEnd")) {
            var end = try mc.NBTTagEnd.init(gpa);
            defer end.base.deinit();
            const bytes = try write(gpa, &end.base);
            defer gpa.free(bytes);
            try expectBytes(r, 0, bytes);
        } else if (r.is("endToString")) {
            var end = try mc.NBTTagEnd.init(gpa);
            defer end.base.deinit();
            const s = try end.toString(gpa);
            defer gpa.free(s);
            try r.expect([]const u8, 0, s);
        } else if (r.is("emptyKey")) {
            var end = try mc.NBTTagEnd.init(gpa);
            defer end.base.deinit();
            try r.expect([]const u8, 0, end.base.getKey());
        } else if (r.is("newCompound")) {
            try comps.append(gpa, .{ .tag = try .init(gpa) });
            try r.expect(i32, 0, @intCast(comps.items.len - 1));
        } else if (r.is("newList")) {
            try lists.append(gpa, .{ .tag = try .init(gpa) });
            try r.expect(i32, 0, @intCast(lists.items.len - 1));
        } else if (r.is("setKey")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            _ = try c.base.setKey(r.arg([]const u8, 1));
        } else if (r.is("setByte")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try c.setByte(r.arg([]const u8, 1), @intCast(r.arg(i32, 2)));
        } else if (r.is("setShort")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try c.setShort(r.arg([]const u8, 1), @intCast(r.arg(i32, 2)));
        } else if (r.is("setInteger")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try c.setInteger(r.arg([]const u8, 1), r.arg(i32, 2));
        } else if (r.is("setLong")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try c.setLong(r.arg([]const u8, 1), r.arg(i64, 2));
        } else if (r.is("setFloat")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try c.setFloat(r.arg([]const u8, 1), r.arg(f32, 2));
        } else if (r.is("setDouble")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try c.setDouble(r.arg([]const u8, 1), r.arg(f64, 2));
        } else if (r.is("setString")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            const v = try unescape(gpa, r.arg([]const u8, 2));
            defer gpa.free(v);
            try c.setString(r.arg([]const u8, 1), v);
        } else if (r.is("setByteArray")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            var buf: [64]i8 = undefined;
            const v = fixture.parseArray(i8, r.args[2], &buf);
            // The tag borrows the array (Java shares it), so it must outlive the compound.
            const owned = try gpa.dupe(i8, v);
            try arrays.append(gpa, owned);
            try c.setByteArray(r.arg([]const u8, 1), owned);
        } else if (r.is("setBoolean")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try c.setBoolean(r.arg([]const u8, 1), r.arg(bool, 2));
        } else if (r.is("setCompoundTag")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            const child = &comps.items[@intCast(r.arg(i32, 2))];
            try c.setCompoundTag(r.arg([]const u8, 1), child.tag);
            child.attached = true;
        } else if (r.is("setTag")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            const child = &lists.items[@intCast(r.arg(i32, 2))];
            try c.setTag(r.arg([]const u8, 1), &child.tag.base);
            child.attached = true;
        } else if (r.is("listAddInt")) {
            const l = lists.items[@intCast(r.arg(i32, 0))].tag;
            try l.setTag(&(try mc.NBTTagInt.initValue(gpa, r.arg(i32, 1))).base);
        } else if (r.is("listAddByte")) {
            const l = lists.items[@intCast(r.arg(i32, 0))].tag;
            try l.setTag(&(try mc.NBTTagByte.initValue(gpa, @intCast(r.arg(i32, 1)))).base);
        } else if (r.is("listAddDouble")) {
            const l = lists.items[@intCast(r.arg(i32, 0))].tag;
            try l.setTag(&(try mc.NBTTagDouble.initValue(gpa, r.arg(f64, 1))).base);
        } else if (r.is("listAddString")) {
            const l = lists.items[@intCast(r.arg(i32, 0))].tag;
            const v = try unescape(gpa, r.arg([]const u8, 1));
            defer gpa.free(v);
            try l.setTag(&(try mc.NBTTagString.initValue(gpa, v)).base);
        } else if (r.is("listAddCompound")) {
            const l = lists.items[@intCast(r.arg(i32, 0))].tag;
            const child = &comps.items[@intCast(r.arg(i32, 1))];
            try l.setTag(&child.tag.base);
            child.attached = true;
        } else if (r.is("hasKey")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try r.expect(bool, 0, c.hasKey(r.arg([]const u8, 1)));
        } else if (r.is("getByte")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try r.expect(i32, 0, c.getByte(r.arg([]const u8, 1)));
        } else if (r.is("getBoolean")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try r.expect(bool, 0, c.getBoolean(r.arg([]const u8, 1)));
        } else if (r.is("getShort")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try r.expect(i32, 0, c.getShort(r.arg([]const u8, 1)));
        } else if (r.is("getInteger")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try r.expect(i32, 0, c.getInteger(r.arg([]const u8, 1)));
        } else if (r.is("getLong")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try r.expect(i64, 0, c.getLong(r.arg([]const u8, 1)));
        } else if (r.is("getFloat")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try r.expect(f32, 0, c.getFloat(r.arg([]const u8, 1)));
        } else if (r.is("getDouble")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try r.expect(f64, 0, c.getDouble(r.arg([]const u8, 1)));
        } else if (r.is("getString")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try expectString(r, 0, gpa, c.getString(r.arg([]const u8, 1)));
        } else if (r.is("getByteArray")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try expectBytes(r, 0, std.mem.sliceAsBytes(c.getByteArray(r.arg([]const u8, 1))));
        } else if (r.is("getCompoundTag")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            const s = try (try c.getCompoundTag(r.arg([]const u8, 1))).toString(gpa);
            defer gpa.free(s);
            try r.expect([]const u8, 0, s);
        } else if (r.is("getTagList")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            const l = try c.getTagList(r.arg([]const u8, 1));
            const s = try l.toString(gpa);
            defer gpa.free(s);
            try r.expect([]const u8, 0, s);
            try r.expect(i32, 1, l.tagCount());
        } else if (r.is("tagAt")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            const l = try c.getTagList(r.arg([]const u8, 1));
            const e = l.tagAt(r.arg(i32, 2));
            const t = java.oop.virtual(NBTBase, "getType", e, .{});
            try r.expect(i32, 0, t);
            const s = if (t == 5 or t == 6) try gpa.dupe(u8, "") else try tagToString(gpa, e);
            defer gpa.free(s);
            try expectString(r, 1, gpa, s);
        } else if (r.is("toString")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            const s = try c.toString(gpa);
            defer gpa.free(s);
            try r.expect([]const u8, 0, s);
        } else if (r.is("getType")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try r.expect(i32, 0, java.oop.virtual(NBTBase, "getType", &c.base, .{}));
        } else if (r.is("getKey")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            try r.expect([]const u8, 0, c.base.getKey());
        } else if (r.is("values")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            const s = try order(gpa, c);
            defer gpa.free(s);
            try r.expect([]const u8, 0, s);
        } else if (r.is("write")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            const bytes = try write(gpa, &c.base);
            defer gpa.free(bytes);
            try expectBytes(r, 0, bytes);
        } else if (r.is("readBack")) {
            const c = comps.items[@intCast(r.arg(i32, 0))].tag;
            const bytes = try write(gpa, &c.base);
            defer gpa.free(bytes);
            var reader: std.Io.Reader = .fixed(bytes);
            const back = try NBTBase.readTag(gpa, &reader);
            defer back.deinit();
            const again = try write(gpa, back);
            defer gpa.free(again);
            try expectBytes(r, 0, again);
            const compound = java.oop.cast(NBTTagCompound, back);
            const s = try compound.toString(gpa);
            defer gpa.free(s);
            try r.expect([]const u8, 1, s);
            try r.expect([]const u8, 2, back.getKey());
            const keys = try order(gpa, compound);
            defer gpa.free(keys);
            try r.expect([]const u8, 3, keys);
            try r.expect(i32, 4, @intCast(reader.bufferedLen()));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
