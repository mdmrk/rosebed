const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Block = mc.Block;
const Render = mc.Render;
const TileEntity = mc.TileEntity;
const TileEntityRenderer = mc.TileEntityRenderer;
const Special = mc.TileEntitySpecialRenderer;
const Tessellator = mc.Tessellator;
const WorldRenderer = mc.Minecraft.WorldRenderer;

const gpa = std.testing.allocator;

var log: std.ArrayList(u8) = .empty;

fn print(comptime fmt: []const u8, args: anytype) void {
    log.print(gpa, fmt, args) catch @panic("OOM");
}

fn f(v: f32) u32 {
    return if (std.math.isNan(v)) 0x7fc00000 else @bitCast(v);
}

fn d(v: f64) u64 {
    return if (std.math.isNan(v)) 0x7ff8000000000000 else @bitCast(v);
}

fn glSink(call: Render.GL11.Call) void {
    switch (call) {
        .enable => |c| print("e{d};", .{c}),
        .disable => |c| print("d{d};", .{c}),
        .push_matrix => print("P;", .{}),
        .pop_matrix => print("p;", .{}),
        .translatef => |v| print("t{x} {x} {x};", .{ f(v[0]), f(v[1]), f(v[2]) }),
        .scalef => |v| print("s{x} {x} {x};", .{ f(v[0]), f(v[1]), f(v[2]) }),
        .rotatef => |v| print("r{x} {x} {x} {x};", .{ f(v[0]), f(v[1]), f(v[2]), f(v[3]) }),
        .color3f => |v| print("c{x} {x} {x};", .{ f(v[0]), f(v[1]), f(v[2]) }),
        .color4f => |v| print("C{x} {x} {x} {x};", .{ f(v[0]), f(v[1]), f(v[2]), f(v[3]) }),
        .blend_func => |v| print("B{d} {d};", .{ v[0], v[1] }),
        .depth_func => unreachable,
        .depth_mask => |v| print("M{d};", .{@intFromBool(v)}),
        .normal3f => unreachable,
        .shade_model, .matrix_mode, .load_identity => unreachable,
    }
}

var vertices: []const u8 = &.{};
var has_texture = false;
var has_color = false;
var has_normals = false;

fn drawSink(call: Tessellator.GL11.Call) void {
    switch (call) {
        .tex_coord_pointer, .color_pointer, .normal_pointer => {},
        .vertex_pointer => |p| vertices = p.data,
        .enable_client_state => |s| switch (s) {
            Tessellator.GL11.GL_TEXTURE_COORD_ARRAY => has_texture = true,
            Tessellator.GL11.GL_COLOR_ARRAY => has_color = true,
            Tessellator.GL11.GL_NORMAL_ARRAY => has_normals = true,
            else => {},
        },
        .disable_client_state => |s| if (s == Tessellator.GL11.GL_VERTEX_ARRAY) {
            has_texture = false;
            has_color = false;
            has_normals = false;
        },
        .draw_arrays => |a| {
            print("D{d} {d}:", .{ a.mode, a.count });
            for (0..@intCast(a.count)) |v| {
                for (0..8) |s| {
                    if (s < 3 or (s < 5 and has_texture) or (s == 5 and has_color) or (s == 6 and has_normals)) {
                        print("{x} ", .{std.mem.readInt(u32, vertices[v * 32 + s * 4 ..][0..4], .little)});
                    }
                }
            }
            print(";", .{});
        },
        .color4f, .translatef => unreachable,
    }
}

fn getTexture(_: *mc.RenderEngine, name: []const u8) i32 {
    print("T{s};", .{name});
    return @intCast(name.len);
}

fn bindTexture(_: *mc.RenderEngine, texture: i32) void {
    print("b{d};", .{texture});
}

fn mix(x: i32, y: i32, z: i32) u32 {
    return @as(u32, @bitCast((x *% 73428767) ^ (y *% 912931) ^ (z *% 4299))) >> 3;
}

fn getBlockId(_: *anyopaque, x: i32, y: i32, z: i32) i32 {
    print("i{d} {d} {d};", .{ x, y, z });
    const ids = [_]i32{ 0, 1, 44, 50, 92, 1, 1, 44 };
    return ids[mix(x, y, z) & 7];
}

fn getBlockLightValue(_: *anyopaque, x: i32, y: i32, z: i32) i32 {
    print("l", .{});
    return @intCast(mix(z, x, y) % 16);
}

fn getLightBrightness(_: *anyopaque, x: i32, y: i32, z: i32) f32 {
    print("L", .{});
    return @as(f32, @floatFromInt(mix(y, z, x) % 17)) / 16.0;
}

fn rendererId(r: ?*Special) i32 {
    const special = r orelse return -1;
    return switch (special.kind) {
        .tile_entity_sign_renderer => 0,
        .tile_entity_mob_spawner_renderer => 1,
        .tile_entity_renderer_piston => 2,
        .plain => unreachable,
    };
}

fn tileHook(r: *Special, tile: *TileEntity, x: f64, y: f64, z: f64, p: f32) void {
    print("R{d} {d} {x} {x} {x} {x};", .{ rendererId(r), tile.x_coord, d(x), d(y), d(z), f(p) });
}

// The order the fixtures number the tile entity classes in.
const tile_kinds = [_]TileEntity.Kind{ .tile_entity, .furnace, .chest, .record_player, .dispenser, .sign, .mob_spawner, .note, .piston };

fn takeLog(r: *const fixture.Record, i: usize) !void {
    try r.expectHashBytes(i, log.items);
    log.clearRetainingCapacity();
}

fn box(r: *const fixture.Record) mc.AxisAlignedBB {
    return .{ .min_x = r.arg(f64, 0), .min_y = r.arg(f64, 1), .min_z = r.arg(f64, 2), .max_x = r.arg(f64, 3), .max_y = r.arg(f64, 4), .max_z = r.arg(f64, 5) };
}

test "entities, tile entities and renderer order are drawn and sorted as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    defer log.deinit(gpa);
    // Later tests hash the shared buffer, unused slots included.
    defer @memset(Tessellator.instance.raw_buffer, 0);

    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.opaqueCubeLookup = @splat(false);
    Block.lightOpacity = @splat(0);
    Block.canBlockGrass = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();

    var vtable: mc.World.Hooks.VTable = undefined;
    vtable.getBlockId = getBlockId;
    vtable.getBlockLightValue = getBlockLightValue;
    vtable.getLightBrightness = getLightBrightness;
    var world: mc.World = .{ .rand = .init(0) };
    world.hooks = .{ .ptr = &world, .vtable = &vtable };

    const engine_hooks: mc.RenderEngine.Hooks = .{ .getTexture = getTexture, .bindTexture = bindTexture };
    var engine: mc.RenderEngine = .{ .hooks = &engine_hooks };
    var options: mc.GameSettings = .initEmpty();
    var font: mc.FontRenderer = .{};

    Render.GL11.sink = glSink;
    defer Render.GL11.sink = null;
    Tessellator.GL11.sink = drawSink;
    defer Tessellator.GL11.sink = null;
    TileEntityRenderer.render_hook = tileHook;
    defer TileEntityRenderer.render_hook = null;

    var manager: Render.RenderManager = .{ .render_engine = &engine, .options = &options, .world_obj = &world, .font_renderer = &font };
    var render: Render = .init();

    var entity: mc.Entity = .{};
    entity.init(.plain, null);
    defer entity.deinit();

    var viewer: mc.EntityLiving = .{};
    var renderers: [2]WorldRenderer = .{ .{}, .{} };

    var tiles: TileEntityRenderer = .{};
    tiles.init();

    var it = fixture.iter(@embedFile("fixtures/Render.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("setRenderManager")) {
            render.setRenderManager(&manager);
        } else if (r.is("font")) {
            try r.expect(bool, 0, render.getFontRendererFromRenderManager() == &font);
        } else if (r.is("loadTexture")) {
            render.loadTexture(r.args[0]["s:".len..]);
            try takeLog(r, 0);
        } else if (r.is("loadDownloadableImageTexture")) {
            const fallback = r.args[1]["s:".len..];
            try r.expect(bool, 0, render.loadDownloadableImageTexture("http://x", if (r.arg(bool, 0)) fallback else null));
            try takeLog(r, 1);
        } else if (r.is("entity")) {
            entity.pos_x = r.arg(f64, 0);
            entity.pos_y = r.arg(f64, 1);
            entity.pos_z = r.arg(f64, 2);
            entity.last_tick_pos_x = r.arg(f64, 3);
            entity.last_tick_pos_y = r.arg(f64, 4);
            entity.last_tick_pos_z = r.arg(f64, 5);
            entity.width = r.arg(f32, 6);
            entity.height = r.arg(f32, 7);
            entity.y_size = 0;
            entity.bounding_box.min_y = r.arg(f64, 8);
            entity.fire = r.arg(i32, 9);
            entity.setEntityFlag(0, r.arg(i32, 10) == 1);
        } else if (r.is("doRenderShadowAndFire")) {
            options.fancy_graphics = r.arg(bool, 5);
            render.shadow_size = r.arg(f32, 6);
            render.field_194_c = r.arg(f32, 7);
            manager.player_view_y = r.arg(f32, 8);
            manager.field_1222_l = r.arg(f64, 9);
            manager.field_1221_m = r.arg(f64, 10);
            manager.field_1220_n = r.arg(f64, 11);
            render.doRenderShadowAndFire(&entity, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f32, 3), r.arg(f32, 4));
            try takeLog(r, 0);
        } else if (r.is("renderOffsetAABB")) {
            const b = box(r);
            Render.renderOffsetAABB(&b, r.arg(f64, 6), r.arg(f64, 7), r.arg(f64, 8));
            try takeLog(r, 0);
        } else if (r.is("renderAABB")) {
            const b = box(r);
            Render.renderAABB(&b);
            try takeLog(r, 0);
        } else if (r.is("sortEntity")) {
            viewer.base.pos_x = r.arg(f64, 0);
            viewer.base.pos_y = r.arg(f64, 1);
            viewer.base.pos_z = r.arg(f64, 2);
        } else if (r.is("sortRenderer")) {
            renderers[@intCast(r.arg(i32, 0))] = .{ .is_in_frustum = r.arg(bool, 1), .pos_x_plus = r.arg(i32, 2), .pos_y_plus = r.arg(i32, 3), .pos_z_plus = r.arg(i32, 4), .chunk_index = r.arg(i32, 5) };
        } else if (r.is("doCompare")) {
            const sorter: mc.RenderSorter = .init(&viewer);
            try r.expect(i32, 0, sorter.doCompare(&renderers[0], &renderers[1]));
            try r.expect(i32, 1, sorter.compare(&renderers[1], &renderers[0]));
            try r.expect(i32, 2, sorter.compare(&renderers[0], &renderers[0]));
        } else if (r.is("getSpecialRendererForClass")) {
            const kind = tile_kinds[@intCast(r.arg(i32, 0))];
            var tile: TileEntity = .{ .kind = kind };
            try r.expect(i32, 0, rendererId(tiles.getSpecialRendererForClass(kind)));
            try r.expect(bool, 1, tiles.hasSpecialRenderer(&tile));
            try r.expect(i32, 2, rendererId(tiles.getSpecialRendererForEntity(&tile)));
        } else if (r.is("null")) {
            try r.expect(bool, 0, tiles.hasSpecialRenderer(null));
            try r.expect(i32, 1, rendererId(tiles.getSpecialRendererForEntity(null)));
        } else if (r.is("cacheActiveRenderInfo")) {
            const e = &viewer.base;
            e.prev_rotation_yaw = r.arg(f32, 1);
            e.rotation_yaw = r.arg(f32, 2);
            e.prev_rotation_pitch = r.arg(f32, 3);
            e.rotation_pitch = r.arg(f32, 4);
            e.pos_x = r.arg(f64, 5);
            e.pos_y = r.arg(f64, 6);
            e.pos_z = r.arg(f64, 7);
            e.last_tick_pos_x = r.arg(f64, 8);
            e.last_tick_pos_y = r.arg(f64, 9);
            e.last_tick_pos_z = r.arg(f64, 10);
            tiles.cacheActiveRenderInfo(if (r.arg(bool, 0)) &world else null, &engine, &font, &viewer, r.arg(f32, 11));
            try r.expect(f32, 0, tiles.player_yaw);
            try r.expect(f32, 1, tiles.player_pitch);
            try r.expect(f64, 2, tiles.player_x);
            try r.expect(f64, 3, tiles.player_y);
            try r.expect(f64, 4, tiles.player_z);
            try r.expect(bool, 5, tiles.getFontRenderer() == &font);
        } else if (r.is("renderTileEntity")) {
            TileEntityRenderer.static_player_x = r.arg(f64, 0);
            TileEntityRenderer.static_player_y = r.arg(f64, 1);
            TileEntityRenderer.static_player_z = r.arg(f64, 2);
            var tile: TileEntity = .{ .kind = tile_kinds[@intCast(r.arg(i32, 3))], .x_coord = r.arg(i32, 4), .y_coord = r.arg(i32, 5), .z_coord = r.arg(i32, 6) };
            tiles.renderTileEntity(&tile, r.arg(f32, 7));
            try takeLog(r, 0);
        } else if (r.is("renderTileEntityAt")) {
            var tile: TileEntity = .{ .kind = tile_kinds[@intCast(r.arg(i32, 0))], .x_coord = r.arg(i32, 1) };
            tiles.renderTileEntityAt(&tile, r.arg(f64, 2), r.arg(f64, 3), r.arg(f64, 4), r.arg(f32, 5));
            try takeLog(r, 0);
        } else if (r.is("bindTextureByName")) {
            const special = tiles.getSpecialRendererForClass(([_]TileEntity.Kind{ .sign, .mob_spawner, .piston })[@intCast(r.arg(i32, 0))]).?;
            special.bindTextureByName(r.args[1]["s:".len..]);
            try takeLog(r, 0);
            try r.expect(bool, 1, special.getFontRenderer() == &font);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
