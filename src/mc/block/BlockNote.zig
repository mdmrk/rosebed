const java = @import("java");
const oop = java.oop;

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const BlockContainer = @import("BlockContainer.zig");
const Material = @import("Material.zig");

const BlockNote = @This();

pub const Base = BlockContainer;

base: BlockContainer,

// TODO(port: TileEntityNote) minimal stand-in until the tile entity is ported
pub const TileEntityNote = struct {
    previous_redstone_state: bool = false,

    pub fn triggerNote(_: *TileEntityNote, _: *World, _: i32, _: i32, _: i32) void {}

    pub fn changePitch(_: *TileEntityNote) void {}
};

// TODO(port: TileEntityNote) stand-in used for the tile entity at a position
var placeholder_note: TileEntityNote = .{};

// TODO(port: TileEntityNote) java casts the block's tile entity to TileEntityNote
fn noteTile(world: *World, x: i32, y: i32, z: i32) *TileEntityNote {
    _ = world.getBlockTileEntity(x, y, z);
    return &placeholder_note;
}

/// java: BlockNote.<init>(I)V
pub fn init(self: *BlockNote, kind: Block.Kind, id: i32) void {
    self.base.init(kind, id, Material.wood);
    self.base.base.block_index_in_texture = 74;
    Block.isBlockContainer[@intCast(id)] = true; // set by BlockContainer.<init>
}

/// java: BlockNote.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockNote, _: i32) i32 {
    return self.base.base.block_index_in_texture;
}

/// java: BlockNote.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockNote, world: *World, x: i32, y: i32, z: i32, neighbor_id: i32) void {
    _ = self;
    if (neighbor_id > 0) {
        const neighbor = Block.blocksList[@intCast(neighbor_id)].?;
        if (oop.virtual(Block, "canProvidePower", neighbor, .{})) {
            const powered = world.isBlockGettingPowered(x, y, z);
            const te = noteTile(world, x, y, z);
            if (te.previous_redstone_state != powered) {
                if (powered) {
                    te.triggerNote(world, x, y, z);
                }

                te.previous_redstone_state = powered;
            }
        }
    }
}

/// java: BlockNote.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(self: *BlockNote, world: *World, x: i32, y: i32, z: i32, _: *EntityPlayer) bool {
    _ = self;
    if (world.isMultiplayerWorld()) {
        return true;
    } else {
        const te = noteTile(world, x, y, z);
        te.changePitch();
        te.triggerNote(world, x, y, z);
        return true;
    }
}

/// java: BlockNote.onBlockClicked(LWorld;IIILEntityPlayer;)V
pub fn onBlockClicked(self: *BlockNote, world: *World, x: i32, y: i32, z: i32, _: *EntityPlayer) void {
    _ = self;
    if (!world.isMultiplayerWorld()) {
        const te = noteTile(world, x, y, z);
        te.triggerNote(world, x, y, z);
    }
}

/// java: BlockNote.getBlockEntity()LTileEntity;
pub fn getBlockEntity(_: *BlockNote) ?*BlockContainer.TileEntity {
    // TODO(port: TileEntityNote) java returns a fresh TileEntityNote
    return null;
}

/// java: BlockNote.playBlock(LWorld;IIIII)V
pub fn playBlock(_: *BlockNote, world: *World, x: i32, y: i32, z: i32, instrument: i32, note: i32) void {
    const pitch: f32 = @floatCast(java.Math.pow(@as(f64, 2.0), @as(f64, @floatFromInt(note - 12)) / 12.0));
    const sound: []const u8 = switch (instrument) {
        1 => "note.bd",
        2 => "note.snare",
        3 => "note.hat",
        4 => "note.bassattack",
        else => "note.harp",
    };
    world.playSoundEffect(
        @as(f64, @floatFromInt(x)) + 0.5,
        @as(f64, @floatFromInt(y)) + 0.5,
        @as(f64, @floatFromInt(z)) + 0.5,
        sound,
        3.0,
        pitch,
    );
    world.spawnParticle(
        "note",
        @as(f64, @floatFromInt(x)) + 0.5,
        @as(f64, @floatFromInt(y)) + 1.2,
        @as(f64, @floatFromInt(z)) + 0.5,
        @as(f64, @floatFromInt(note)) / 24.0,
        0.0,
        0.0,
    );
}
