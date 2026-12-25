const std = @import("std");
const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const MapColor = @import("../block/MapColor.zig");
const Material = @import("../block/Material.zig");
const MapData = @import("../mapdata/MapData.zig");
const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Packet = @import("../net/Packet.zig");
const Packet131MapData = @import("../net/Packet131MapData.zig");
const Chunk = @import("../world/Chunk.zig");
const World = @import("../world/World.zig");
const ItemStack = @import("ItemStack.zig");
const ItemMapBase = @import("ItemMapBase.zig");
const int = @import("java").int;
const oop = @import("java").oop;

const ItemMap = @This();

pub const Base = ItemMapBase;

base: ItemMapBase,

/// java: ItemMap.<init>(I)V
pub fn init(self: *ItemMap, id: i32) void {
    self.base.init(id);
    self.base.base.kind = .map;
    _ = self.base.base.setMaxStackSize(1);
}

/// java: ItemMap.func_28013_a(SLWorld;)LMapData;
pub fn func_28013_a(_: *ItemMap, damage_in: i32, world: *World) *MapData {
    const damage = damage_in;
    var buf: [16]u8 = undefined;
    const found = world.loadItemData(MapData, std.fmt.bufPrint(&buf, "map_{d}", .{damage}) catch unreachable);
    if (found) |data| return data;

    const unique = world.getUniqueDataId("map");
    const name = std.fmt.bufPrint(&buf, "map_{d}", .{unique}) catch unreachable;
    const data = MapData.init(world.mapStorage().gpa, name) catch @panic("OutOfMemory");
    world.setItemData(name, data);
    return data;
}

/// java: ItemMap.func_28012_a(LItemStack;LWorld;)LMapData;
pub fn func_28012_a(_: *ItemMap, stack: *ItemStack, world: *World) *MapData {
    const damage = stack.getItemDamage();
    var buf: [16]u8 = undefined;
    const found = world.loadItemData(MapData, std.fmt.bufPrint(&buf, "map_{d}", .{damage}) catch unreachable);
    if (found) |data| return data;

    stack.setItemDamage(world.getUniqueDataId("map"));
    const name = std.fmt.bufPrint(&buf, "map_{d}", .{stack.getItemDamage()}) catch unreachable;
    const data = MapData.init(world.mapStorage().gpa, name) catch @panic("OutOfMemory");
    data.center_x = world.worldInfo().getSpawnX();
    data.center_z = world.worldInfo().getSpawnZ();
    data.scale = 3;
    data.world_type = int.i2b(world.worldProvider().world_type);
    data.base.markDirty();
    world.setItemData(name, data);
    return data;
}

/// java: ItemMap.func_28011_a(LWorld;LEntity;LMapData;)V
pub fn func_28011_a(_: *ItemMap, world: *World, entity: *Entity, data: *MapData) void {
    if (@as(i32, data.world_type) != world.worldProvider().world_type) return;

    const map_x: i32 = 128;
    const map_z: i32 = 128;
    const scale_size: i32 = int.ishl(1, data.scale);
    const center_x = data.center_x;
    const center_z = data.center_z;
    const x_mid = java_int_idiv(MathHelper.floorDouble(@as(f64, entity.pos_x) - @as(f64, @floatFromInt(center_x))), scale_size) + @divTrunc(map_x, 2);
    const z_mid = java_int_idiv(MathHelper.floorDouble(@as(f64, entity.pos_z) - @as(f64, @floatFromInt(center_z))), scale_size) + @divTrunc(map_z, 2);
    var radius: i32 = @divTrunc(128, scale_size);
    if (world.worldProvider().has_no_sky) {
        radius = @divTrunc(radius, 2);
    }

    data.update_count +%= 1;

    var x = x_mid -% radius +% 1;
    while (x < x_mid +% radius) : (x +%= 1) {
        if ((x & 15) == (data.update_count & 15)) {
            var min_z: i32 = 255;
            var max_z: i32 = 0;
            var last_avg: f64 = 0.0;

            var z = z_mid -% radius -% 1;
            while (z < z_mid +% radius) : (z +%= 1) {
                if (x >= 0 and z >= -1 and x < map_x and z < map_z) {
                    const dx = x -% x_mid;
                    const dz = z -% z_mid;
                    const outside = dx *% dx +% dz *% dz > (radius -% 2) *% (radius -% 2);
                    const block_x = (java_int_idiv(center_x, scale_size) +% x -% @divTrunc(map_x, 2)) *% scale_size;
                    const block_z = (java_int_idiv(center_z, scale_size) +% z -% @divTrunc(map_z, 2)) *% scale_size;
                    var counts = @as([256]i32, @splat(0));
                    const chunk = world.getChunkFromBlockCoords(block_x, block_z);
                    const cx = block_x & 15;
                    const cz = block_z & 15;
                    var liquid_count: i32 = 0;
                    var avg: f64 = 0.0;

                    if (world.worldProvider().has_no_sky) {
                        var hash = block_x +% block_z *% 231871;
                        hash = hash *% hash *% 31287121 +% hash *% 11;
                        if ((int.ishr(hash, 20) & 1) == 0) {
                            counts[@intCast(Blocks.id.dirt)] +%= 10;
                        } else {
                            counts[@intCast(Blocks.id.stone)] +%= 10;
                        }
                        avg = 100.0;
                    } else {
                        var sx: i32 = 0;
                        while (sx < scale_size) : (sx += 1) {
                            var sz: i32 = 0;
                            while (sz < scale_size) : (sz += 1) {
                                var height = oop.virtual(Chunk, "getHeightValue", chunk, .{ sx +% cx, sz +% cz }) +% 1;
                                var block_id: i32 = 0;
                                if (height > 1) {
                                    var solid = false;
                                    liquid: while (true) {
                                        solid = true;
                                        block_id = oop.virtual(Chunk, "getBlockID", chunk, .{ sx +% cx, height -% 1, sz +% cz });
                                        if (block_id == 0) {
                                            solid = false;
                                        } else if (height > 0 and block_id > 0 and Block.blocksList[@intCast(block_id)].?.block_material.material_map_color == &MapColor.airColor) {
                                            solid = false;
                                        }

                                        if (!solid) {
                                            height -%= 1;
                                            block_id = oop.virtual(Chunk, "getBlockID", chunk, .{ sx +% cx, height -% 1, sz +% cz });
                                        }

                                        if (solid) {
                                            if (block_id == 0 or !oop.virtual(Material, "getIsLiquid", Block.blocksList[@intCast(block_id)].?.block_material, .{})) break;
                                            var y = height -% 1;
                                            while (true) {
                                                const below = oop.virtual(Chunk, "getBlockID", chunk, .{ sx +% cx, y, sz +% cz });
                                                y -%= 1;
                                                liquid_count +%= 1;
                                                if (y <= 0 or below == 0 or !oop.virtual(Material, "getIsLiquid", Block.blocksList[@intCast(below)].?.block_material, .{})) break :liquid;
                                            }
                                        }
                                    }
                                }

                                avg += @as(f64, @floatFromInt(height)) / @as(f64, @floatFromInt(scale_size *% scale_size));
                                counts[@intCast(block_id)] +%= 1;
                            }
                        }
                    }

                    liquid_count = java_int_idiv(liquid_count, scale_size *% scale_size);
                    var most_id: i32 = 0;
                    var most_count: i32 = 0;
                    var i: i32 = 0;
                    while (i < 256) : (i += 1) {
                        const idx: usize = @intCast(i);
                        if (counts[idx] > most_count) {
                            most_id = i;
                            most_count = counts[idx];
                        }
                    }

                    const checker = (x +% z) & 1;
                    var delta = (avg - last_avg) * 4.0 / @as(f64, @floatFromInt(scale_size +% 4)) + (@as(f64, @floatFromInt(checker)) - 0.5) * 0.4;
                    var shade: i8 = 1;
                    if (delta > 0.6) shade = 2;
                    if (delta < -0.6) shade = 0;

                    var color_index: i32 = 0;
                    if (most_id > 0) {
                        const map_color = Block.blocksList[@intCast(most_id)].?.block_material.material_map_color;
                        if (map_color == &MapColor.waterColor) {
                            delta = @as(f64, @floatFromInt(liquid_count)) * 0.1 + @as(f64, @floatFromInt(checker)) * 0.2;
                            shade = 1;
                            if (delta < 0.5) shade = 2;
                            if (delta > 0.9) shade = 0;
                        }
                        color_index = map_color.color_index;
                    }

                    last_avg = avg;
                    if (z >= 0 and dx *% dx +% dz *% dz < radius *% radius and (!outside or checker != 0)) {
                        const idx: usize = @intCast(x +% z *% map_x);
                        const new_color = int.i2b(color_index *% 4 +% @as(i32, shade));
                        if (data.colors[idx] != new_color) {
                            if (min_z > z) min_z = z;
                            if (max_z < z) max_z = z;
                            data.colors[idx] = new_color;
                        }
                    }
                }
            }

            if (min_z <= max_z) {
                data.func_28170_a(x, min_z, max_z);
            }
        }
    }
}

/// java: ItemMap.onUpdate(LItemStack;LWorld;LEntity;IZ)V
pub fn onUpdate(self: *ItemMap, stack: *ItemStack, world: *World, entity: *Entity, _: i32, update: bool) void {
    if (!world.multiplayer_world) {
        const data = self.func_28012_a(stack, world);
        if (oop.instanceOf(EntityPlayer, entity)) {
            data.func_28169_a(oop.cast(EntityPlayer, entity), stack);
        }

        if (update) {
            self.func_28011_a(world, entity, data);
        }
    }
}

/// java: ItemMap.onCreated(LItemStack;LWorld;LEntityPlayer;)V
pub fn onCreated(_: *ItemMap, stack: *ItemStack, world: *World, player: *EntityPlayer) void {
    stack.setItemDamage(world.getUniqueDataId("map"));
    var buf: [16]u8 = undefined;
    const name = std.fmt.bufPrint(&buf, "map_{d}", .{stack.getItemDamage()}) catch unreachable;
    const data = MapData.init(world.mapStorage().gpa, name) catch @panic("OutOfMemory");
    world.setItemData(name, data);
    data.center_x = MathHelper.floorDouble(@as(f64, player.base.base.pos_x));
    data.center_z = MathHelper.floorDouble(@as(f64, player.base.base.pos_z));
    data.scale = 3;
    data.world_type = int.i2b(world.worldProvider().world_type);
    data.base.markDirty();
}

/// java: ItemMap.func_28022_b(LItemStack;LWorld;LEntityPlayer;)LPacket;
pub fn func_28022_b(self: *ItemMap, stack: *ItemStack, world: *World, player: *EntityPlayer) ?*Packet {
    const data = self.func_28012_a(stack, world);
    const map_bytes = data.func_28154_a(stack, world, player);
    if (map_bytes) |bytes| {
        const packet = Packet131MapData.initMap(data.gpa, int.i2s(item_map_shifted_index), int.i2s(stack.getItemDamage()), bytes) catch @panic("OutOfMemory");
        return &packet.base;
    }
    return null;
}

// b1.7.3 reads Item.map.shiftedIndex here; Item.map is not ported yet.
pub var item_map_shifted_index: i32 = 0;

fn java_int_idiv(a: i32, b: i32) i32 {
    return @import("java").int.idiv(a, b);
}
