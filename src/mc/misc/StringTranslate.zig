const std = @import("std");

const assets = @import("assets");
const java = @import("java");

const StringTranslate = @This();

const Table = std.StaticStringMap([]const u8);

/// java: StringTranslate.<clinit>()V
const instance: StringTranslate = StringTranslate.init();

translateTable: Table,

/// java: StringTranslate.<init>()V
fn init() StringTranslate {
    // Properties.load twice: the second file overrides the first on equal keys.
    const entries = comptime java.Properties.parse(assets.lang.en_US_lang.bytes ++ "\n" ++ assets.lang.stats_US_lang.bytes);
    comptime var kvs: [entries.len]struct { []const u8, []const u8 } = undefined;
    inline for (entries, 0..) |e, i| kvs[i] = .{ e.key, e.value };
    return .{ .translateTable = comptime Table.initComptime(kvs) };
}

/// java: StringTranslate.getInstance()LStringTranslate;
pub fn getInstance() *const StringTranslate {
    return &instance;
}

/// java: StringTranslate.translateKey(Ljava/lang/String;)Ljava/lang/String;
pub fn translateKey(self: *const StringTranslate, key: []const u8) []const u8 {
    return self.translateTable.get(key) orelse key;
}

/// java: StringTranslate.translateKeyFormat(Ljava/lang/String;[Ljava/lang/Object;)Ljava/lang/String;
pub fn translateKeyFormat(self: *const StringTranslate, gpa: std.mem.Allocator, key: []const u8, args: []const java.Format.Arg) java.Format.Error![]u8 {
    const format = self.translateTable.get(key) orelse key;
    return java.Format.format(gpa, format, args);
}

/// java: StringTranslate.translateNamedKey(Ljava/lang/String;)Ljava/lang/String;
pub fn translateNamedKey(self: *const StringTranslate, gpa: std.mem.Allocator, key: []const u8) std.mem.Allocator.Error![]const u8 {
    const named = try std.mem.concat(gpa, u8, &.{ key, ".name" });
    defer gpa.free(named);
    return self.translateTable.get(named) orelse "";
}
