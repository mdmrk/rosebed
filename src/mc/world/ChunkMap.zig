const std = @import("std");

const java = @import("java");

const Chunk = @import("Chunk.zig");

pub fn ChunkMap(comptime K: type, comptime Context: type) type {
    return struct {
        const Self = @This();
        const Map = java.HashMap(K, *Chunk, Context);
        const Recent = struct { key: K, chunk: ?*Chunk };

        const side = 32;

        map: Map = .empty,
        recent: [side * side]?Recent = @splat(null),

        pub const empty: Self = .{};

        pub fn deinit(self: *Self, gpa: std.mem.Allocator) void {
            self.map.deinit(gpa);
        }

        inline fn slot(self: *Self, key: K) *?Recent {
            const bits: u32 = @bitCast(Context.hashCode(key));
            return &self.recent[(bits >> 16) % side * side + bits % side];
        }

        pub inline fn get(self: *Self, key: K) ?*Chunk {
            const at = self.slot(key);
            if (at.*) |recent| if (Context.equals(recent.key, key)) return recent.chunk;
            return self.find(key, at);
        }

        noinline fn find(self: *Self, key: K, at: *?Recent) ?*Chunk {
            const chunk = self.map.get(key);
            at.* = .{ .key = key, .chunk = chunk };
            return chunk;
        }

        pub inline fn containsKey(self: *Self, key: K) bool {
            return self.get(key) != null;
        }

        pub fn put(self: *Self, gpa: std.mem.Allocator, key: K, chunk: *Chunk) !?*Chunk {
            self.slot(key).* = null;
            return self.map.put(gpa, key, chunk);
        }

        pub fn remove(self: *Self, gpa: std.mem.Allocator, key: K) ?*Chunk {
            self.slot(key).* = null;
            return self.map.remove(gpa, key);
        }

        pub fn count(self: *const Self) usize {
            return self.map.count();
        }

        pub fn iterator(self: *Self) Map.Iterator {
            return self.map.iterator();
        }
    };
}

test "it answers as the plain map does, with keys that share a slot and chunks that come and go" {
    const chunkXZ2Int = @import("../util/ChunkCoordIntPair.zig").chunkXZ2Int;
    const gpa = std.testing.allocator;
    var map: ChunkMap(i32, java.IntegerContext) = .empty;
    defer map.deinit(gpa);
    var plain: java.HashMap(i32, *Chunk, java.IntegerContext) = .empty;
    defer plain.deinit(gpa);
    var chunks: [8]Chunk = undefined;
    var prng: std.Random.DefaultPrng = .init(1);
    const random = prng.random();
    for (0..200000) |_| {
        const key = chunkXZ2Int(random.intRangeAtMost(i32, -40, 40), random.intRangeAtMost(i32, -3, 3) * 32);
        switch (random.uintLessThan(u8, 6)) {
            0 => {
                const chunk = &chunks[random.uintLessThan(usize, chunks.len)];
                try std.testing.expectEqual(try plain.put(gpa, key, chunk), try map.put(gpa, key, chunk));
            },
            1 => try std.testing.expectEqual(plain.remove(gpa, key), map.remove(gpa, key)),
            2 => try std.testing.expectEqual(plain.containsKey(key), map.containsKey(key)),
            else => try std.testing.expectEqual(plain.get(key), map.get(key)),
        }
        try std.testing.expectEqual(plain.count(), map.count());
    }
}
