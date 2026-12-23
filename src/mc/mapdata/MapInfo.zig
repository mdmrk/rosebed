const std = @import("std");

const int = @import("java").int;

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const ItemStack = @import("../item/ItemStack.zig");
const MapData = @import("MapData.zig");

const MapInfo = @This();

player: *EntityPlayer,
field_28119_b: [128]i32,
field_28124_c: [128]i32,
// The next column to send.
field_28122_e: i32 = 0,
// Calls left until the markers are sent again.
field_28121_f: i32 = 0,
// The markers last sent (server only).
last_markers: ?[]u8 = null,
map_data: *MapData,

/// java: MapInfo.<init>(LMapData;LEntityPlayer;)V
pub fn init(map_data: *MapData, player: *EntityPlayer) MapInfo {
    var self: MapInfo = .{ .map_data = map_data, .player = player, .field_28119_b = undefined, .field_28124_c = undefined };
    for (0..self.field_28119_b.len) |i| {
        self.field_28119_b[i] = 0;
        self.field_28124_c[i] = 127;
    }
    return self;
}

pub fn deinit(self: *MapInfo, gpa: std.mem.Allocator) void {
    if (self.last_markers) |bytes| gpa.free(bytes);
}

// The caller frees the bytes.
/// java: MapInfo.func_28118_a(LItemStack;)[B
pub fn func_28118_a(self: *MapInfo, gpa: std.mem.Allocator, _: *ItemStack) std.mem.Allocator.Error!?[]u8 {
    self.field_28121_f -%= 1;
    if (self.field_28121_f < 0) {
        self.field_28121_f = 4;
        const coords = self.map_data.coords.items;
        const markers = try gpa.alloc(u8, coords.len * 3 + 1);
        defer gpa.free(markers);
        markers[0] = 1;

        for (coords, 0..) |coord, i| {
            const head = @as(i32, coord.field_28217_a) +% (@as(i32, coord.field_28219_d) & 15) *% 16;
            markers[i * 3 + 1] = @bitCast(int.i2b(head));
            markers[i * 3 + 2] = @bitCast(coord.field_28216_b);
            markers[i * 3 + 3] = @bitCast(coord.field_28220_c);
        }

        var same = true;
        if (self.last_markers != null and self.last_markers.?.len == markers.len) {
            for (markers, self.last_markers.?) |a, b| {
                if (a != b) {
                    same = false;
                    break;
                }
            }
        } else {
            same = false;
        }

        if (!same) {
            const kept = try gpa.dupe(u8, markers);
            if (self.last_markers) |old| gpa.free(old);
            self.last_markers = kept;
            return try gpa.dupe(u8, markers);
        }
    }

    for (0..10) |_| {
        const column: usize = @intCast(int.irem(self.field_28122_e *% 11, 128));
        self.field_28122_e +%= 1;
        if (self.field_28119_b[column] >= 0) {
            const length = self.field_28124_c[column] -% self.field_28119_b[column] +% 1;
            const start = self.field_28119_b[column];
            const bytes = try gpa.alloc(u8, @intCast(length +% 3));
            bytes[0] = 0;
            bytes[1] = @intCast(column);
            bytes[2] = @bitCast(int.i2b(start));

            for (0..bytes.len - 3) |i| {
                const row: usize = @intCast(@as(i32, @intCast(i)) +% start);
                bytes[i + 3] = @bitCast(self.map_data.colors[row * 128 + column]);
            }

            self.field_28124_c[column] = -1;
            self.field_28119_b[column] = -1;
            return bytes;
        }
    }

    return null;
}
