const std = @import("std");

const java = @import("java");

const NBTBase = @import("NBTBase.zig");
const NBTTagByte = @import("NBTTagByte.zig");
const NBTTagByteArray = @import("NBTTagByteArray.zig");
const NBTTagDouble = @import("NBTTagDouble.zig");
const NBTTagFloat = @import("NBTTagFloat.zig");
const NBTTagInt = @import("NBTTagInt.zig");
const NBTTagList = @import("NBTTagList.zig");
const NBTTagLong = @import("NBTTagLong.zig");
const NBTTagShort = @import("NBTTagShort.zig");
const NBTTagString = @import("NBTTagString.zig");

const NBTTagCompound = @This();

pub const Base = NBTBase;

pub const Entry = struct {
    key: []u8,
    tag: *NBTBase,
};

base: NBTBase,
// Java keeps a HashMap<String, NBTBase>. The entries are kept in the order Java 8 iterates
// them: by bucket (hash ^ hash >>> 16, masked by the table size), then in insertion order.
entries: std.ArrayList(Entry) = .empty,
capacity: u32 = 16,
// Java answers a missing key with a fresh unattached tag. The compound owns those.
defaults: std.ArrayList(*NBTBase) = .empty,

/// java: NBTTagCompound.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*NBTTagCompound {
    const self = try gpa.create(NBTTagCompound);
    self.* = .{ .base = .init(gpa, .compound) };
    return self;
}

pub fn destroy(self: *NBTTagCompound) void {
    const gpa = self.base.gpa;
    self.clear();
    self.entries.deinit(gpa);
    for (self.defaults.items) |tag| tag.deinit();
    self.defaults.deinit(gpa);
    self.base.freeKey();
    gpa.destroy(self);
}

// HashMap.clear(): the table keeps its size.
fn clear(self: *NBTTagCompound) void {
    for (self.entries.items) |entry| {
        self.base.gpa.free(entry.key);
        entry.tag.deinit();
    }
    self.entries.clearRetainingCapacity();
}

fn bucketOf(key: []const u8, capacity: u32) u32 {
    const h: u32 = @bitCast(java.string.hashCode(key));
    return (h ^ (h >> 16)) & (capacity - 1);
}

fn indexOf(self: *const NBTTagCompound, key: []const u8) ?usize {
    for (self.entries.items, 0..) |entry, i| {
        if (std.mem.eql(u8, entry.key, key)) return i;
    }
    return null;
}

fn resize(self: *NBTTagCompound) void {
    self.capacity *= 2;
    const capacity = self.capacity;
    const Order = struct {
        fn lessThan(cap: u32, a: Entry, b: Entry) bool {
            return bucketOf(a.key, cap) < bucketOf(b.key, cap);
        }
    };
    std.sort.insertion(Entry, self.entries.items, capacity, Order.lessThan);
}

// HashMap.put. A replaced tag is released, unless it is the very tag being put.
fn put(self: *NBTTagCompound, key: []const u8, tag: *NBTBase) std.mem.Allocator.Error!void {
    const gpa = self.base.gpa;
    if (self.indexOf(key)) |i| {
        const old = self.entries.items[i].tag;
        self.entries.items[i].tag = tag;
        if (old != tag) old.deinit();
        return;
    }
    const copy = try gpa.dupe(u8, key);
    errdefer gpa.free(copy);
    const bucket = bucketOf(key, self.capacity);
    var in_bucket: usize = 0;
    var at: usize = self.entries.items.len;
    for (self.entries.items, 0..) |entry, i| {
        const b = bucketOf(entry.key, self.capacity);
        if (b == bucket) in_bucket += 1;
        if (b > bucket and at == self.entries.items.len) at = i;
    }
    try self.entries.insert(gpa, at, .{ .key = copy, .tag = tag });
    // A 9th node in one bin calls treeifyBin, which only resizes the table below 64.
    // Treeified bins are not reproduced (DIVERGENCES.md).
    if (in_bucket >= 8 and self.capacity < 64) self.resize();
    if (self.entries.items.len > self.capacity / 4 * 3) self.resize();
}

fn putNew(self: *NBTTagCompound, key: []const u8, tag: *NBTBase) std.mem.Allocator.Error!void {
    errdefer tag.deinit();
    try self.put(key, try tag.setKey(key));
}

fn typed(comptime T: type, tag: *NBTBase) *T {
    if (!java.oop.instanceOf(T, tag)) @panic("ClassCastException");
    return java.oop.cast(T, tag);
}

/// java: NBTTagCompound.writeTagContents(Ljava/io/DataOutput;)V
pub fn writeTagContents(self: *NBTTagCompound, w: *std.Io.Writer) NBTBase.WriteError!void {
    for (self.entries.items) |entry| {
        try NBTBase.writeTag(entry.tag, w);
    }

    try w.writeInt(i8, 0, .big);
}

/// java: NBTTagCompound.readTagContents(Ljava/io/DataInput;)V
pub fn readTagContents(self: *NBTTagCompound, r: *std.Io.Reader) NBTBase.ReadError!void {
    self.clear();

    while (true) {
        const tag = try NBTBase.readTag(self.base.gpa, r);
        if (java.oop.virtual(NBTBase, "getType", tag, .{}) == 0) {
            tag.deinit();
            return;
        }

        errdefer tag.deinit();
        try self.put(tag.getKey(), tag);
    }
}

/// java: NBTTagCompound.func_28110_c()Ljava/util/Collection;
pub fn values(self: *const NBTTagCompound) []const Entry {
    return self.entries.items;
}

/// java: NBTTagCompound.getType()B
pub fn getType(_: *NBTTagCompound) i8 {
    return 10;
}

/// java: NBTTagCompound.setTag(Ljava/lang/String;LNBTBase;)V
pub fn setTag(self: *NBTTagCompound, key: []const u8, tag: *NBTBase) std.mem.Allocator.Error!void {
    try self.put(key, try tag.setKey(key));
}

/// java: NBTTagCompound.setByte(Ljava/lang/String;B)V
pub fn setByte(self: *NBTTagCompound, key: []const u8, value: i8) std.mem.Allocator.Error!void {
    try self.putNew(key, &(try NBTTagByte.initValue(self.base.gpa, value)).base);
}

/// java: NBTTagCompound.setShort(Ljava/lang/String;S)V
pub fn setShort(self: *NBTTagCompound, key: []const u8, value: i16) std.mem.Allocator.Error!void {
    try self.putNew(key, &(try NBTTagShort.initValue(self.base.gpa, value)).base);
}

/// java: NBTTagCompound.setInteger(Ljava/lang/String;I)V
pub fn setInteger(self: *NBTTagCompound, key: []const u8, value: i32) std.mem.Allocator.Error!void {
    try self.putNew(key, &(try NBTTagInt.initValue(self.base.gpa, value)).base);
}

/// java: NBTTagCompound.setLong(Ljava/lang/String;J)V
pub fn setLong(self: *NBTTagCompound, key: []const u8, value: i64) std.mem.Allocator.Error!void {
    try self.putNew(key, &(try NBTTagLong.initValue(self.base.gpa, value)).base);
}

/// java: NBTTagCompound.setFloat(Ljava/lang/String;F)V
pub fn setFloat(self: *NBTTagCompound, key: []const u8, value: f32) std.mem.Allocator.Error!void {
    try self.putNew(key, &(try NBTTagFloat.initValue(self.base.gpa, value)).base);
}

/// java: NBTTagCompound.setDouble(Ljava/lang/String;D)V
pub fn setDouble(self: *NBTTagCompound, key: []const u8, value: f64) std.mem.Allocator.Error!void {
    try self.putNew(key, &(try NBTTagDouble.initValue(self.base.gpa, value)).base);
}

/// java: NBTTagCompound.setString(Ljava/lang/String;Ljava/lang/String;)V
pub fn setString(self: *NBTTagCompound, key: []const u8, value: []const u8) std.mem.Allocator.Error!void {
    try self.putNew(key, &(try NBTTagString.initValue(self.base.gpa, value)).base);
}

/// java: NBTTagCompound.setByteArray(Ljava/lang/String;[B)V
pub fn setByteArray(self: *NBTTagCompound, key: []const u8, value: []i8) std.mem.Allocator.Error!void {
    try self.putNew(key, &(try NBTTagByteArray.initValue(self.base.gpa, value)).base);
}

/// java: NBTTagCompound.setCompoundTag(Ljava/lang/String;LNBTTagCompound;)V
pub fn setCompoundTag(self: *NBTTagCompound, key: []const u8, value: *NBTTagCompound) std.mem.Allocator.Error!void {
    try self.put(key, try value.base.setKey(key));
}

/// java: NBTTagCompound.setBoolean(Ljava/lang/String;Z)V
pub fn setBoolean(self: *NBTTagCompound, key: []const u8, value: bool) std.mem.Allocator.Error!void {
    try self.setByte(key, @as(i8, if (value) 1 else 0));
}

/// java: NBTTagCompound.hasKey(Ljava/lang/String;)Z
pub fn hasKey(self: *const NBTTagCompound, key: []const u8) bool {
    return self.indexOf(key) != null;
}

fn get(self: *const NBTTagCompound, key: []const u8) *NBTBase {
    return self.entries.items[self.indexOf(key).?].tag;
}

/// java: NBTTagCompound.getByte(Ljava/lang/String;)B
pub fn getByte(self: *const NBTTagCompound, key: []const u8) i8 {
    return if (!self.hasKey(key)) 0 else typed(NBTTagByte, self.get(key)).byte_value;
}

/// java: NBTTagCompound.getShort(Ljava/lang/String;)S
pub fn getShort(self: *const NBTTagCompound, key: []const u8) i16 {
    return if (!self.hasKey(key)) 0 else typed(NBTTagShort, self.get(key)).short_value;
}

/// java: NBTTagCompound.getInteger(Ljava/lang/String;)I
pub fn getInteger(self: *const NBTTagCompound, key: []const u8) i32 {
    return if (!self.hasKey(key)) 0 else typed(NBTTagInt, self.get(key)).int_value;
}

/// java: NBTTagCompound.getLong(Ljava/lang/String;)J
pub fn getLong(self: *const NBTTagCompound, key: []const u8) i64 {
    return if (!self.hasKey(key)) 0 else typed(NBTTagLong, self.get(key)).long_value;
}

/// java: NBTTagCompound.getFloat(Ljava/lang/String;)F
pub fn getFloat(self: *const NBTTagCompound, key: []const u8) f32 {
    return if (!self.hasKey(key)) 0.0 else typed(NBTTagFloat, self.get(key)).float_value;
}

/// java: NBTTagCompound.getDouble(Ljava/lang/String;)D
pub fn getDouble(self: *const NBTTagCompound, key: []const u8) f64 {
    return if (!self.hasKey(key)) 0.0 else typed(NBTTagDouble, self.get(key)).double_value;
}

/// java: NBTTagCompound.getString(Ljava/lang/String;)Ljava/lang/String;
pub fn getString(self: *const NBTTagCompound, key: []const u8) []const u8 {
    return if (!self.hasKey(key)) "" else typed(NBTTagString, self.get(key)).string_value.?;
}

/// java: NBTTagCompound.getByteArray(Ljava/lang/String;)[B
pub fn getByteArray(self: *const NBTTagCompound, key: []const u8) []i8 {
    return if (!self.hasKey(key)) @constCast(&[_]i8{}) else typed(NBTTagByteArray, self.get(key)).byte_array.?;
}

/// java: NBTTagCompound.getCompoundTag(Ljava/lang/String;)LNBTTagCompound;
pub fn getCompoundTag(self: *NBTTagCompound, key: []const u8) std.mem.Allocator.Error!*NBTTagCompound {
    if (self.hasKey(key)) return typed(NBTTagCompound, self.get(key));
    const fresh = try init(self.base.gpa);
    errdefer fresh.base.deinit();
    try self.defaults.append(self.base.gpa, &fresh.base);
    return fresh;
}

/// java: NBTTagCompound.getTagList(Ljava/lang/String;)LNBTTagList;
pub fn getTagList(self: *NBTTagCompound, key: []const u8) std.mem.Allocator.Error!*NBTTagList {
    if (self.hasKey(key)) return typed(NBTTagList, self.get(key));
    const fresh = try NBTTagList.init(self.base.gpa);
    errdefer fresh.base.deinit();
    try self.defaults.append(self.base.gpa, &fresh.base);
    return fresh;
}

/// java: NBTTagCompound.getBoolean(Ljava/lang/String;)Z
pub fn getBoolean(self: *const NBTTagCompound, key: []const u8) bool {
    return self.getByte(key) != 0;
}

/// java: NBTTagCompound.toString()Ljava/lang/String;
pub fn toString(self: *const NBTTagCompound, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    return std.fmt.allocPrint(gpa, "{d} entries", .{self.entries.items.len});
}
