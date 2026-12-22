const java = @import("java");

const Block = @import("../block/Block.zig");

const ChunkBlockMap = @This();

var block_map: [256]i8 = @splat(0);

/// java: ChunkBlockMap.<init>()V
pub fn init() ChunkBlockMap {
    return .{};
}

/// java: ChunkBlockMap.func_26002_a([B)V
pub fn removeUnknownBlocks(blocks: []i8) void {
    // Java runs <clinit> on first use; the block instances never change after Block.<clinit>.
    clinit();
    var i: usize = 0;
    while (i < blocks.len) : (i += 1) {
        blocks[i] = block_map[@intCast(@as(i32, blocks[i]) & 255)];
    }
}

/// java: ChunkBlockMap.<clinit>()V
pub fn clinit() void {
    var i: i32 = 0;
    while (i < 256) : (i += 1) {
        var id = java.int.i2b(i);
        if (id != 0 and Block.blocksList[@intCast(@as(i32, id) & 255)] == null) {
            id = 0;
        }

        block_map[@intCast(i)] = id;
    }
}
