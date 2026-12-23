const std = @import("std");

const java = @import("java");

const Minecraft = @import("Minecraft.zig");
const TexturePackBase = @import("TexturePackBase.zig");
const TexturePackCustom = @import("TexturePackCustom.zig");
const TexturePackDefault = @import("TexturePackDefault.zig");

const TexturePackList = @This();

const oop = java.oop;
const Map = java.HashMap([]const u8, *TexturePackBase, java.StringContext);

const DirEntry = struct {
    name: []const u8,
    is_file: bool,
};

// Java: name.toLowerCase().endsWith(".zip"); only the tail matters, ASCII lowering.
fn endsWithZip(name: []const u8) bool {
    const suffix = ".zip";
    if (name.len < suffix.len) return false;
    for (name[name.len - suffix.len ..], suffix) |a, b| {
        const lo = if (a >= 'A' and a <= 'Z') a + 32 else a;
        if (lo != b) return false;
    }
    return true;
}

fn dirIsDirectory(io: std.Io, dir: []const u8) bool {
    std.Io.Dir.cwd().access(io, dir, .{}) catch return false;
    const stat = std.Io.Dir.cwd().statFile(io, dir, .{}) catch return false;
    return stat.kind == .directory;
}

fn listDir(gpa: std.mem.Allocator, io: std.Io, dir: []const u8) ?[]DirEntry {
    std.Io.Dir.cwd().access(io, dir, .{}) catch return null;
    var d = std.Io.Dir.cwd().openDir(io, dir, .{ .iterate = true }) catch return null;
    defer d.close(io);
    var entries: std.ArrayList(DirEntry) = .empty;
    errdefer entries.deinit(gpa);
    var it = d.iterate();
    while (it.next(io) catch return null) |entry| {
        const name = gpa.dupe(u8, entry.name) catch return null;
        entries.append(gpa, .{ .name = name, .is_file = entry.kind == .file }) catch return null;
    }
    return entries.toOwnedSlice(gpa) catch null;
}

gpa: std.mem.Allocator,
io: std.Io,
mc: *Minecraft,
texture_pack_dir: []const u8,
current_texture_pack: []const u8,
selected_texture_pack: ?*TexturePackBase = null,
default_texture_pack: *TexturePackDefault,
available_texture_packs: std.ArrayList(*TexturePackBase) = .empty,
field_6538_d: Map = .empty,

/// java: TexturePackList.<init>(LMinecraft;Ljava/io/File;)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, mc: *Minecraft, dir: []const u8) !*TexturePackList {
    const texture_pack_dir = try std.fs.path.join(gpa, &.{ dir, "texturepacks" });
    errdefer gpa.free(texture_pack_dir);
    const current_texture_pack = try gpa.dupe(u8, mc.game_settings.skin);
    errdefer gpa.free(current_texture_pack);
    const self = try gpa.create(TexturePackList);
    errdefer gpa.destroy(self);
    self.* = .{
        .gpa = gpa,
        .io = io,
        .mc = mc,
        .texture_pack_dir = texture_pack_dir,
        .current_texture_pack = current_texture_pack,
        .default_texture_pack = undefined,
    };
    std.Io.Dir.cwd().access(io, self.texture_pack_dir, .{}) catch {
        std.Io.Dir.cwd().createDirPath(io, self.texture_pack_dir) catch {};
    };
    self.default_texture_pack = try gpa.create(TexturePackDefault);
    self.default_texture_pack.* = TexturePackDefault.init();
    errdefer gpa.destroy(self.default_texture_pack);
    try self.updateAvaliableTexturePacks();
    oop.virtual(TexturePackBase, "func_6482_a", self.selected_texture_pack.?, .{});
    return self;
}

pub fn deinit(self: *TexturePackList) void {
    var it = self.field_6538_d.iterator();
    while (it.next()) |node| {
        self.gpa.free(node.key);
        const custom: *TexturePackCustom = @fieldParentPtr("base", node.value);
        custom.deinit();
        self.gpa.destroy(custom);
    }
    self.field_6538_d.deinit(self.gpa);
    self.gpa.destroy(self.default_texture_pack);
    self.gpa.free(self.texture_pack_dir);
    self.gpa.free(self.current_texture_pack);
    self.available_texture_packs.deinit(self.gpa);
    self.gpa.destroy(self);
}

fn addPack(self: *TexturePackList, path: []const u8, name: []const u8, size: i64, mtime: i64, found: *std.ArrayList(*TexturePackBase)) !void {
    const key = try std.fmt.allocPrint(self.gpa, "{s}:{d}:{d}", .{ name, size, mtime });
    const fresh = !self.field_6538_d.containsKey(key);
    if (fresh) {
        const custom = try TexturePackCustom.init(self.gpa, self.io, path);
        custom.base.field_6488_d = key;
        _ = try self.field_6538_d.put(self.gpa, key, oop.cast(TexturePackBase, custom));
        custom.func_6485_a(self.mc) catch |e| {
            std.debug.print("{s}\n", .{@errorName(e)});
            return;
        };
    }
    const pack = self.field_6538_d.get(key).?;
    if (!fresh) self.gpa.free(key);
    if (std.mem.eql(u8, pack.texture_pack_file_name.?, self.current_texture_pack)) {
        self.selected_texture_pack = pack;
    }
    try found.append(self.gpa, pack);
}

/// java: TexturePackList.updateAvaliableTexturePacks()V
pub fn updateAvaliableTexturePacks(self: *TexturePackList) !void {
    var found: std.ArrayList(*TexturePackBase) = .empty;
    errdefer found.deinit(self.gpa);
    self.selected_texture_pack = null;
    try found.append(self.gpa, oop.cast(TexturePackBase, self.default_texture_pack));
    if (dirIsDirectory(self.io, self.texture_pack_dir)) {
        if (listDir(self.gpa, self.io, self.texture_pack_dir)) |entries| {
            defer {
                for (entries) |e| self.gpa.free(e.name);
                self.gpa.free(entries);
            }
            for (entries) |entry| {
                if (!entry.is_file) continue;
                if (!endsWithZip(entry.name)) continue;
                const path = try std.fs.path.join(self.gpa, &.{ self.texture_pack_dir, entry.name });
                var size: i64 = 0;
                var mtime: i64 = 0;
                if (std.Io.Dir.cwd().statFile(self.io, path, .{})) |stat| {
                    size = @as(i64, @intCast(stat.size));
                    mtime = @intCast(@divTrunc(stat.mtime.nanoseconds, std.time.ns_per_ms));
                } else |_| {}
                self.addPack(path, entry.name, size, mtime, &found) catch |e| {
                    std.debug.print("{s}\n", .{@errorName(e)});
                };
                self.gpa.free(path);
            }
        }
    }
    if (self.selected_texture_pack == null) {
        self.selected_texture_pack = oop.cast(TexturePackBase, self.default_texture_pack);
    }
    var dropped: std.ArrayList(*TexturePackBase) = .empty;
    defer dropped.deinit(self.gpa);
    for (self.available_texture_packs.items) |old| {
        var in_found = false;
        for (found.items) |f| {
            if (f == old) {
                in_found = true;
                break;
            }
        }
        if (!in_found) try dropped.append(self.gpa, old);
    }
    for (dropped.items) |pack| {
        oop.virtual(TexturePackBase, "func_6484_b", pack, .{self.mc});
        if (pack.field_6488_d) |k| {
            _ = self.field_6538_d.remove(self.gpa, k);
            self.gpa.free(k);
            const custom: *TexturePackCustom = @fieldParentPtr("base", pack);
            custom.deinit();
            self.gpa.destroy(custom);
        }
    }
    self.available_texture_packs.deinit(self.gpa);
    self.available_texture_packs = found;
}

/// java: TexturePackList.setTexturePack(LTexturePackBase;)Z
pub fn setTexturePack(self: *TexturePackList, pack: *TexturePackBase) !bool {
    if (self.selected_texture_pack == pack) return false;
    oop.virtual(TexturePackBase, "closeTexturePackFile", self.selected_texture_pack.?, .{});
    self.gpa.free(self.current_texture_pack);
    self.current_texture_pack = try self.gpa.dupe(u8, pack.texture_pack_file_name.?);
    self.selected_texture_pack = pack;
    self.mc.game_settings.skin = self.current_texture_pack;
    self.mc.game_settings.saveOptions();
    oop.virtual(TexturePackBase, "func_6482_a", pack, .{});
    return true;
}

/// java: TexturePackList.availableTexturePacks()Ljava/util/List;
pub fn availableTexturePacks(self: *TexturePackList) ![]*TexturePackBase {
    return try self.gpa.dupe(*TexturePackBase, self.available_texture_packs.items);
}
