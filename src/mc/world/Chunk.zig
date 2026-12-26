const std = @import("std");

const java = @import("java");
const int = java.int;
const oop = java.oop;

const Block = @import("../block/Block.zig");
const BlockContainer = @import("../block/BlockContainer.zig");
const TileEntity = @import("../block/TileEntity.zig");
const Entity = @import("../entity/Entity.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const ChunkPosition = @import("../util/ChunkPosition.zig");
const EnumSkyBlock = @import("../util/EnumSkyBlock.zig").EnumSkyBlock;
const MathHelper = @import("../util/MathHelper.zig");
const NibbleArray = @import("../util/NibbleArray.zig");
const ChunkBlockMap = @import("ChunkBlockMap.zig");
const EmptyChunk = @import("EmptyChunk.zig");
const World = @import("World.zig");

const Chunk = @This();

pub const Kind = enum {
    chunk,
    empty_chunk,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .chunk => Chunk,
            .empty_chunk => EmptyChunk,
        };
    }
};

const TileEntityMap = java.HashMap(ChunkPosition, *TileEntity, ChunkPosition);

pub var is_lit: bool = false;

kind: Kind = .chunk,
// Stands in for the garbage collector.
gpa: std.mem.Allocator,
blocks: []i8 = &.{},
is_chunk_loaded: bool = false,
world_obj: *World,
data: NibbleArray = .{ .data = &.{} },
skylight_map: NibbleArray = .{ .data = &.{} },
blocklight_map: NibbleArray = .{ .data = &.{} },
height_map: []i8,
lowest_block_height: i32 = 0,
x_position: i32,
z_position: i32,
chunk_tile_entity_map: TileEntityMap = .empty,
entities: [8]std.ArrayList(*Entity) = @splat(.empty),
is_terrain_populated: bool = false,
is_modified: bool = false,
never_save: bool = false,
has_entities: bool = false,
last_save_time: i64 = 0,

/// java: Chunk.<init>(LWorld;II)V
pub fn init(gpa: std.mem.Allocator, world: *World, x: i32, z: i32) !*Chunk {
    const self = try gpa.create(Chunk);
    errdefer gpa.destroy(self);
    self.* = try initValue(gpa, world, x, z);
    return self;
}

// The constructor body, for a subclass that embeds the chunk.
pub fn initValue(gpa: std.mem.Allocator, world: *World, x: i32, z: i32) !Chunk {
    const height_map = try gpa.alloc(i8, 256);
    @memset(height_map, 0);
    return .{ .gpa = gpa, .world_obj = world, .x_position = x, .z_position = z, .height_map = height_map };
}

// The chunk takes over `blocks`, which must come from `gpa`; on error the caller still owns it.
/// java: Chunk.<init>(LWorld;[BII)V
pub fn initBlocks(gpa: std.mem.Allocator, world: *World, blocks: []i8, x: i32, z: i32) !*Chunk {
    const self = try gpa.create(Chunk);
    errdefer gpa.destroy(self);
    self.* = try initBlocksValue(gpa, world, blocks, x, z);
    return self;
}

pub fn initBlocksValue(gpa: std.mem.Allocator, world: *World, blocks: []i8, x: i32, z: i32) !Chunk {
    var self = try initValue(gpa, world, x, z);
    errdefer self.release();
    const length: i32 = @intCast(blocks.len);
    self.data = try .init(gpa, length);
    self.skylight_map = try .init(gpa, length);
    self.blocklight_map = try .init(gpa, length);
    self.blocks = blocks;
    return self;
}

// Entities and tile entities belong to the world.
pub fn deinit(self: *Chunk) void {
    const gpa = self.gpa;
    self.release();
    switch (self.kind) {
        inline else => |k| gpa.destroy(oop.cast(k.Type(), self)),
    }
}

fn release(self: *Chunk) void {
    const gpa = self.gpa;
    for (&self.entities) |*list| list.deinit(gpa);
    self.chunk_tile_entity_map.deinit(gpa);
    gpa.free(self.blocks);
    self.data.deinit(gpa);
    self.skylight_map.deinit(gpa);
    self.blocklight_map.deinit(gpa);
    gpa.free(self.height_map);
}

fn blockIndex(x: i32, y: i32, z: i32) usize {
    return @intCast(int.ishl(x, 11) | int.ishl(z, 7) | y);
}

fn columnIndex(x: i32, z: i32) usize {
    return @intCast(int.ishl(z, 4) | x);
}

fn heightAt(self: *const Chunk, x: i32, z: i32) i32 {
    return @as(i32, self.height_map[columnIndex(x, z)]) & 255;
}

fn opacityAt(self: *const Chunk, index: usize) i32 {
    return Block.lightOpacity[@as(u8, @bitCast(self.blocks[index]))];
}

/// java: Chunk.isAtLocation(II)Z
pub fn isAtLocation(self: *Chunk, x: i32, z: i32) bool {
    return x == self.x_position and z == self.z_position;
}

/// java: Chunk.getHeightValue(II)I
pub fn getHeightValue(self: *Chunk, x: i32, z: i32) i32 {
    return self.heightAt(x, z);
}

/// java: Chunk.func_1014_a()V
/// java: Chunk.func_348_a()V
pub fn func_1014_a(_: *Chunk) void {}

/// java: Chunk.generateHeightMap()V
pub fn generateHeightMap(self: *Chunk) void {
    var lowest: i32 = 127;

    var x: i32 = 0;
    while (x < 16) : (x += 1) {
        var z: i32 = 0;
        while (z < 16) : (z += 1) {
            var y: i32 = 127;
            const base = blockIndex(x, 0, z);
            while (y > 0 and self.opacityAt(base + @as(usize, @intCast(y - 1))) == 0) y -= 1;

            self.height_map[columnIndex(x, z)] = int.i2b(y);
            if (y < lowest) lowest = y;
        }
    }

    self.lowest_block_height = lowest;
    self.is_modified = true;
}

/// java: Chunk.func_1024_c()V
pub fn generateSkylightMap(self: *Chunk) void {
    var lowest: i32 = 127;

    var x: i32 = 0;
    while (x < 16) : (x += 1) {
        var z: i32 = 0;
        while (z < 16) : (z += 1) {
            var y: i32 = 127;
            const base = blockIndex(x, 0, z);
            while (y > 0 and self.opacityAt(base + @as(usize, @intCast(y - 1))) == 0) y -= 1;

            self.height_map[columnIndex(x, z)] = int.i2b(y);
            if (y < lowest) lowest = y;

            if (!self.world_obj.worldProvider().has_no_sky) {
                var light: i32 = 15;
                var depth: i32 = 127;
                while (true) {
                    light -%= self.opacityAt(base + @as(usize, @intCast(depth)));
                    if (light > 0) self.skylight_map.setNibble(x, depth, z, light);
                    depth -= 1;
                    if (!(depth > 0 and light > 0)) break;
                }
            }
        }
    }

    self.lowest_block_height = lowest;

    x = 0;
    while (x < 16) : (x += 1) {
        var z: i32 = 0;
        while (z < 16) : (z += 1) {
            self.propagateSkylightOcclusion(x, z);
        }
    }

    self.is_modified = true;
}

/// java: Chunk.func_4143_d()V
/// java: Chunk.func_4053_c()V
pub fn func_4143_d(_: *Chunk) void {}

/// java: Chunk.func_996_c(II)V
fn propagateSkylightOcclusion(self: *Chunk, x: i32, z: i32) void {
    const height = oop.virtual(Chunk, "getHeightValue", self, .{ x, z });
    const world_x = self.x_position *% 16 +% x;
    const world_z = self.z_position *% 16 +% z;
    self.checkSkylightNeighbor(world_x -% 1, world_z, height);
    self.checkSkylightNeighbor(world_x +% 1, world_z, height);
    self.checkSkylightNeighbor(world_x, world_z -% 1, height);
    self.checkSkylightNeighbor(world_x, world_z +% 1, height);
}

/// java: Chunk.func_1020_f(III)V
fn checkSkylightNeighbor(self: *Chunk, x: i32, z: i32, height: i32) void {
    const neighbor = self.world_obj.getHeightValue(x, z);
    if (neighbor > height) {
        self.world_obj.scheduleLightingUpdate(.sky, x, height, z, x, neighbor, z);
        self.is_modified = true;
    } else if (neighbor < height) {
        self.world_obj.scheduleLightingUpdate(.sky, x, neighbor, z, x, height, z);
        self.is_modified = true;
    }
}

/// java: Chunk.func_1003_g(III)V
fn relightBlock(self: *Chunk, x: i32, y: i32, z: i32) void {
    const old = self.heightAt(x, z);
    var height = old;
    if (y > old) height = y;

    const base = blockIndex(x, 0, z);
    while (height > 0 and self.opacityAt(base + @as(usize, @intCast(height - 1))) == 0) height -= 1;

    if (height != old) {
        // b1.7.3 passes chunk-local coordinates here.
        self.world_obj.markBlocksDirtyVertical(x, z, height, old);
        self.height_map[columnIndex(x, z)] = int.i2b(height);
        if (height < self.lowest_block_height) {
            self.lowest_block_height = height;
        } else {
            var lowest: i32 = 127;
            var i: i32 = 0;
            while (i < 16) : (i += 1) {
                var k: i32 = 0;
                while (k < 16) : (k += 1) {
                    if (self.heightAt(i, k) < lowest) lowest = self.heightAt(i, k);
                }
            }
            self.lowest_block_height = lowest;
        }

        const world_x = self.x_position *% 16 +% x;
        const world_z = self.z_position *% 16 +% z;
        if (height < old) {
            var i = height;
            while (i < old) : (i += 1) self.skylight_map.setNibble(x, i, z, 15);
        } else {
            self.world_obj.scheduleLightingUpdate(.sky, world_x, old, world_z, world_x, height, world_z);
            var i = old;
            while (i < height) : (i += 1) self.skylight_map.setNibble(x, i, z, 0);
        }

        var light: i32 = 15;
        const top = height;
        while (height > 0 and light > 0) : (self.skylight_map.setNibble(x, height, z, light)) {
            height -= 1;
            var opacity = Block.lightOpacity[@intCast(oop.virtual(Chunk, "getBlockID", self, .{ x, height, z }))];
            if (opacity == 0) opacity = 1;

            light -%= opacity;
            if (light < 0) light = 0;
        }

        while (height > 0 and Block.lightOpacity[@intCast(oop.virtual(Chunk, "getBlockID", self, .{ x, height - 1, z }))] == 0) height -= 1;

        if (height != top) {
            self.world_obj.scheduleLightingUpdate(.sky, world_x -% 1, height, world_z -% 1, world_x +% 1, top, world_z +% 1);
        }

        self.is_modified = true;
    }
}

/// java: Chunk.getBlockID(III)I
pub fn getBlockID(self: *Chunk, x: i32, y: i32, z: i32) i32 {
    return @as(i32, self.blocks[blockIndex(x, y, z)]) & 255;
}

/// java: Chunk.setBlockIDWithMetadata(IIIII)Z
pub fn setBlockIDWithMetadata(self: *Chunk, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
    const byte = int.i2b(id);
    const height = self.heightAt(x, z);
    const old = @as(i32, self.blocks[blockIndex(x, y, z)]) & 255;
    if (old == id and self.data.getNibble(x, y, z) == meta) return false;

    const world_x = self.x_position *% 16 +% x;
    const world_z = self.z_position *% 16 +% z;
    self.blocks[blockIndex(x, y, z)] = int.i2b(@as(i32, byte) & 255);
    if (old != 0 and !self.world_obj.isMultiplayerWorld()) {
        oop.virtual(Block, "onBlockRemoval", Block.blocksList[@intCast(old)].?, .{ self.world_obj, world_x, y, world_z });
    }

    self.data.setNibble(x, y, z, meta);
    if (!self.world_obj.worldProvider().has_no_sky) {
        if (Block.lightOpacity[@intCast(@as(i32, byte) & 255)] != 0) {
            if (y >= height) self.relightBlock(x, y + 1, z);
        } else if (y == height - 1) {
            self.relightBlock(x, y, z);
        }

        self.world_obj.scheduleLightingUpdate(.sky, world_x, y, world_z, world_x, y, world_z);
    }

    self.world_obj.scheduleLightingUpdate(.block, world_x, y, world_z, world_x, y, world_z);
    self.propagateSkylightOcclusion(x, z);
    self.data.setNibble(x, y, z, meta);
    if (id != 0) {
        oop.virtual(Block, "onBlockAdded", Block.blocksList[@intCast(id)].?, .{ self.world_obj, world_x, y, world_z });
    }

    self.is_modified = true;
    return true;
}

/// java: Chunk.setBlockID(IIII)Z
pub fn setBlockID(self: *Chunk, x: i32, y: i32, z: i32, id: i32) bool {
    const byte = int.i2b(id);
    const height = self.heightAt(x, z);
    const old = @as(i32, self.blocks[blockIndex(x, y, z)]) & 255;
    if (old == id) return false;

    const world_x = self.x_position *% 16 +% x;
    const world_z = self.z_position *% 16 +% z;
    self.blocks[blockIndex(x, y, z)] = int.i2b(@as(i32, byte) & 255);
    if (old != 0) {
        oop.virtual(Block, "onBlockRemoval", Block.blocksList[@intCast(old)].?, .{ self.world_obj, world_x, y, world_z });
    }

    self.data.setNibble(x, y, z, 0);
    if (Block.lightOpacity[@intCast(@as(i32, byte) & 255)] != 0) {
        if (y >= height) self.relightBlock(x, y + 1, z);
    } else if (y == height - 1) {
        self.relightBlock(x, y, z);
    }

    self.world_obj.scheduleLightingUpdate(.sky, world_x, y, world_z, world_x, y, world_z);
    self.world_obj.scheduleLightingUpdate(.block, world_x, y, world_z, world_x, y, world_z);
    self.propagateSkylightOcclusion(x, z);
    if (id != 0 and !self.world_obj.isMultiplayerWorld()) {
        oop.virtual(Block, "onBlockAdded", Block.blocksList[@intCast(id)].?, .{ self.world_obj, world_x, y, world_z });
    }

    self.is_modified = true;
    return true;
}

/// java: Chunk.getBlockMetadata(III)I
pub fn getBlockMetadata(self: *Chunk, x: i32, y: i32, z: i32) i32 {
    return self.data.getNibble(x, y, z);
}

/// java: Chunk.setBlockMetadata(IIII)V
pub fn setBlockMetadata(self: *Chunk, x: i32, y: i32, z: i32, meta: i32) void {
    self.is_modified = true;
    self.data.setNibble(x, y, z, meta);
}

/// java: Chunk.getSavedLightValue(LEnumSkyBlock;III)I
pub fn getSavedLightValue(self: *Chunk, kind: EnumSkyBlock, x: i32, y: i32, z: i32) i32 {
    return switch (kind) {
        .sky => self.skylight_map.getNibble(x, y, z),
        .block => self.blocklight_map.getNibble(x, y, z),
    };
}

/// java: Chunk.setLightValue(LEnumSkyBlock;IIII)V
pub fn setLightValue(self: *Chunk, kind: EnumSkyBlock, x: i32, y: i32, z: i32, value: i32) void {
    self.is_modified = true;
    switch (kind) {
        .sky => self.skylight_map.setNibble(x, y, z, value),
        .block => self.blocklight_map.setNibble(x, y, z, value),
    }
}

/// java: Chunk.getBlockLightValue(IIII)I
pub fn getBlockLightValue(self: *Chunk, x: i32, y: i32, z: i32, subtracted: i32) i32 {
    var light = self.skylight_map.getNibble(x, y, z);
    if (light > 0) is_lit = true;

    light -%= subtracted;
    const block_light = self.blocklight_map.getNibble(x, y, z);
    if (block_light > light) light = block_light;

    return light;
}

/// java: Chunk.addEntity(LEntity;)V
pub fn addEntity(self: *Chunk, entity: *Entity) std.mem.Allocator.Error!void {
    self.has_entities = true;
    const x = MathHelper.floorDouble(entity.pos_x / 16.0);
    const z = MathHelper.floorDouble(entity.pos_z / 16.0);
    if (x != self.x_position or z != self.z_position) {
        // Java's default toString (hashCode is the id), and then a stack dump.
        const class = switch (entity.kind) {
            inline else => |k| comptime name: {
                const path = @typeName(k.Type());
                break :name path[if (std.mem.findScalarLast(u8, path, '.')) |dot| dot + 1 else 0..];
            },
        };
        std.log.scoped(.stdout).info("Wrong location! net.minecraft.src.{s}@{x}", .{ class, @as(u32, @bitCast(entity.entity_id)) });
    }

    var y = MathHelper.floorDouble(entity.pos_y / 16.0);
    if (y < 0) y = 0;
    if (y >= self.entities.len) y = self.entities.len - 1;

    entity.added_to_chunk = true;
    entity.chunk_coord_x = self.x_position;
    entity.chunk_coord_y = y;
    entity.chunk_coord_z = self.z_position;
    try self.entities[@intCast(y)].append(self.gpa, entity);
}

/// java: Chunk.removeEntity(LEntity;)V
pub fn removeEntity(self: *Chunk, entity: *Entity) void {
    oop.virtual(Chunk, "removeEntityAtIndex", self, .{ entity, entity.chunk_coord_y });
}

/// java: Chunk.removeEntityAtIndex(LEntity;I)V
pub fn removeEntityAtIndex(self: *Chunk, entity: *Entity, index: i32) void {
    var i = index;
    if (i < 0) i = 0;
    if (i >= self.entities.len) i = self.entities.len - 1;

    // ArrayList.remove(Object): the first element equal to it, and Entity.equals compares ids.
    const list = &self.entities[@intCast(i)];
    for (list.items, 0..) |other, at| {
        if (other.entity_id == entity.entity_id) {
            _ = list.orderedRemove(at);
            break;
        }
    }
}

/// java: Chunk.canBlockSeeTheSky(III)Z
pub fn canBlockSeeTheSky(self: *Chunk, x: i32, y: i32, z: i32) bool {
    return y >= self.heightAt(x, z);
}

/// java: Chunk.getChunkBlockTileEntity(III)LTileEntity;
pub fn getChunkBlockTileEntity(self: *Chunk, x: i32, y: i32, z: i32) ?*TileEntity {
    const position: ChunkPosition = .init(x, y, z);
    var tile = self.chunk_tile_entity_map.get(position);
    if (tile == null) {
        const id = oop.virtual(Chunk, "getBlockID", self, .{ x, y, z });
        if (!Block.isBlockContainer[@intCast(id)]) return null;

        const container = oop.cast(BlockContainer, Block.blocksList[@intCast(id)].?);
        oop.virtual(BlockContainer, "onBlockAdded", container, .{ self.world_obj, self.x_position *% 16 +% x, y, self.z_position *% 16 +% z });
        tile = self.chunk_tile_entity_map.get(position);
    }

    if (tile != null and tile.?.func_31006_g()) {
        _ = self.chunk_tile_entity_map.remove(self.gpa, position);
        return null;
    }
    return tile;
}

/// java: Chunk.addTileEntity(LTileEntity;)V
pub fn addTileEntity(self: *Chunk, tile: *TileEntity) std.mem.Allocator.Error!void {
    const x = tile.x_coord -% self.x_position *% 16;
    const y = tile.y_coord;
    const z = tile.z_coord -% self.z_position *% 16;
    try oop.virtual(Chunk, "setChunkBlockTileEntity", self, .{ x, y, z, tile });
    if (self.is_chunk_loaded) self.world_obj.addLoadedTileEntity(tile);
}

/// java: Chunk.setChunkBlockTileEntity(IIILTileEntity;)V
pub fn setChunkBlockTileEntity(self: *Chunk, x: i32, y: i32, z: i32, tile: *TileEntity) std.mem.Allocator.Error!void {
    const position: ChunkPosition = .init(x, y, z);
    tile.world_obj = self.world_obj;
    tile.x_coord = self.x_position *% 16 +% x;
    tile.y_coord = y;
    tile.z_coord = self.z_position *% 16 +% z;
    if (oop.virtual(Chunk, "getBlockID", self, .{ x, y, z }) != 0 and
        oop.instanceOf(BlockContainer, Block.blocksList[@intCast(oop.virtual(Chunk, "getBlockID", self, .{ x, y, z }))].?))
    {
        tile.func_31004_j();
        _ = try self.chunk_tile_entity_map.put(self.gpa, position, tile);
    } else {
        std.log.scoped(.stdout).info("Attempted to place a tile entity where there was no entity tile!", .{});
    }
}

/// java: Chunk.removeChunkBlockTileEntity(III)V
pub fn removeChunkBlockTileEntity(self: *Chunk, x: i32, y: i32, z: i32) void {
    const position: ChunkPosition = .init(x, y, z);
    if (self.is_chunk_loaded) {
        if (self.chunk_tile_entity_map.remove(self.gpa, position)) |tile| tile.func_31005_i();
    }
}

/// java: Chunk.onChunkLoad()V
pub fn onChunkLoad(self: *Chunk) std.mem.Allocator.Error!void {
    self.is_chunk_loaded = true;
    const values = try self.gpa.alloc(*TileEntity, self.chunk_tile_entity_map.count());
    defer self.gpa.free(values);
    var it = self.chunk_tile_entity_map.iterator();
    for (values) |*value| value.* = it.next().?.value;
    self.world_obj.func_31054_a(values);

    for (&self.entities) |*list| self.world_obj.func_636_a(list.items);
}

/// java: Chunk.onChunkUnload()V
pub fn onChunkUnload(self: *Chunk) void {
    self.is_chunk_loaded = false;
    var it = self.chunk_tile_entity_map.iterator();
    while (it.next()) |node| node.value.func_31005_i();

    for (&self.entities) |*list| self.world_obj.func_632_b(list.items);
}

/// java: Chunk.setChunkModified()V
pub fn setChunkModified(self: *Chunk) void {
    self.is_modified = true;
}

/// java: Chunk.getEntitiesWithinAABBForEntity(LEntity;LAxisAlignedBB;Ljava/util/List;)V
pub fn getEntitiesWithinAABBForEntity(self: *Chunk, gpa: std.mem.Allocator, entity: ?*Entity, box: *const AxisAlignedBB, out: *std.ArrayList(*Entity)) std.mem.Allocator.Error!void {
    var low = MathHelper.floorDouble((box.min_y - 2.0) / 16.0);
    var high = MathHelper.floorDouble((box.max_y + 2.0) / 16.0);
    if (low < 0) low = 0;
    if (high >= self.entities.len) high = self.entities.len - 1;

    var i = low;
    while (i <= high) : (i += 1) {
        for (self.entities[@intCast(i)].items) |other| {
            if (other != entity and other.bounding_box.intersectsWith(box)) try out.append(gpa, other);
        }
    }
}

/// java: Chunk.getEntitiesOfTypeWithinAAAB(Ljava/lang/Class;LAxisAlignedBB;Ljava/util/List;)V
pub fn getEntitiesOfTypeWithinAAAB(self: *Chunk, comptime T: type, gpa: std.mem.Allocator, box: *const AxisAlignedBB, out: *std.ArrayList(*Entity)) std.mem.Allocator.Error!void {
    var low = MathHelper.floorDouble((box.min_y - 2.0) / 16.0);
    var high = MathHelper.floorDouble((box.max_y + 2.0) / 16.0);
    if (low < 0) low = 0;
    if (high >= self.entities.len) high = self.entities.len - 1;

    var i = low;
    while (i <= high) : (i += 1) {
        for (self.entities[@intCast(i)].items) |other| {
            if (oop.instanceOf(T, other) and other.bounding_box.intersectsWith(box)) try out.append(gpa, other);
        }
    }
}

/// java: Chunk.needsSaving(Z)Z
pub fn needsSaving(self: *Chunk, all: bool) bool {
    if (self.never_save) return false;

    if (all) {
        if (self.has_entities and self.world_obj.getWorldTime() != self.last_save_time) return true;
    } else if (self.has_entities and self.world_obj.getWorldTime() >= self.last_save_time +% 600) {
        return true;
    }

    return self.is_modified;
}

fn copy(dest: []i8, dest_at: i32, src: []const i8, src_at: i32, length: i32) void {
    const n: usize = @intCast(length);
    @memcpy(dest[@intCast(dest_at)..][0..n], src[@intCast(src_at)..][0..n]);
}

/// java: Chunk.getChunkData([BIIIIIII)I (server only)
pub fn getChunkData(self: *Chunk, out: []i8, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32, offset_in: i32) i32 {
    var offset = offset_in;
    const x_size = x1 -% x0;
    const y_size = y1 -% y0;
    const z_size = z1 -% z0;
    const nibbles = [_][]const i8{ self.data.data, self.blocklight_map.data, self.skylight_map.data };
    if (x_size *% y_size *% z_size == @as(i32, @intCast(self.blocks.len))) {
        copy(out, offset, self.blocks, 0, @intCast(self.blocks.len));
        offset +%= @intCast(self.blocks.len);
        for (nibbles) |source| {
            copy(out, offset, source, 0, @intCast(source.len));
            offset +%= @intCast(source.len);
        }
        return offset;
    }

    var x = x0;
    while (x < x1) : (x += 1) {
        var z = z0;
        while (z < z1) : (z += 1) {
            const at = int.ishl(x, 11) | int.ishl(z, 7) | y0;
            const length = y1 -% y0;
            copy(out, offset, self.blocks, at, length);
            offset +%= length;
        }
    }

    for (nibbles) |source| {
        x = x0;
        while (x < x1) : (x += 1) {
            var z = z0;
            while (z < z1) : (z += 1) {
                const at = int.ishr(int.ishl(x, 11) | int.ishl(z, 7) | y0, 1);
                const length = int.idiv(y1 -% y0, 2);
                copy(out, offset, source, at, length);
                offset +%= length;
            }
        }
    }

    return offset;
}

/// java: Chunk.setChunkData([BIIIIIII)I (client only)
pub fn setChunkData(self: *Chunk, src: []const i8, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32, offset_in: i32) i32 {
    var offset = offset_in;
    var x = x0;
    while (x < x1) : (x += 1) {
        var z = z0;
        while (z < z1) : (z += 1) {
            const at = int.ishl(x, 11) | int.ishl(z, 7) | y0;
            const length = y1 -% y0;
            copy(self.blocks, at, src, offset, length);
            offset +%= length;
        }
    }

    oop.virtual(Chunk, "generateHeightMap", self, .{});

    for ([_][]i8{ self.data.data, self.blocklight_map.data, self.skylight_map.data }) |dest| {
        x = x0;
        while (x < x1) : (x += 1) {
            var z = z0;
            while (z < z1) : (z += 1) {
                const at = int.ishr(int.ishl(x, 11) | int.ishl(z, 7) | y0, 1);
                const length = int.idiv(y1 -% y0, 2);
                copy(dest, at, src, offset, length);
                offset +%= length;
            }
        }
    }

    return offset;
}

/// java: Chunk.func_997_a(J)Ljava/util/Random;
pub fn getRandomWithSeed(self: *Chunk, seed: i64) java.Random {
    const x = self.x_position;
    const z = self.z_position;
    const sum = self.world_obj.getRandomSeed() +%
        @as(i64, x *% x *% 4987142) +%
        @as(i64, x *% 5947611) +%
        @as(i64, z *% z) *% 4392871 +%
        @as(i64, z *% 389711);
    return .init(sum ^ seed);
}

/// java: Chunk.func_21167_h()Z
pub fn isEmpty(_: *Chunk) bool {
    return false;
}

/// java: Chunk.func_25124_i()V
pub fn removeUnknownBlocks(self: *Chunk) void {
    ChunkBlockMap.removeUnknownBlocks(self.blocks);
}
