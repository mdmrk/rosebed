const std = @import("std");

const java = @import("java");

const SaveFormatComparator = @This();

file_name: []u8,
display_name: []u8,
field_22169_c: i64,
field_22168_d: i64,
field_22167_e: bool,

/// java: SaveFormatComparator.<init>(Ljava/lang/String;Ljava/lang/String;JJZ)V
pub fn init(gpa: std.mem.Allocator, file_name: []const u8, display_name: []const u8, last_played: i64, size: i64, needs_conversion: bool) !*SaveFormatComparator {
    const self = try gpa.create(SaveFormatComparator);
    errdefer gpa.destroy(self);
    const file = try gpa.dupe(u8, file_name);
    errdefer gpa.free(file);
    self.* = .{ .file_name = file, .display_name = try gpa.dupe(u8, display_name), .field_22169_c = last_played, .field_22168_d = size, .field_22167_e = needs_conversion };
    return self;
}

pub fn destroy(self: *SaveFormatComparator, gpa: std.mem.Allocator) void {
    gpa.free(self.file_name);
    gpa.free(self.display_name);
    gpa.destroy(self);
}

/// java: SaveFormatComparator.getFileName()Ljava/lang/String;
pub fn getFileName(self: *const SaveFormatComparator) []const u8 {
    return self.file_name;
}

/// java: SaveFormatComparator.getDisplayName()Ljava/lang/String;
pub fn getDisplayName(self: *const SaveFormatComparator) []const u8 {
    return self.display_name;
}

/// java: SaveFormatComparator.func_22159_c()J
pub fn func_22159_c(self: *const SaveFormatComparator) i64 {
    return self.field_22168_d;
}

/// java: SaveFormatComparator.func_22161_d()Z
pub fn func_22161_d(self: *const SaveFormatComparator) bool {
    return self.field_22167_e;
}

/// java: SaveFormatComparator.func_22163_e()J
pub fn func_22163_e(self: *const SaveFormatComparator) i64 {
    return self.field_22169_c;
}

/// java: SaveFormatComparator.func_22160_a(LSaveFormatComparator;)I
pub fn func_22160_a(self: *const SaveFormatComparator, other: *const SaveFormatComparator) i32 {
    return if (self.field_22169_c < other.field_22169_c) 1 else if (self.field_22169_c > other.field_22169_c) -1 else compareStrings(self.file_name, other.file_name);
}

/// java: SaveFormatComparator.compareTo(Ljava/lang/Object;)I
pub fn compareTo(self: *const SaveFormatComparator, other: *const SaveFormatComparator) i32 {
    return self.func_22160_a(other);
}

// String.compareTo, over UTF-16 units.
fn compareStrings(a: []const u8, b: []const u8) i32 {
    var x: java.string.Utf16Iterator = .{ .bytes = a };
    var y: java.string.Utf16Iterator = .{ .bytes = b };
    while (true) {
        const c = x.next() orelse break;
        const d = y.next() orelse break;
        if (c != d) return @as(i32, c) - @as(i32, d);
    }
    return java.string.length(a) - java.string.length(b);
}
