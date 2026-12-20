const std = @import("std");

const java = @import("java");

const NBTTagByte = @import("NBTTagByte.zig");
const NBTTagByteArray = @import("NBTTagByteArray.zig");
const NBTTagCompound = @import("NBTTagCompound.zig");
const NBTTagDouble = @import("NBTTagDouble.zig");
const NBTTagEnd = @import("NBTTagEnd.zig");
const NBTTagFloat = @import("NBTTagFloat.zig");
const NBTTagInt = @import("NBTTagInt.zig");
const NBTTagList = @import("NBTTagList.zig");
const NBTTagLong = @import("NBTTagLong.zig");
const NBTTagShort = @import("NBTTagShort.zig");
const NBTTagString = @import("NBTTagString.zig");

const NBTBase = @This();

pub const ReadError = std.mem.Allocator.Error || std.Io.Reader.Error || error{ UTFDataFormat, NullPointerException, NegativeArraySize };
pub const WriteError = std.Io.Writer.Error || error{UTFDataFormat};

pub const Kind = enum {
    end,
    byte,
    short,
    int,
    long,
    float,
    double,
    byte_array,
    string,
    list,
    compound,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .end => NBTTagEnd,
            .byte => NBTTagByte,
            .short => NBTTagShort,
            .int => NBTTagInt,
            .long => NBTTagLong,
            .float => NBTTagFloat,
            .double => NBTTagDouble,
            .byte_array => NBTTagByteArray,
            .string => NBTTagString,
            .list => NBTTagList,
            .compound => NBTTagCompound,
        };
    }
};

kind: Kind,
gpa: std.mem.Allocator,
key: ?[]u8 = null,

/// java: NBTBase.<init>()V
pub fn init(gpa: std.mem.Allocator, kind: Kind) NBTBase {
    return .{ .kind = kind, .gpa = gpa };
}

// Java relies on the GC. The tag, its key and what it owns are released together.
pub fn deinit(self: *NBTBase) void {
    switch (self.kind) {
        inline else => |k| {
            const T = k.Type();
            T.destroy(java.oop.cast(T, self));
        },
    }
}

pub fn freeKey(self: *NBTBase) void {
    if (self.key) |key| self.gpa.free(key);
    self.key = null;
}

// The three abstract methods only type the virtual calls; every kind overrides them.
pub fn writeTagContents(_: *NBTBase, _: *std.Io.Writer) WriteError!void {
    unreachable;
}

pub fn readTagContents(_: *NBTBase, _: *std.Io.Reader) ReadError!void {
    unreachable;
}

pub fn getType(_: *NBTBase) i8 {
    unreachable; // abstract: every kind overrides it
}

/// java: NBTBase.getKey()Ljava/lang/String;
pub fn getKey(self: *const NBTBase) []const u8 {
    return if (self.key == null) "" else self.key.?;
}

/// java: NBTBase.setKey(Ljava/lang/String;)LNBTBase;
pub fn setKey(self: *NBTBase, key: []const u8) std.mem.Allocator.Error!*NBTBase {
    const copy = try self.gpa.dupe(u8, key);
    self.freeKey();
    self.key = copy;
    return self;
}

/// java: NBTBase.readTag(Ljava/io/DataInput;)LNBTBase;
pub fn readTag(gpa: std.mem.Allocator, r: *std.Io.Reader) ReadError!*NBTBase {
    const tag_type = try r.takeInt(i8, .big);
    if (tag_type == 0) {
        return &(try NBTTagEnd.init(gpa)).base;
    } else {
        const tag = (try createTagOfType(gpa, tag_type)) orelse return error.NullPointerException;
        errdefer tag.deinit();
        const key = try java.string.readUTF(gpa, r);
        tag.freeKey();
        tag.key = key;
        try java.oop.virtual(NBTBase, "readTagContents", tag, .{r});
        return tag;
    }
}

/// java: NBTBase.writeTag(LNBTBase;Ljava/io/DataOutput;)V
pub fn writeTag(tag: *NBTBase, w: *std.Io.Writer) WriteError!void {
    try w.writeInt(i8, java.oop.virtual(NBTBase, "getType", tag, .{}), .big);
    if (java.oop.virtual(NBTBase, "getType", tag, .{}) != 0) {
        try java.string.writeUTF(w, tag.getKey());
        try java.oop.virtual(NBTBase, "writeTagContents", tag, .{w});
    }
}

/// java: NBTBase.createTagOfType(B)LNBTBase;
pub fn createTagOfType(gpa: std.mem.Allocator, tag_type: i8) std.mem.Allocator.Error!?*NBTBase {
    switch (tag_type) {
        0 => return &(try NBTTagEnd.init(gpa)).base,
        1 => return &(try NBTTagByte.init(gpa)).base,
        2 => return &(try NBTTagShort.init(gpa)).base,
        3 => return &(try NBTTagInt.init(gpa)).base,
        4 => return &(try NBTTagLong.init(gpa)).base,
        5 => return &(try NBTTagFloat.init(gpa)).base,
        6 => return &(try NBTTagDouble.init(gpa)).base,
        7 => return &(try NBTTagByteArray.init(gpa)).base,
        8 => return &(try NBTTagString.init(gpa)).base,
        9 => return &(try NBTTagList.init(gpa)).base,
        10 => return &(try NBTTagCompound.init(gpa)).base,
        else => return null,
    }
}

/// java: NBTBase.getTagName(B)Ljava/lang/String;
pub fn getTagName(tag_type: i8) []const u8 {
    switch (tag_type) {
        0 => return "TAG_End",
        1 => return "TAG_Byte",
        2 => return "TAG_Short",
        3 => return "TAG_Int",
        4 => return "TAG_Long",
        5 => return "TAG_Float",
        6 => return "TAG_Double",
        7 => return "TAG_Byte_Array",
        8 => return "TAG_String",
        9 => return "TAG_List",
        10 => return "TAG_Compound",
        else => return "UNKNOWN",
    }
}
