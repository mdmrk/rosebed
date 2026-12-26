const std = @import("std");

const java = @import("java");
const int = java.int;

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const ItemStack = @import("../item/ItemStack.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const ChunkLoader = @import("../world/ChunkLoader.zig");
const World = @import("../world/World.zig");
const MapCoord = @import("MapCoord.zig");
const MapDataBase = @import("MapDataBase.zig");
const MapInfo = @import("MapInfo.zig");

const MapData = @This();

pub const Base = MapDataBase;

base: MapDataBase,
gpa: std.mem.Allocator,
center_x: i32 = 0,
center_z: i32 = 0,
world_type: i8 = 0,
scale: i8 = 0,
// A slice: a saved map may carry an array of any length.
colors: []i8,
update_count: i32 = 0,
infos: std.ArrayList(*MapInfo) = .empty,
// Java keys this by the player, whose equals and hashCode are the entity id.
by_player: java.HashMap(i32, *MapInfo, java.IntegerContext) = .empty,
coords: std.ArrayList(MapCoord) = .empty,

/// java: MapData.<init>(Ljava/lang/String;)V
pub fn init(gpa: std.mem.Allocator, name: []const u8) std.mem.Allocator.Error!*MapData {
    const self = try gpa.create(MapData);
    errdefer gpa.destroy(self);
    const colors = try gpa.alloc(i8, 16384);
    errdefer gpa.free(colors);
    @memset(colors, 0);
    self.* = .{ .base = try .init(gpa, .map_data, name), .gpa = gpa, .colors = colors };
    return self;
}

pub fn destroy(self: *MapData) void {
    const gpa = self.gpa;
    for (self.infos.items) |info| self.destroyInfo(info);
    self.infos.deinit(gpa);
    self.by_player.deinit(gpa);
    self.coords.deinit(gpa);
    gpa.free(self.colors);
    gpa.free(self.base.name);
    gpa.destroy(self);
}

fn destroyInfo(self: *MapData, info: *MapInfo) void {
    info.deinit(self.gpa);
    self.gpa.destroy(info);
}

/// java: MapData.readFromNBT(LNBTTagCompound;)V
pub fn readFromNBT(self: *MapData, tag: *NBTTagCompound) MapDataBase.ReadError!void {
    // What was read before a tag of another type stays.
    try ChunkLoader.checkType(tag, "dimension", .byte);
    self.world_type = tag.getByte("dimension");
    try ChunkLoader.checkType(tag, "xCenter", .int);
    self.center_x = tag.getInteger("xCenter");
    try ChunkLoader.checkType(tag, "zCenter", .int);
    self.center_z = tag.getInteger("zCenter");
    try ChunkLoader.checkType(tag, "scale", .byte);
    self.scale = tag.getByte("scale");
    if (self.scale < 0) {
        self.scale = 0;
    }

    if (self.scale > 4) {
        self.scale = 4;
    }

    try ChunkLoader.checkType(tag, "width", .short);
    const width: i32 = tag.getShort("width");
    try ChunkLoader.checkType(tag, "height", .short);
    const height: i32 = tag.getShort("height");
    try ChunkLoader.checkType(tag, "colors", .byte_array);
    if (width == 128 and height == 128) {
        const colors = try self.gpa.dupe(i8, tag.getByteArray("colors"));
        self.gpa.free(self.colors);
        self.colors = colors;
    } else {
        const saved = tag.getByteArray("colors");
        const colors = try self.gpa.alloc(i8, 16384);
        @memset(colors, 0);
        self.gpa.free(self.colors);
        self.colors = colors;
        const left = int.idiv(128 - width, 2);
        const top = int.idiv(128 - height, 2);

        var y: i32 = 0;
        while (y < height) : (y += 1) {
            const row = y +% top;
            // b1.7.3 writes `||`, so no row or column is ever skipped.
            if (row >= 0 or row < 128) {
                var x: i32 = 0;
                while (x < width) : (x += 1) {
                    const column = x +% left;
                    if (column >= 0 or column < 128) {
                        const to = column +% row *% 128;
                        const from = x +% y *% width;
                        if (from < 0 or from >= saved.len) return error.IndexOutOfBounds;
                        if (to < 0 or to >= self.colors.len) return error.IndexOutOfBounds;
                        self.colors[@intCast(to)] = saved[@intCast(from)];
                    }
                }
            }
        }
    }
}

/// java: MapData.writeToNBT(LNBTTagCompound;)V
pub fn writeToNBT(self: *MapData, tag: *NBTTagCompound) std.mem.Allocator.Error!void {
    try tag.setByte("dimension", self.world_type);
    try tag.setInteger("xCenter", self.center_x);
    try tag.setInteger("zCenter", self.center_z);
    try tag.setByte("scale", self.scale);
    try tag.setShort("width", 128);
    try tag.setShort("height", 128);
    try tag.setByteArray("colors", self.colors);
}

/// java: MapData.func_28169_a(LEntityPlayer;LItemStack;)V
pub fn func_28169_a(self: *MapData, player: *EntityPlayer, stack: *ItemStack) void {
    self.updateViewers(player, stack) catch @panic("OutOfMemory");
}

fn updateViewers(self: *MapData, player: *EntityPlayer, stack: *ItemStack) std.mem.Allocator.Error!void {
    const gpa = self.gpa;
    if (!self.by_player.containsKey(player.base.base.entity_id)) {
        try self.infos.ensureUnusedCapacity(gpa, 1);
        const info = try gpa.create(MapInfo);
        errdefer gpa.destroy(info);
        info.* = .init(self, player);
        _ = try self.by_player.put(gpa, player.base.base.entity_id, info);
        self.infos.appendAssumeCapacity(info);
    }

    self.coords.clearRetainingCapacity();

    var i: usize = 0;
    while (i < self.infos.items.len) : (i += 1) {
        const info = self.infos.items[i];
        const viewer = &info.player.base.base;
        if (!viewer.is_dead and info.player.inventory.func_28018_c(stack)) {
            const size: f32 = @floatFromInt(int.ishl(1, self.scale));
            const dx = @as(f32, @floatCast(viewer.pos_x - @as(f64, @floatFromInt(self.center_x)))) / size;
            const dz = @as(f32, @floatCast(viewer.pos_z - @as(f64, @floatFromInt(self.center_z)))) / size;
            const half_x: f32 = 64;
            const half_z: f32 = 64;
            if (dx >= -half_x and dz >= -half_z and dx <= half_x and dz <= half_z) {
                const icon: i8 = 0;
                const x = int.i2b(int.d2i(@as(f64, dx * 2.0) + 0.5));
                const z = int.i2b(int.d2i(@as(f64, dz * 2.0) + 0.5));
                // The yaw is the caller's, not the viewer's.
                var rotation = int.i2b(int.d2i(@as(f64, player.base.base.rotation_yaw * 16.0 / 360.0) + 0.5));
                if (self.world_type < 0) {
                    const time = int.idiv(self.update_count, 10);
                    rotation = int.i2b(int.ishr(time *% time *% 34187121 +% time *% 121, 15) & 15);
                }

                if (info.player.dimension == self.world_type) {
                    try self.coords.append(gpa, .init(self, icon, x, z, rotation));
                }
            }
        } else {
            _ = self.by_player.remove(gpa, viewer.entity_id);
            _ = self.infos.orderedRemove(i);
            self.destroyInfo(info);
        }
    }
}

/// java: MapData.func_28170_a(III)V
pub fn func_28170_a(self: *MapData, column: i32, min: i32, max: i32) void {
    self.base.markDirty();

    for (self.infos.items) |info| {
        const x: usize = @intCast(column);
        if (info.field_28119_b[x] < 0 or info.field_28119_b[x] > min) {
            info.field_28119_b[x] = min;
        }

        if (info.field_28124_c[x] < 0 or info.field_28124_c[x] < max) {
            info.field_28124_c[x] = max;
        }
    }
}

/// java: MapData.func_28171_a([B)V
pub fn func_28171_a(self: *MapData, data: []const u8) MapDataBase.ReadError!void {
    if (data.len == 0) return error.IndexOutOfBounds;
    if (data[0] == 0) {
        if (data.len < 3) return error.IndexOutOfBounds;
        const column: usize = data[1];
        const start: usize = data[2];

        for (0..data.len - 3) |i| {
            const at = (i + start) * 128 + column;
            if (at >= self.colors.len) return error.IndexOutOfBounds;
            self.colors[at] = @bitCast(data[i + 3]);
        }

        self.base.markDirty();
    } else if (data[0] == 1) {
        self.coords.clearRetainingCapacity();

        for (0..(data.len - 1) / 3) |i| {
            const head: i8 = @bitCast(data[i * 3 + 1]);
            const icon: i8 = @rem(head, 16);
            const x: i8 = @bitCast(data[i * 3 + 2]);
            const z: i8 = @bitCast(data[i * 3 + 3]);
            const rotation: i8 = @divTrunc(head, 16);
            try self.coords.append(self.gpa, .init(self, icon, x, z, rotation));
        }
    }
}

// The caller frees the bytes.
/// java: MapData.func_28154_a(LItemStack;LWorld;LEntityPlayer;)[B
pub fn func_28154_a(self: *MapData, stack: *ItemStack, _: *World, player: *EntityPlayer) ?[]u8 {
    const info = self.by_player.get(player.base.base.entity_id) orelse return null;
    return info.func_28118_a(self.gpa, stack) catch @panic("OutOfMemory");
}
