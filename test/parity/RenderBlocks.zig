const std = @import("std");

const java = @import("java");
const oop = java.oop;
const mc = @import("mc");

const fixture = @import("fixture.zig");

const Block = mc.Block;
const Material = mc.Material;
const RenderBlocks = mc.RenderBlocks;
const Tessellator = mc.Tessellator;
const Biome = mc.WorldChunkManager.BiomeGenBase;

const radius = 3;
const width = 2 * radius + 1;

fn noise(x: i32, y: i32, z: i32) i32 {
    return @mod(x *% 7 +% y *% 3 +% z *% 5 +% x *% y *% z, 16);
}

// What Java's Access answers.
const Access = struct {
    ids: [width * width * width]i32 = @splat(0),
    metas: [width * width * width]i32 = @splat(0),
    ox: i32 = 0,
    oy: i32 = 0,
    oz: i32 = 0,
    manager: *mc.WorldChunkManager,

    fn index(a: *const Access, x: i32, y: i32, z: i32) ?usize {
        const i = x - a.ox + radius;
        const j = y - a.oy + radius;
        const k = z - a.oz + radius;
        if (i < 0 or j < 0 or k < 0 or i >= width or j >= width or k >= width) return null;
        return @intCast((i * width + j) * width + k);
    }

    fn block(a: *Access, x: i32, y: i32, z: i32) ?*Block {
        return Block.blocksList[@intCast(a.getBlockId(x, y, z))];
    }

    pub fn getBlockId(a: *Access, x: i32, y: i32, z: i32) i32 {
        return if (a.index(x, y, z)) |k| a.ids[k] else 0;
    }
    pub fn getBlockMetadata(a: *Access, x: i32, y: i32, z: i32) i32 {
        return if (a.index(x, y, z)) |k| a.metas[k] else 0;
    }
    pub fn getBlockTileEntity(_: *Access, _: i32, _: i32, _: i32) ?*mc.TileEntity {
        return null;
    }
    pub fn getBrightness(_: *Access, x: i32, y: i32, z: i32, min: i32) f32 {
        return @as(f32, @floatFromInt(@max(min, noise(x, y, z)))) / 15.0;
    }
    pub fn getLightBrightness(_: *Access, x: i32, y: i32, z: i32) f32 {
        return @as(f32, @floatFromInt(noise(x, y, z))) / 15.0;
    }
    pub fn getBlockMaterial(a: *Access, x: i32, y: i32, z: i32) *Material {
        return if (a.block(x, y, z)) |b| b.block_material else Material.air;
    }
    pub fn isBlockOpaqueCube(a: *Access, x: i32, y: i32, z: i32) bool {
        const b = a.block(x, y, z) orelse return false;
        return oop.virtual(Block, "isOpaqueCube", b, .{});
    }
    pub fn isBlockNormalCube(a: *Access, x: i32, y: i32, z: i32) bool {
        const b = a.block(x, y, z) orelse return false;
        return oop.virtual(Material, "getIsTranslucent", b.block_material, .{}) and oop.virtual(Block, "renderAsNormalBlock", b, .{});
    }
    pub fn getWorldChunkManager(a: *Access) *mc.WorldChunkManager {
        return a.manager;
    }
};

fn brightnessHook(_: *anyopaque, x: i32, y: i32, z: i32, min: i32) f32 {
    return @as(f32, @floatFromInt(@max(min, noise(x, y, z)))) / 15.0;
}

// The GL calls as Java's Gl writes them.
var log: std.ArrayList(u8) = .empty;
var vertices: []const u8 = &.{};
var has_texture = false;
var has_color = false;
var has_normals = false;

fn print(comptime fmt: []const u8, args: anytype) void {
    log.print(std.testing.allocator, fmt, args) catch @panic("out of memory");
}

fn floats(name: []const u8, values: []const f32) void {
    print("{s}", .{name});
    for (values) |v| print(" {x:0>8}", .{@as(u32, @bitCast(v))});
    print("\n", .{});
}

fn sink(call: Tessellator.GL11.Call) void {
    switch (call) {
        .color4f => |v| floats("color", &v),
        .translatef => |v| floats("translate", &v),
        .tex_coord_pointer => has_texture = true,
        .color_pointer => has_color = true,
        .normal_pointer => has_normals = true,
        .vertex_pointer => |p| vertices = p.data,
        .draw_arrays => |a| {
            print("draw {d} {d}", .{ a.mode, a.count });
            for (0..@intCast(a.count)) |v| {
                for (0..7) |slot| {
                    if ((slot == 3 or slot == 4) and !has_texture or slot == 5 and !has_color or slot == 6 and !has_normals) continue;
                    print(" {x:0>8}", .{std.mem.readInt(u32, vertices[(v * 8 + slot) * 4 ..][0..4], .little)});
                }
            }
            print("\n", .{});
            has_texture = false;
            has_color = false;
            has_normals = false;
        },
        else => {},
    }
}

fn clear() void {
    const t = &Tessellator.instance;
    const end: usize = @intCast(t.raw_buffer_index + 64);
    @memset(t.raw_buffer[0..end], 0);
    t.is_drawing = false;
    t.x_offset = 0;
    t.y_offset = 0;
    t.z_offset = 0;
}

fn start() void {
    Tessellator.instance.is_drawing = false;
    Tessellator.instance.startDrawingQuads();
}

fn setBounds(b: *Block, r: *const fixture.Record, first: usize) void {
    b.min_x = r.arg(f64, first);
    b.min_y = r.arg(f64, first + 1);
    b.min_z = r.arg(f64, first + 2);
    b.max_x = r.arg(f64, first + 3);
    b.max_y = r.arg(f64, first + 4);
    b.max_z = r.arg(f64, first + 5);
}

fn expectBounds(b: *const Block, r: *const fixture.Record, first: usize) !void {
    for ([_]f64{ b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z }, first..) |v, i| try r.expect(f64, i, v);
}

fn expectVertices(r: *const fixture.Record, first: usize) !void {
    const t = &Tessellator.instance;
    try r.expect(i32, first, t.raw_buffer_index);
    try r.expect(i32, first + 1, t.vertex_count);
    try r.expectHashBytes(first + 2, std.mem.sliceAsBytes(t.raw_buffer[0..@intCast(t.raw_buffer_index)]));
}

fn options(settings: *mc.GameSettings, flags: i32) void {
    settings.ambient_occlusion = (flags & 1) != 0;
    mc.Minecraft.EntityRenderer.field_28135_a = (flags & 2) != 0;
    RenderBlocks.fancy_grass = (flags & 4) != 0;
}

test "blocks are rendered as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();
    Biome.clinit();

    var colors: [65536]i32 = undefined;
    for (&colors, 0..) |*c, i| c.* = (@as(i32, @intCast(i)) *% 40503) & 0xFFFFFF;
    mc.ColorizerGrass.func_28181_a(&colors);
    defer mc.ColorizerGrass.clinit();
    mc.ColorizerFoliage.func_28152_a(&colors);
    defer mc.ColorizerFoliage.clinit();

    var settings: mc.GameSettings = undefined;
    var minecraft: mc.Minecraft = .{ .gpa = gpa, .game_settings = &settings };
    const old_minecraft = mc.Minecraft.the_minecraft;
    mc.Minecraft.the_minecraft = &minecraft;
    defer mc.Minecraft.the_minecraft = old_minecraft;
    defer mc.Minecraft.EntityRenderer.field_28135_a = false;
    defer RenderBlocks.fancy_grass = true;

    Tessellator.GL11.sink = sink;
    defer Tessellator.GL11.sink = null;
    defer log.clearAndFree(gpa);

    var hell: mc.WorldChunkManagerHell = .init(gpa, Biome.plains, 0.7, 0.4);
    defer hell.base.deinit();
    var access: Access = .{ .manager = &hell.base };
    const block_access = mc.IBlockAccess.from(Access, &access);

    var vtable: mc.World.Hooks.VTable = undefined;
    vtable.getBrightness = &brightnessHook;
    var world: mc.World = .{ .rand = .init(0) };
    world.hooks = .{ .ptr = &world, .vtable = &vtable };

    clear();
    var it = fixture.iter(@embedFile("fixtures/RenderBlocks.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("scene")) {
            access.ox = r.arg(i32, 0);
            access.oy = r.arg(i32, 1);
            access.oz = r.arg(i32, 2);
            _ = fixture.parseArray(i32, r.args[3], &access.ids);
            _ = fixture.parseArray(i32, r.args[4], &access.metas);
        } else if (r.is("render")) {
            const b = Block.blocksList[@intCast(r.arg(i32, 0))].?;
            const mode = r.arg(i32, 1);
            options(&settings, r.arg(i32, 3));
            setBounds(b, r, 4);
            var renderer: RenderBlocks = .init(block_access);
            start();
            var result = false;
            if (mode == 0) {
                result = renderer.renderBlockByRenderType(b, access.ox, access.oy, access.oz);
            } else if (mode == 1) {
                renderer.func_31075_a(b, access.ox, access.oy, access.oz);
            } else {
                renderer.renderBlockUsingTexture(b, access.ox, access.oy, access.oz, r.arg(i32, 2));
            }
            try r.expect(bool, 0, result);
            try expectBounds(b, r, 1);
            try expectVertices(r, 7);
            clear();
        } else if (r.is("func_31078_d") or r.is("func_31079_a")) {
            const b = Block.blocksList[@intCast(r.arg(i32, 0))].?;
            options(&settings, r.arg(i32, 1));
            setBounds(b, r, 3);
            var renderer: RenderBlocks = .init(block_access);
            start();
            if (r.is("func_31078_d")) {
                renderer.func_31078_d(b, access.ox, access.oy, access.oz);
            } else {
                renderer.func_31079_a(b, access.ox, access.oy, access.oz, r.arg(bool, 2));
            }
            try expectBounds(b, r, 0);
            try expectVertices(r, 6);
            clear();
        } else if (r.is("renderBlockOnInventory")) {
            const b = Block.blocksList[@intCast(r.arg(i32, 0))].?;
            setBounds(b, r, 4);
            var renderer: RenderBlocks = .init(block_access);
            renderer.field_31088_b = r.arg(bool, 3);
            log.clearRetainingCapacity();
            Tessellator.instance.is_drawing = false;
            renderer.renderBlockOnInventory(b, r.arg(i32, 1), r.arg(f32, 2));
            try expectBounds(b, r, 0);
            try r.expectHashBytes(6, log.items);
            clear();
        } else if (r.is("renderBlockFallingSand")) {
            const b = Block.blocksList[@intCast(r.arg(i32, 0))].?;
            setBounds(b, r, 1);
            var renderer: RenderBlocks = .init(block_access);
            log.clearRetainingCapacity();
            Tessellator.instance.is_drawing = false;
            renderer.renderBlockFallingSand(b, &world, access.ox, access.oy, access.oz);
            try r.expectHashBytes(0, log.items);
            clear();
        } else if (r.is("face")) {
            const b = Block.blocksList[1].?;
            setBounds(b, r, 10);
            var renderer: RenderBlocks = .initEmpty();
            renderer.override_block_texture = r.arg(i32, 5);
            var turns: [6]i32 = undefined;
            _ = fixture.parseArray(i32, r.args[6], &turns);
            renderer.field_31087_g = turns[0];
            renderer.field_31086_h = turns[1];
            renderer.field_31085_i = turns[2];
            renderer.field_31084_j = turns[3];
            renderer.field_31083_k = turns[4];
            renderer.field_31082_l = turns[5];
            renderer.flip_texture = r.arg(bool, 7);
            renderer.enable_ao = r.arg(bool, 8);
            var c: [12]f32 = undefined;
            _ = fixture.parseArray(f32, r.args[9], &c);
            renderer.color_red_top_left = c[0];
            renderer.color_red_bottom_left = c[1];
            renderer.color_red_bottom_right = c[2];
            renderer.color_red_top_right = c[3];
            renderer.color_green_top_left = c[4];
            renderer.color_green_bottom_left = c[5];
            renderer.color_green_bottom_right = c[6];
            renderer.color_green_top_right = c[7];
            renderer.color_blue_top_left = c[8];
            renderer.color_blue_bottom_left = c[9];
            renderer.color_blue_bottom_right = c[10];
            renderer.color_blue_top_right = c[11];
            const x = r.arg(f64, 1);
            const y = r.arg(f64, 2);
            const z = r.arg(f64, 3);
            const tex = r.arg(i32, 4);
            start();
            switch (r.arg(i32, 0)) {
                0 => renderer.renderBottomFace(b, x, y, z, tex),
                1 => renderer.renderTopFace(b, x, y, z, tex),
                2 => renderer.renderEastFace(b, x, y, z, tex),
                3 => renderer.renderWestFace(b, x, y, z, tex),
                4 => renderer.renderNorthFace(b, x, y, z, tex),
                else => renderer.renderSouthFace(b, x, y, z, tex),
            }
            try expectVertices(r, 0);
            clear();
        } else if (r.is("direct")) {
            const id: usize = @intCast(r.arg(i32, 1));
            const b = Block.blocksList[id].?;
            options(&settings, r.arg(i32, 2));
            setBounds(b, r, 8);
            const light = Block.lightValue[id];
            Block.lightValue[id] = r.arg(i32, 3);
            defer Block.lightValue[id] = light;
            var renderer: RenderBlocks = .init(block_access);
            renderer.field_22352_g = r.arg(i32, 4);
            renderer.override_block_texture = r.arg(i32, 5);
            renderer.render_all_faces = r.arg(bool, 6);
            var c: [3]f32 = undefined;
            _ = fixture.parseArray(f32, r.args[7], &c);
            const x = access.ox;
            const y = access.oy;
            const z = access.oz;
            start();
            const result = switch (r.arg(i32, 0)) {
                0 => renderer.renderStandardBlockWithColorMultiplier(b, x, y, z, c[0], c[1], c[2]),
                1 => renderer.func_1230_b(b, x, y, z, c[0], c[1], c[2]),
                2 => renderer.renderStandardBlockWithAmbientOcclusion(b, x, y, z, c[0], c[1], c[2]),
                3 => renderer.renderBlockDoor(b, x, y, z),
                4 => renderer.renderBlockLever(b, x, y, z),
                else => renderer.renderBlockRedstoneWire(b, x, y, z),
            };
            try r.expect(bool, 0, result);
            try expectBounds(b, r, 1);
            try expectVertices(r, 7);
            clear();
        } else if (r.is("reset")) {
            Block.blocksList[@intCast(r.arg(i32, 0))].?.setBlockBounds(0, 0, 0, 1, 1, 1);
        } else if (r.is("renderItemIn3d")) {
            try r.expect(bool, 0, RenderBlocks.renderItemIn3d(r.arg(i32, 0)));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
