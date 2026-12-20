const std = @import("std");

const java = @import("java");

const NBTBase = @import("NBTBase.zig");

const NBTTagList = @This();

pub const Base = NBTBase;

base: NBTBase,
tag_list: std.ArrayList(*NBTBase) = .empty,
tag_type: i8 = 0,

/// java: NBTTagList.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*NBTTagList {
    const self = try gpa.create(NBTTagList);
    self.* = .{ .base = .init(gpa, .list) };
    return self;
}

pub fn destroy(self: *NBTTagList) void {
    self.clear();
    self.tag_list.deinit(self.base.gpa);
    self.base.freeKey();
    self.base.gpa.destroy(self);
}

fn clear(self: *NBTTagList) void {
    for (self.tag_list.items) |tag| tag.deinit();
    self.tag_list.clearRetainingCapacity();
}

/// java: NBTTagList.writeTagContents(Ljava/io/DataOutput;)V
pub fn writeTagContents(self: *NBTTagList, w: *std.Io.Writer) NBTBase.WriteError!void {
    if (self.tag_list.items.len > 0) {
        self.tag_type = java.oop.virtual(NBTBase, "getType", self.tag_list.items[0], .{});
    } else {
        self.tag_type = 1;
    }

    try w.writeInt(i8, self.tag_type, .big);
    try w.writeInt(i32, @intCast(self.tag_list.items.len), .big);

    var i: usize = 0;
    while (i < self.tag_list.items.len) : (i += 1) {
        try java.oop.virtual(NBTBase, "writeTagContents", self.tag_list.items[i], .{w});
    }
}

/// java: NBTTagList.readTagContents(Ljava/io/DataInput;)V
pub fn readTagContents(self: *NBTTagList, r: *std.Io.Reader) NBTBase.ReadError!void {
    self.tag_type = try r.takeInt(i8, .big);
    const length = try r.takeInt(i32, .big);
    self.clear();

    var i: i32 = 0;
    while (i < length) : (i += 1) {
        const tag = (try NBTBase.createTagOfType(self.base.gpa, self.tag_type)) orelse return error.NullPointerException;
        errdefer tag.deinit();
        try java.oop.virtual(NBTBase, "readTagContents", tag, .{r});
        try self.tag_list.append(self.base.gpa, tag);
    }
}

/// java: NBTTagList.getType()B
pub fn getType(_: *NBTTagList) i8 {
    return 9;
}

/// java: NBTTagList.toString()Ljava/lang/String;
pub fn toString(self: *const NBTTagList, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    return std.fmt.allocPrint(gpa, "{d} entries of type {s}", .{ self.tag_list.items.len, NBTBase.getTagName(self.tag_type) });
}

/// java: NBTTagList.setTag(LNBTBase;)V
pub fn setTag(self: *NBTTagList, tag: *NBTBase) std.mem.Allocator.Error!void {
    self.tag_type = java.oop.virtual(NBTBase, "getType", tag, .{});
    try self.tag_list.append(self.base.gpa, tag);
}

/// java: NBTTagList.tagAt(I)LNBTBase;
pub fn tagAt(self: *const NBTTagList, index: i32) *NBTBase {
    return self.tag_list.items[@intCast(index)];
}

/// java: NBTTagList.tagCount()I
pub fn tagCount(self: *const NBTTagList) i32 {
    return @intCast(self.tag_list.items.len);
}
