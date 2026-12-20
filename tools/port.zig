//! Porting tracker: cross-checks the Java manifest, the status table and the
//! `/// java:` markers in the Zig sources. See port/PORTING.md.
//!
//!   zig build port -- check                  validate everything (CI / after each unit)
//!   zig build port -- report                 regenerate port/REPORT.md
//!   zig build port -- next [--verify] [--skip a,b]   print the next unit to work on
//!   zig build port -- show <unit|Class>      worklist: methods, status, Java lines, markers
//!   zig build port -- mark <key> <status> [--evidence what] [note...]
//!   zig build port -- units                  list units with progress
const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;

const manifest_path = "port/manifest.tsv";
const classes_path = "port/classes.tsv";
const units_path = "port/units.tsv";
const status_path = "port/status.tsv";
const report_path = "port/REPORT.md";
const scan_roots = [_][]const u8{ "src", "test" };
const default_ref_dir = "../build-artifacts";

const Status = enum {
    todo,
    ported,
    verified,
    replaced,
    na,
    blocked,

    fn needsMarker(s: Status) bool {
        return s == .ported or s == .verified or s == .replaced;
    }
    fn isDone(s: Status) bool {
        return s == .verified or s == .replaced or s == .na;
    }
};

const Loc = struct { file: []const u8, line: u32 };

const Method = struct {
    id: []const u8,
    class: []const u8,
    name: []const u8,
    desc: []const u8,
    side: []const u8,
    same: []const u8,
    flags: []const u8,
    overrides: []const u8,
    line: []const u8,
    lines: u32,
    server_name: []const u8,
    server_line: []const u8,
    status: Status = .todo,
    evidence: []const u8 = "-",
    note: []const u8 = "",
    markers: std.ArrayList(Loc) = .empty,
};

const Class = struct {
    name: []const u8,
    side: []const u8,
    file: []const u8,
    lines: u32,
    unit: ?[]const u8 = null,
    methods: std.ArrayList(u32) = .empty,
};

const Unit = struct {
    layer: []const u8,
    name: []const u8,
    lines: u32,
    classes: []const []const u8,
};

const Row = struct {
    key: []const u8,
    status: Status,
    evidence: []const u8,
    note: []const u8,
    used: bool = false,
};

const Db = struct {
    gpa: Allocator,
    io: Io,
    methods: std.ArrayList(Method) = .empty,
    by_id: std.StringHashMapUnmanaged(u32) = .empty,
    classes: std.StringArrayHashMapUnmanaged(Class) = .empty,
    units: std.ArrayList(Unit) = .empty,
    rows: std.ArrayList(Row) = .empty,
    status_header: []const u8 = "",
    errors: std.ArrayList([]const u8) = .empty,
    warnings: std.ArrayList([]const u8) = .empty,
    /// "Class.name(desc)" of a super method -> classes overriding it
    overriders: std.StringHashMapUnmanaged(std.ArrayList([]const u8)) = .empty,

    fn err(db: *Db, comptime fmt: []const u8, args: anytype) !void {
        try db.errors.append(db.gpa, try std.fmt.allocPrint(db.gpa, fmt, args));
    }
    fn warn(db: *Db, comptime fmt: []const u8, args: anytype) !void {
        try db.warnings.append(db.gpa, try std.fmt.allocPrint(db.gpa, fmt, args));
    }
};

fn readFile(db: *Db, path: []const u8) ![]u8 {
    return Io.Dir.cwd().readFileAlloc(db.io, path, db.gpa, .limited(64 << 20)) catch |e| {
        std.debug.print("port: cannot read {s}: {t}\n", .{ path, e });
        return e;
    };
}

/// Iterates the data rows of a TSV file: skips `#` comments and the header line.
const TsvIter = struct {
    lines: std.mem.SplitIterator(u8, .scalar),
    header_seen: bool = false,

    fn init(text: []const u8) TsvIter {
        return .{ .lines = std.mem.splitScalar(u8, text, '\n') };
    }
    fn next(it: *TsvIter, out: [][]const u8) ?usize {
        while (it.lines.next()) |raw| {
            const line = std.mem.trimEnd(u8, raw, "\r");
            if (line.len == 0 or line[0] == '#') continue;
            if (!it.header_seen) {
                it.header_seen = true;
                continue;
            }
            var n: usize = 0;
            var f = std.mem.splitScalar(u8, line, '\t');
            while (f.next()) |field| {
                if (n == out.len) break;
                out[n] = field;
                n += 1;
            }
            return n;
        }
        return null;
    }
};

fn load(db: *Db) !void {
    // classes
    {
        const text = try readFile(db, classes_path);
        var it = TsvIter.init(text);
        var f: [10][]const u8 = undefined;
        while (it.next(&f)) |n| {
            if (n < 10) continue;
            try db.classes.put(db.gpa, f[0], .{
                .name = f[0],
                .side = f[1],
                .file = f[8],
                .lines = std.fmt.parseInt(u32, f[7], 10) catch 0,
            });
        }
    }
    // methods
    {
        const text = try readFile(db, manifest_path);
        var it = TsvIter.init(text);
        var f: [12][]const u8 = undefined;
        while (it.next(&f)) |n| {
            if (n < 12) continue;
            const idx: u32 = @intCast(db.methods.items.len);
            try db.methods.append(db.gpa, .{
                .id = f[0],
                .class = f[1],
                .name = f[2],
                .desc = f[3],
                .side = f[4],
                .same = f[5],
                .flags = f[6],
                .overrides = f[7],
                .line = f[8],
                .lines = std.fmt.parseInt(u32, f[9], 10) catch 0,
                .server_name = f[10],
                .server_line = f[11],
            });
            try db.by_id.put(db.gpa, f[0], idx);
            if (db.classes.getPtr(f[1])) |c| try c.methods.append(db.gpa, idx);
            const ov = f[7];
            if (!std.mem.eql(u8, ov, "-") and !std.mem.startsWith(u8, ov, "ext:")) {
                const base = if (std.mem.startsWith(u8, ov, "iface:")) ov["iface:".len..] else ov;
                const key = try std.fmt.allocPrint(db.gpa, "{s}.{s}{s}", .{ base, f[2], f[3] });
                const gop = try db.overriders.getOrPut(db.gpa, key);
                if (!gop.found_existing) gop.value_ptr.* = .empty;
                try gop.value_ptr.append(db.gpa, f[1]);
            }
        }
    }
    // units
    {
        const text = try readFile(db, units_path);
        var it = TsvIter.init(text);
        var f: [4][]const u8 = undefined;
        while (it.next(&f)) |n| {
            if (n < 4) continue;
            var list: std.ArrayList([]const u8) = .empty;
            var cs = std.mem.splitScalar(u8, f[3], ',');
            while (cs.next()) |c| {
                const name = std.mem.trim(u8, c, " ");
                if (name.len == 0) continue;
                try list.append(db.gpa, name);
                if (db.classes.getPtr(name)) |cls| {
                    if (cls.unit) |prev| {
                        try db.err("units.tsv: class {s} is in unit {s} and {s}", .{ name, prev, f[1] });
                    } else cls.unit = f[1];
                } else {
                    try db.err("units.tsv: unit {s} lists unknown class {s}", .{ f[1], name });
                }
            }
            try db.units.append(db.gpa, .{
                .layer = f[0],
                .name = f[1],
                .lines = std.fmt.parseInt(u32, f[2], 10) catch 0,
                .classes = try list.toOwnedSlice(db.gpa),
            });
        }
        for (db.classes.values()) |c| {
            if (c.unit == null) try db.err("units.tsv: class {s} is in no unit", .{c.name});
        }
    }
    // status
    {
        const text = try readFile(db, status_path);
        // keep the leading comment block verbatim for rewrites
        var header_end: usize = 0;
        var lines = std.mem.splitScalar(u8, text, '\n');
        while (lines.next()) |l| {
            if (l.len > 0 and l[0] == '#') {
                header_end = lines.index orelse text.len;
            } else break;
        }
        db.status_header = text[0..header_end];
        var it = TsvIter.init(text);
        var f: [4][]const u8 = undefined;
        while (it.next(&f)) |n| {
            if (n < 2) continue;
            const st = std.meta.stringToEnum(Status, f[1]) orelse {
                try db.err("status.tsv: {s}: unknown status '{s}'", .{ f[0], f[1] });
                continue;
            };
            try db.rows.append(db.gpa, .{
                .key = f[0],
                .status = st,
                .evidence = if (n > 2) f[2] else "-",
                .note = if (n > 3) f[3] else "",
            });
        }
    }
    try applyStatus(db);
    try scanMarkers(db);
}

/// Most specific row wins: exact method id > class name > longest `Prefix*`.
fn applyStatus(db: *Db) !void {
    var exact: std.StringHashMapUnmanaged(usize) = .empty;
    var class_rows: std.StringHashMapUnmanaged(usize) = .empty;
    var prefix_rows: std.ArrayList(usize) = .empty;
    for (db.rows.items, 0..) |r, i| {
        if (std.mem.findScalar(u8, r.key, '(') != null) {
            if (db.by_id.get(r.key) == null) try db.err("status.tsv: unknown method id {s}", .{r.key});
            try exact.put(db.gpa, r.key, i);
        } else if (std.mem.endsWith(u8, r.key, "*")) {
            try prefix_rows.append(db.gpa, i);
        } else {
            if (db.classes.get(r.key) == null) try db.err("status.tsv: unknown class {s}", .{r.key});
            try class_rows.put(db.gpa, r.key, i);
        }
    }
    for (db.methods.items) |*m| {
        var pick: ?usize = exact.get(m.id) orelse class_rows.get(m.class);
        if (pick == null) {
            var best_len: usize = 0;
            for (prefix_rows.items) |i| {
                const p = db.rows.items[i].key;
                const pre = p[0 .. p.len - 1];
                if (std.mem.startsWith(u8, m.class, pre) and pre.len >= best_len) {
                    best_len = pre.len;
                    pick = i;
                }
            }
        }
        if (pick) |i| {
            const r = &db.rows.items[i];
            r.used = true;
            m.status = r.status;
            m.evidence = r.evidence;
            m.note = r.note;
        }
    }
}

fn scanMarkers(db: *Db) !void {
    const cwd = Io.Dir.cwd();
    for (scan_roots) |root| {
        var dir = cwd.openDir(db.io, root, .{ .iterate = true }) catch continue;
        defer dir.close(db.io);
        var walker = try dir.walk(db.gpa);
        defer walker.deinit();
        while (try walker.next(db.io)) |entry| {
            if (entry.kind != .file or !std.mem.endsWith(u8, entry.basename, ".zig")) continue;
            const path = try std.fmt.allocPrint(db.gpa, "{s}/{s}", .{ root, entry.path });
            const text = try entry.dir.readFileAlloc(db.io, entry.basename, db.gpa, .limited(64 << 20));
            var lines = std.mem.splitScalar(u8, text, '\n');
            var line_no: u32 = 0;
            while (lines.next()) |raw| {
                line_no += 1;
                const line = std.mem.trim(u8, raw, " \t\r");
                const rest = if (std.mem.startsWith(u8, line, "/// java:"))
                    line["/// java:".len..]
                else if (std.mem.startsWith(u8, line, "// java:"))
                    line["// java:".len..]
                else
                    continue;
                const body = std.mem.trim(u8, rest, " \t");
                const end = std.mem.findAny(u8, body, " \t") orelse body.len;
                try resolveMarker(db, body[0..end], .{ .file = path, .line = line_no });
            }
        }
    }
}

fn resolveMarker(db: *Db, ref: []const u8, loc: Loc) !void {
    if (std.mem.findScalar(u8, ref, '(') != null) {
        if (db.by_id.get(ref)) |i| {
            try db.methods.items[i].markers.append(db.gpa, loc);
        } else try db.err("{s}:{d}: marker names unknown method {s}", .{ loc.file, loc.line, ref });
        return;
    }
    const dot = std.mem.findScalar(u8, ref, '.') orelse {
        try db.err("{s}:{d}: marker '{s}' is not Class.method", .{ loc.file, loc.line, ref });
        return;
    };
    const cls = db.classes.get(ref[0..dot]) orelse {
        try db.err("{s}:{d}: marker names unknown class {s}", .{ loc.file, loc.line, ref[0..dot] });
        return;
    };
    const name = ref[dot + 1 ..];
    var hit: ?u32 = null;
    var count: usize = 0;
    for (cls.methods.items) |i| {
        if (std.mem.eql(u8, db.methods.items[i].name, name)) {
            hit = i;
            count += 1;
        }
    }
    if (count == 0) {
        try db.err("{s}:{d}: marker names unknown method {s}", .{ loc.file, loc.line, ref });
    } else if (count > 1) {
        try db.err("{s}:{d}: marker {s} is overloaded: add the descriptor (see `zig build port -- show {s}`)", .{ loc.file, loc.line, ref, cls.name });
    } else {
        try db.methods.items[hit.?].markers.append(db.gpa, loc);
    }
}

fn validate(db: *Db) !void {
    for (db.rows.items) |r| {
        if (!r.used) try db.err("status.tsv: row '{s}' applies to no method (stale or overridden by a more specific row everywhere)", .{r.key});
        if (r.status == .na and std.mem.trim(u8, r.note, " ").len == 0) try db.err("status.tsv: {s} is na without a reason in the note column", .{r.key});
        if (r.status == .blocked and std.mem.trim(u8, r.note, " ").len == 0) try db.err("status.tsv: {s} is blocked without a reason in the note column", .{r.key});
        if (r.status == .verified and (r.evidence.len == 0 or std.mem.eql(u8, r.evidence, "-"))) try db.err("status.tsv: {s} is verified without evidence", .{r.key});
    }
    for (db.methods.items) |m| {
        if (m.status.needsMarker() and m.markers.items.len == 0) {
            try db.err("{s}: status {t} but no `/// java: {s}` marker in the Zig sources", .{ m.id, m.status, m.id });
        }
        if (!m.status.needsMarker() and m.markers.items.len > 0) {
            try db.err("{s}: has a marker at {s}:{d} but status is {t}: `zig build port -- mark '{s}' ported`", .{ m.id, m.markers.items[0].file, m.markers.items[0].line, m.status, m.id });
        }
        if (m.markers.items.len > 1) {
            try db.warn("{s}: {d} markers (fine for client/server variants, otherwise merge)", .{ m.id, m.markers.items.len });
        }
    }
}

const Counts = struct {
    n: [6]u32 = @splat(0),
    lines: [6]u32 = @splat(0),

    fn add(c: *Counts, m: Method) void {
        c.n[@backingInt(m.status)] += 1;
        c.lines[@backingInt(m.status)] += m.lines;
    }
    fn total(c: Counts) u32 {
        var t: u32 = 0;
        for (c.n) |x| t += x;
        return t;
    }
    fn totalLines(c: Counts) u32 {
        var t: u32 = 0;
        for (c.lines) |x| t += x;
        return t;
    }
    fn get(c: Counts, s: Status) u32 {
        return c.n[@backingInt(s)];
    }
    /// Units are judged by method counts: any todo -> todo, else any blocked -> blocked,
    /// else any ported (unverified) -> ported, else done.
    fn state(c: Counts) []const u8 {
        if (c.get(.todo) > 0) return if (c.get(.todo) == c.total()) "todo" else "partial";
        if (c.get(.blocked) > 0) return "blocked";
        if (c.get(.ported) > 0) return "ported";
        return "done";
    }
};

fn unitCounts(db: *Db, u: Unit) Counts {
    var c: Counts = .{};
    for (u.classes) |name| {
        const cls = db.classes.get(name) orelse continue;
        for (cls.methods.items) |i| c.add(db.methods.items[i]);
    }
    return c;
}

fn findUnit(db: *Db, name: []const u8) ?Unit {
    for (db.units.items) |u| if (std.mem.eql(u8, u.name, name)) return u;
    return null;
}

fn pct(a: u32, b: u32) f64 {
    if (b == 0) return 100;
    return @as(f64, @floatFromInt(a)) * 100 / @as(f64, @floatFromInt(b));
}

fn cmdReport(db: *Db, w: *Io.Writer) !void {
    var all: Counts = .{};
    for (db.methods.items) |m| all.add(m);
    try w.print("# Porting report\n\nGENERATED by `zig build port -- report`. Do not edit.\n\n", .{});
    try w.print("| status | methods | java lines |\n|---|---:|---:|\n", .{});
    for (std.enums.values(Status)) |s| {
        try w.print("| {t} | {d} | {d} |\n", .{ s, all.get(s), all.lines[@backingInt(s)] });
    }
    try w.print("| **total** | {d} | {d} |\n\n", .{ all.total(), all.totalLines() });
    const done_lines = all.lines[@backingInt(Status.verified)] + all.lines[@backingInt(Status.replaced)] + all.lines[@backingInt(Status.na)];
    const ported_lines = done_lines + all.lines[@backingInt(Status.ported)];
    try w.print("Ported (any non-todo, non-blocked): **{d:.1}%** of Java lines. Verified/replaced/na: **{d:.1}%**.\n\n", .{ pct(ported_lines, all.totalLines()), pct(done_lines, all.totalLines()) });

    try w.print("## By layer\n\n| layer | units | done | ported | partial | todo | blocked | java lines | lines done |\n|---|---:|---:|---:|---:|---:|---:|---:|---:|\n", .{});
    var i: usize = 0;
    while (i < db.units.items.len) {
        const layer = db.units.items[i].layer;
        var j = i;
        var k: [5]u32 = @splat(0);
        var lines: u32 = 0;
        var lines_done: u32 = 0;
        while (j < db.units.items.len and std.mem.eql(u8, db.units.items[j].layer, layer)) : (j += 1) {
            const c = unitCounts(db, db.units.items[j]);
            const st = c.state();
            const slot: usize = if (std.mem.eql(u8, st, "done")) 0 else if (std.mem.eql(u8, st, "ported")) 1 else if (std.mem.eql(u8, st, "partial")) 2 else if (std.mem.eql(u8, st, "todo")) 3 else 4;
            k[slot] += 1;
            lines += c.totalLines();
            lines_done += c.lines[@backingInt(Status.verified)] + c.lines[@backingInt(Status.replaced)] + c.lines[@backingInt(Status.na)];
        }
        try w.print("| {s} | {d} | {d} | {d} | {d} | {d} | {d} | {d} | {d:.0}% |\n", .{ layer, j - i, k[0], k[1], k[2], k[3], k[4], lines, pct(lines_done, lines) });
        i = j;
    }

    try w.print("\n## Units\n\n| # | layer | unit | state | methods todo/ported/verified/replaced/na/blocked | java lines |\n|---:|---|---|---|---|---:|\n", .{});
    for (db.units.items, 0..) |u, n| {
        const c = unitCounts(db, u);
        try w.print("| {d} | {s} | {s} | {s} | {d}/{d}/{d}/{d}/{d}/{d} | {d} |\n", .{ n + 1, u.layer, u.name, c.state(), c.n[0], c.n[1], c.n[2], c.n[3], c.n[4], c.n[5], c.totalLines() });
    }

    try w.print("\n## Blocked\n\n", .{});
    var any = false;
    for (db.rows.items) |r| if (r.status == .blocked) {
        any = true;
        try w.print("- `{s}`: {s}\n", .{ r.key, r.note });
    };
    if (!any) try w.print("None.\n", .{});
}

fn cmdShow(db: *Db, w: *Io.Writer, target: []const u8, ref_dir: []const u8) !void {
    var classes: []const []const u8 = undefined;
    var single: [1][]const u8 = undefined;
    if (findUnit(db, target)) |u| {
        const c = unitCounts(db, u);
        try w.print("unit {s} (layer {s}): {s}, {d} methods, {d} java lines\n", .{ u.name, u.layer, c.state(), c.total(), c.totalLines() });
        classes = u.classes;
    } else if (db.classes.get(target) != null) {
        single[0] = target;
        classes = &single;
    } else {
        std.debug.print("port: no unit or class named {s}\n", .{target});
        std.process.exit(2);
    }
    for (classes) |name| {
        const cls = db.classes.get(name).?;
        try w.print("\n== {s}  side={s}  unit={s}\n   client/main: {s}/{s}\n", .{ name, cls.side, cls.unit orelse "-", ref_dir, cls.file });
        if (std.mem.eql(u8, cls.side, "cs")) {
            const server_file = try std.fmt.allocPrint(db.gpa, "minecraft_server/src/{s}", .{cls.file["minecraft/src/".len..]});
            try w.print("   server:      {s}/{s}\n", .{ ref_dir, server_file });
        }
        for (cls.methods.items) |i| {
            const m = db.methods.items[i];
            try w.print("  [{t:<8}] {s}\n", .{ m.status, m.id });
            try w.print("             java:{s} lines:{d} side:{s}", .{ m.line, m.lines, m.side });
            if (!std.mem.eql(u8, m.same, "-")) try w.print(" client==server:{s}", .{if (std.mem.eql(u8, m.same, "=")) "yes" else "NO (port both behaviours)"});
            if (!std.mem.eql(u8, m.server_name, "-")) try w.print(" server_name:{s}@{s}", .{ m.server_name, m.server_line });
            if (!std.mem.eql(u8, m.flags, "-")) try w.print(" flags:{s}", .{m.flags});
            if (!std.mem.eql(u8, m.overrides, "-")) try w.print(" overrides:{s}", .{m.overrides});
            try w.print("\n", .{});
            const key = try std.fmt.allocPrint(db.gpa, "{s}.{s}{s}", .{ m.class, m.name, m.desc });
            if (db.overriders.get(key)) |list| {
                try w.print("             overridden by:", .{});
                for (list.items) |o| try w.print(" {s}", .{o});
                try w.print("\n", .{});
            }
            for (m.markers.items) |l| try w.print("             zig: {s}:{d}\n", .{ l.file, l.line });
            if (m.note.len > 0) try w.print("             note: {s}\n", .{m.note});
        }
    }
}

fn cmdNext(db: *Db, w: *Io.Writer, verify: bool, skip: []const u8) !bool {
    outer: for (db.units.items) |u| {
        var sk = std.mem.splitScalar(u8, skip, ',');
        while (sk.next()) |s| if (std.mem.eql(u8, s, u.name)) continue :outer;
        const c = unitCounts(db, u);
        const st = c.state();
        const want = if (verify)
            std.mem.eql(u8, st, "ported")
        else
            std.mem.eql(u8, st, "todo") or std.mem.eql(u8, st, "partial");
        if (want) {
            try w.print("{s}\n", .{u.name});
            return true;
        }
    }
    return false;
}

fn cmdUnits(db: *Db, w: *Io.Writer) !void {
    for (db.units.items, 0..) |u, n| {
        const c = unitCounts(db, u);
        try w.print("{d:>3} {s:<12} {s:<28} {s:<8} {d:>5} lines\n", .{ n + 1, u.layer, u.name, c.state(), c.totalLines() });
    }
}

fn cmdMark(db: *Db, key: []const u8, status: Status, evidence: []const u8, note: []const u8) !void {
    // validate the key
    if (std.mem.findScalar(u8, key, '(') != null) {
        if (db.by_id.get(key) == null) return fail("unknown method id {s}", .{key});
    } else if (std.mem.endsWith(u8, key, "*")) {
        // prefix: ok
    } else if (db.classes.get(key) == null) {
        // allow Class.method without descriptor when unique
        if (std.mem.findScalar(u8, key, '.')) |dot| {
            const cls = db.classes.get(key[0..dot]) orelse return fail("unknown class in {s}", .{key});
            var hit: ?[]const u8 = null;
            for (cls.methods.items) |i| if (std.mem.eql(u8, db.methods.items[i].name, key[dot + 1 ..])) {
                if (hit != null) return fail("{s} is overloaded: pass the full id", .{key});
                hit = db.methods.items[i].id;
            };
            return cmdMark(db, hit orelse return fail("unknown method {s}", .{key}), status, evidence, note);
        }
        if (findUnit(db, key)) |u| {
            for (u.classes) |c| try cmdMark(db, c, status, evidence, note);
            return;
        }
        return fail("{s} is not a method id, class, prefix or unit", .{key});
    }
    for (db.rows.items, 0..) |*r, i| if (std.mem.eql(u8, r.key, key)) {
        // an explicit todo row on its own key is the default: drop it
        if (status == .todo and note.len == 0) {
            _ = db.rows.orderedRemove(i);
            return;
        }
        r.status = status;
        if (evidence.len > 0) r.evidence = evidence;
        if (note.len > 0) r.note = note;
        return;
    };
    try db.rows.append(db.gpa, .{ .key = key, .status = status, .evidence = if (evidence.len > 0) evidence else "-", .note = note });
}

fn writeStatus(db: *Db) !void {
    std.mem.sort(Row, db.rows.items, {}, struct {
        fn lt(_: void, a: Row, b: Row) bool {
            return std.mem.order(u8, a.key, b.key) == .lt;
        }
    }.lt);
    var aw: Io.Writer.Allocating = .init(db.gpa);
    try aw.writer.writeAll(db.status_header);
    try aw.writer.writeAll("key\tstatus\tevidence\tnote\n");
    for (db.rows.items) |r| try aw.writer.print("{s}\t{t}\t{s}\t{s}\n", .{ r.key, r.status, r.evidence, r.note });
    try Io.Dir.cwd().writeFile(db.io, .{ .sub_path = status_path, .data = aw.written() });
}

fn fail(comptime fmt: []const u8, args: anytype) error{Failed} {
    std.debug.print("port: " ++ fmt ++ "\n", args);
    return error.Failed;
}

fn usage() noreturn {
    std.debug.print(
        \\usage: zig build port -- <command>
        \\  check                               validate manifest/status/markers/units
        \\  report                              write port/REPORT.md
        \\  next [--verify] [--skip a,b]        print next unit (exit 3 when none left)
        \\  show <unit|Class>                   worklist for a unit or class
        \\  units                               list units with state
        \\  mark <key> <status> [--evidence e] [note...]
        \\       key: method id | Class.method | Class | Prefix* | unit name
        \\       status: todo ported verified replaced na blocked
        \\
    , .{});
    std.process.exit(2);
}

pub fn main(init: std.process.Init) !void {
    const gpa = init.arena.allocator();
    const io = init.io;
    const args = try init.minimal.args.toSlice(gpa);
    if (args.len < 2) usage();
    const cmd = args[1];

    var out_buf: [16 * 1024]u8 = undefined;
    var out_file = Io.File.stdout().writer(io, &out_buf);
    const w = &out_file.interface;

    var db: Db = .{ .gpa = gpa, .io = io };
    try load(&db);
    const ref_dir = init.environ_map.get("ROSEBED_REF") orelse default_ref_dir;

    if (std.mem.eql(u8, cmd, "check")) {
        try validate(&db);
        for (db.warnings.items) |m| try w.print("warning: {s}\n", .{m});
        for (db.errors.items) |m| try w.print("error: {s}\n", .{m});
        var all: Counts = .{};
        for (db.methods.items) |m| all.add(m);
        try w.print("port: {d} methods: {d} todo, {d} ported, {d} verified, {d} replaced, {d} na, {d} blocked; {d} errors\n", .{
            all.total(), all.get(.todo), all.get(.ported), all.get(.verified), all.get(.replaced), all.get(.na), all.get(.blocked), db.errors.items.len,
        });
        try w.flush();
        if (db.errors.items.len > 0) std.process.exit(1);
    } else if (std.mem.eql(u8, cmd, "report")) {
        try validate(&db);
        var aw: Io.Writer.Allocating = .init(gpa);
        try cmdReport(&db, &aw.writer);
        try Io.Dir.cwd().writeFile(io, .{ .sub_path = report_path, .data = aw.written() });
        try w.print("wrote {s} ({d} errors in check)\n", .{ report_path, db.errors.items.len });
        try w.flush();
    } else if (std.mem.eql(u8, cmd, "next")) {
        var verify = false;
        var skip: []const u8 = "";
        var i: usize = 2;
        while (i < args.len) : (i += 1) {
            if (std.mem.eql(u8, args[i], "--verify")) verify = true else if (std.mem.eql(u8, args[i], "--skip") and i + 1 < args.len) {
                i += 1;
                skip = args[i];
            } else usage();
        }
        const found = try cmdNext(&db, w, verify, skip);
        try w.flush();
        if (!found) std.process.exit(3);
    } else if (std.mem.eql(u8, cmd, "show")) {
        if (args.len != 3) usage();
        try cmdShow(&db, w, args[2], ref_dir);
        try w.flush();
    } else if (std.mem.eql(u8, cmd, "units")) {
        try cmdUnits(&db, w);
        try w.flush();
    } else if (std.mem.eql(u8, cmd, "mark")) {
        if (args.len < 4) usage();
        const status = std.meta.stringToEnum(Status, args[3]) orelse usage();
        var evidence: []const u8 = "";
        var note: std.ArrayList(u8) = .empty;
        var i: usize = 4;
        while (i < args.len) : (i += 1) {
            if (std.mem.eql(u8, args[i], "--evidence") and i + 1 < args.len) {
                i += 1;
                evidence = args[i];
            } else {
                if (note.items.len > 0) try note.append(gpa, ' ');
                try note.appendSlice(gpa, args[i]);
            }
        }
        cmdMark(&db, args[2], status, evidence, note.items) catch std.process.exit(1);
        try writeStatus(&db);
        try w.print("marked {s} {t}\n", .{ args[2], status });
        try w.flush();
    } else usage();
}
