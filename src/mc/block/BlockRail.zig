const World = @import("../world/World.zig");
const Block = @import("Block.zig");

const BlockRail = @This();

pub const Base = Block;

// TODO(port: RailLogic)
base: Block,

// TODO(port: RailLogic)
pub fn isRailBlockAt(_: *World, _: i32, _: i32, _: i32) bool {
    @panic("TODO(port: RailLogic)");
}

// TODO(port: RailLogic)
pub fn isPoweredBlockRail(_: *BlockRail) bool {
    @panic("TODO(port: RailLogic)");
}
