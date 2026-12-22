const std = @import("std");

const oop = @import("java").oop;

const Block = @import("../block/Block.zig");
const MapColor = @import("../block/MapColor.zig");
const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Packet = @import("../net/Packet.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemMapBase = @import("ItemMapBase.zig");
const ItemStack = @import("ItemStack.zig");

const ItemMap = @This();

pub const Base = Item;

base: ItemMapBase,

/// java: ItemMap.<init>(I)V
pub fn init(self: *ItemMap, id: i32) void {
    self.base.init(id);
    _ = self.base.base.setMaxStackSize(1);
}

/// java: ItemMap.func_28013_a(SLWorld;)LMapData;
pub fn func_28013_a(id: i16, world: *World) ?*MapData {
    var buf: [64]u8 = undefined;
    _ = std.fmt.bufPrint(&buf, "map_{d}", .{id}) catch unreachable;
    var data = loadItemData(world, @as(i32, id));
    if (data == null) {
        const unique = getUniqueDataId(world, "map");
        var name: [64]u8 = undefined;
        _ = std.fmt.bufPrint(&name, "map_{d}", .{unique}) catch unreachable;
        data = newMapData(world, unique);
        setItemData(world, name[0..], data.?);
    }

    return data;
}

/// java: ItemMap.func_28012_a(LItemStack;LWorld;)LMapData;
pub fn func_28012_a(self: *ItemMap, stack: *ItemStack, world: *World) ?*MapData {
    _ = self;
    var buf: [64]u8 = undefined;
    _ = std.fmt.bufPrint(&buf, "map_{d}", .{stack.item_damage}) catch unreachable;
    var data = loadItemData(world, stack.item_damage);
    if (data) |found| return found;

    stack.setItemDamage(getUniqueDataId(world, "map"));
    var name: [64]u8 = undefined;
    _ = std.fmt.bufPrint(&name, "map_{d}", .{stack.item_damage}) catch unreachable;
    data = newMapData(world, stack.item_damage);
    data.?.spawn_x = worldInfoSpawnX(world);
    data.?.spawn_z = worldInfoSpawnZ(world);
    data.?.scale = 3;
    data.?.world_type = @truncate(worldProviderWorldType(world));
    markDirty(data.?);
    setItemData(world, name[0..], data.?);
    return data;
}

/// java: ItemMap.func_28011_a(LWorld;LEntity;LMapData;)V
pub fn func_28011_a(self: *ItemMap, world: *World, entity: *Entity, data: *MapData) void {
    if (worldProviderWorldType(world) != @as(i32, data.world_type)) return;

    const width: i32 = 128;
    const height: i32 = 128;
    const scale_div: i32 = @as(i32, 1) << @as(u5, @intCast(data.scale));
    const center_x: i32 = data.spawn_x;
    const center_z: i32 = data.spawn_z;
    const center_tile_x = @divTrunc(MathHelper.floorDouble(entity.pos_x - @as(f64, @floatFromInt(center_x))), scale_div) + @divTrunc(width, 2);
    const center_tile_z = @divTrunc(MathHelper.floorDouble(entity.pos_z - @as(f64, @floatFromInt(center_z))), scale_div) + @divTrunc(height, 2);
    var radius = @divTrunc(128, scale_div);
    if (worldProviderHasNoSky(world)) {
        radius = @divTrunc(radius, 2);
    }

    data.color_count +%= 1;

    var tile_x = center_tile_x -% radius +% 1;
    while (tile_x < center_tile_x +% radius) : (tile_x +%= 1) {
        if ((tile_x & 15) == (data.color_count & 15)) {
            var min_row: i32 = 255;
            var max_row: i32 = 0;
            var prev_height: f64 = 0.0;

            var tile_z = center_tile_z -% radius -% 1;
            while (tile_z < center_tile_z +% radius) : (tile_z +%= 1) {
                if (tile_x >= 0 and tile_z >= -1 and tile_x < width and tile_z < height) {
                    const dx = tile_x -% center_tile_x;
                    const dz = tile_z -% center_tile_z;
                    const outside = dx *% dx +% dz *% dz > (radius - 2) *% (radius - 2);
                    const block_x = (@divTrunc(center_x, scale_div) +% tile_x -% @divTrunc(width, 2)) *% scale_div;
                    const block_z = (@divTrunc(center_z, scale_div) +% tile_z -% @divTrunc(height, 2)) *% scale_div;
                    var avg_r: i32 = 0;
                    var avg_g: i32 = 0;
                    var avg_b: i32 = 0;
                    var block_counts: [256]i32 = @splat(0);
                    const chunk = chunkFromBlockCoords(world, block_x, block_z) orelse break;
                    const rel_x = block_x & 15;
                    const rel_z = block_z & 15;
                    var liquid_blocks: i32 = 0;
                    var height_sum: f64 = 0.0;
                    if (worldProviderHasNoSky(world)) {
                        var hash = block_x +% block_z *% 231871;
                        hash = hash *% hash *% 31287121 +% hash *% 11;
                        if ((hash >> 20) & 1 == 0) {
                            blockCountsAdd(&block_counts, 2, 10);
                        } else {
                            blockCountsAdd(&block_counts, 1, 10);
                        }

                        height_sum = 100.0;
                    } else {
                        var y: i32 = 0;
                        while (y < scale_div) : (y += 1) {
                            var z: i32 = 0;
                            while (z < scale_div) : (z += 1) {
                                var column = chunkGetHeightValue(chunk, y + rel_x, z + rel_z) + 1;
                                var block: i32 = 0;
                                if (column > 1) {
                                    var solid = false;
                                    outer: while (true) {
                                        solid = true;
                                        block = chunkGetBlockID(chunk, y + rel_x, column - 1, z + rel_z);
                                        if (block == 0) {
                                            solid = false;
                                        } else if (column > 0 and block > 0 and blockMapColor(block) == &MapColor.airColor) {
                                            solid = false;
                                        }

                                        if (!solid) {
                                            column -= 1;
                                            block = chunkGetBlockID(chunk, y + rel_x, column - 1, z + rel_z);
                                        }

                                        if (solid) {
                                            if (block == 0 or !blockIsLiquid(block)) break :outer;
                                            var depth = column - 1;
                                            while (true) {
                                                const below = chunkGetBlockID(chunk, y + rel_x, depth, z + rel_z);
                                                depth -= 1;
                                                liquid_blocks += 1;
                                                if (depth <= 0 or below == 0 or !blockIsLiquid(below)) break :outer;
                                            }
                                        }
                                    }
                                }

                                height_sum += @as(f64, @floatFromInt(column)) / @as(f64, @floatFromInt(scale_div *% scale_div));
                                blockCountsAdd(&block_counts, block, 1);
                            }
                        }
                    }

                    liquid_blocks = @divTrunc(liquid_blocks, scale_div *% scale_div);
                    avg_r = @divTrunc(avg_r, scale_div *% scale_div);
                    avg_g = @divTrunc(avg_g, scale_div *% scale_div);
                    avg_b = @divTrunc(avg_b, scale_div *% scale_div);
                    var best_count: i32 = 0;
                    var best_block: i32 = 0;
                    var i: i32 = 0;
                    while (i < 256) : (i += 1) {
                        if (block_counts[@intCast(i)] > best_count) {
                            best_block = i;
                            best_count = block_counts[@intCast(i)];
                        }
                    }

                    var noise = (height_sum - prev_height) * 4.0 / @as(f64, @floatFromInt(scale_div + 4)) + (@as(f64, @floatFromInt((tile_x +% tile_z) & 1)) - 0.5) * 0.4;
                    var shade: i8 = 1;
                    if (noise > 0.6) {
                        shade = 2;
                    }

                    if (noise < -0.6) {
                        shade = 0;
                    }

                    var color_index: i32 = 0;
                    if (best_block > 0) {
                        const map_color = blockMapColor(best_block);
                        if (map_color == &MapColor.waterColor) {
                            noise = @as(f64, @floatFromInt(liquid_blocks)) * 0.1 + @as(f64, @floatFromInt((tile_x +% tile_z) & 1)) * 0.2;
                            shade = 1;
                            if (noise < 0.5) {
                                shade = 2;
                            }

                            if (noise > 0.9) {
                                shade = 0;
                            }
                        }

                        color_index = map_color.color_index;
                    }

                    prev_height = height_sum;
                    if (tile_z >= 0 and dx *% dx +% dz *% dz < radius *% radius and (!outside or ((tile_x +% tile_z) & 1) != 0)) {
                        const old_color = mapColorAt(data, tile_x, tile_z);
                        const new_color: i8 = @truncate(color_index *% 4 +% @as(i32, shade));
                        if (old_color != new_color) {
                            if (min_row > tile_z) {
                                min_row = tile_z;
                            }

                            if (max_row < tile_z) {
                                max_row = tile_z;
                            }

                            setMapColor(data, tile_x, tile_z, new_color);
                        }
                    }
                }
            }

            if (min_row <= max_row) {
                _ = self;
                updateMapRow(world, data, tile_x, min_row, max_row);
            }
        }
    }
}

/// java: ItemMap.onUpdate(LItemStack;LWorld;LEntity;IZ)V
pub fn onUpdate(self: *ItemMap, stack: *ItemStack, world: *World, entity: *Entity, slot: i32, held: bool) void {
    _ = slot;
    if (!world.multiplayer_world) {
        const data = self.func_28012_a(stack, world) orelse return;
        if (oop.instanceOf(EntityPlayer, entity)) {
            const player: *EntityPlayer = oop.cast(EntityPlayer, entity);
            data.func_28169_a(player, stack);
        }

        if (held) {
            self.func_28011_a(world, entity, data);
        }
    }
}

/// java: ItemMap.onCreated(LItemStack;LWorld;LEntityPlayer;)V
pub fn onCreated(self: *ItemMap, stack: *ItemStack, world: *World, player: *EntityPlayer) void {
    _ = self;
    stack.setItemDamage(getUniqueDataId(world, "map"));
    var buf: [64]u8 = undefined;
    _ = std.fmt.bufPrint(&buf, "map_{d}", .{stack.item_damage}) catch unreachable;
    const data = newMapData(world, stack.item_damage) orelse return;
    setItemData(world, buf[0..], data);
    data.spawn_x = MathHelper.floorDouble(player.base.base.pos_x);
    data.spawn_z = MathHelper.floorDouble(player.base.base.pos_z);
    data.scale = 3;
    data.world_type = @truncate(worldProviderWorldType(world));
    markDirty(data);
}

/// java: ItemMap.func_28022_b(LItemStack;LWorld;LEntityPlayer;)LPacket;
pub fn func_28022_b(self: *ItemMap, stack: *ItemStack, world: *World, player: *EntityPlayer) ?*Packet {
    const bytes = self.func_28012_a(stack, world).?.func_28154_a(stack, world, player) orelse return null;
    // Java reads the static Item.field_28021_bb, which is this very item.
    return newPacket131MapData(self.base.base.shifted_index, stack.item_damage, bytes);
}

// TODO(port: mapdata) stub of MapData, only the members ItemMap touches
pub const MapData = struct {
    spawn_x: i32 = 0,
    spawn_z: i32 = 0,
    scale: i8 = 0,
    world_type: i8 = 0,
    color_count: i32 = 0,
    pixels: [16384]i8 = @splat(0),

    pub fn func_28154_a(self: *MapData, stack: *ItemStack, world: *World, player: *EntityPlayer) ?[]const u8 {
        _ = self;
        _ = stack;
        _ = world;
        _ = player;
        // TODO(port: mapdata)
        @panic("TODO(port: mapdata)");
    }

    pub fn func_28169_a(self: *MapData, player: *EntityPlayer, stack: *ItemStack) void {
        _ = self;
        _ = player;
        _ = stack;
        // TODO(port: mapdata)
        @panic("TODO(port: mapdata)");
    }
};

fn loadItemData(world: *World, damage: i32) ?*MapData {
    _ = world;
    _ = damage;
    // TODO(port: mapdata)
    return null;
}

fn setItemData(world: *World, name: []const u8, data: *MapData) void {
    _ = world;
    _ = name;
    _ = data;
    // TODO(port: mapdata)
}

fn getUniqueDataId(world: *World, kind: []const u8) i32 {
    _ = world;
    _ = kind;
    // TODO(port: mapdata)
    @panic("TODO(port: mapdata)");
}

fn newMapData(world: *World, damage: i32) ?*MapData {
    _ = world;
    _ = damage;
    // TODO(port: mapdata)
    @panic("TODO(port: mapdata)");
}

fn markDirty(data: *MapData) void {
    _ = data;
    // TODO(port: mapdata)
}

fn updateMapRow(world: *World, data: *MapData, x: i32, min_row: i32, max_row: i32) void {
    _ = world;
    _ = data;
    _ = x;
    _ = min_row;
    _ = max_row;
    // TODO(port: mapdata)
}

fn worldInfoSpawnX(world: *World) i32 {
    _ = world;
    // TODO(port: storage-2)
    @panic("TODO(port: storage-2)");
}

fn worldInfoSpawnZ(world: *World) i32 {
    _ = world;
    // TODO(port: storage-2)
    @panic("TODO(port: storage-2)");
}

fn worldProviderWorldType(world: *World) i32 {
    _ = world;
    // TODO(port: worldprovider)
    @panic("TODO(port: worldprovider)");
}

fn worldProviderHasNoSky(world: *World) bool {
    _ = world;
    // TODO(port: worldprovider)
    @panic("TODO(port: worldprovider)");
}

fn chunkFromBlockCoords(world: *World, x: i32, z: i32) ?*anyopaque {
    _ = world;
    _ = x;
    _ = z;
    // TODO(port: Chunk)
    @panic("TODO(port: Chunk)");
}

fn chunkGetHeightValue(chunk: *anyopaque, x: i32, z: i32) i32 {
    _ = chunk;
    _ = x;
    _ = z;
    // TODO(port: Chunk)
    @panic("TODO(port: Chunk)");
}

fn chunkGetBlockID(chunk: *anyopaque, x: i32, y: i32, z: i32) i32 {
    _ = chunk;
    _ = x;
    _ = y;
    _ = z;
    // TODO(port: Chunk)
    @panic("TODO(port: Chunk)");
}

fn blockMapColor(id: i32) *MapColor {
    const block = Block.blocksList[@intCast(id)] orelse return &MapColor.airColor;
    return block.block_material.material_map_color;
}

fn blockIsLiquid(id: i32) bool {
    const block = Block.blocksList[@intCast(id)] orelse return false;
    return block.block_material.getIsLiquid();
}

fn blockCountsAdd(counts: []i32, id: i32, amount: i32) void {
    if (id >= 0 and id < 256) counts[@intCast(id)] +%= amount;
}

fn mapColorAt(data: *MapData, x: i32, z: i32) i8 {
    return data.pixels[@intCast(x +% z *% 128)];
}

fn setMapColor(data: *MapData, x: i32, z: i32, value: i8) void {
    data.pixels[@intCast(x +% z *% 128)] = value;
}

fn newPacket131MapData(item_id: i32, damage: i32, bytes: []const u8) ?*Packet {
    _ = item_id;
    _ = damage;
    _ = bytes;
    // TODO(port: packets-3)
    @panic("TODO(port: packets-3)");
}
