const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Block = mc.Block;
const Entity = mc.Entity;
const Render = mc.Render;
const RenderManager = mc.Render.RenderManager;
const Tessellator = mc.Tessellator;

const gpa = std.testing.allocator;

var log: std.ArrayList(u8) = .empty;
var world_log = false;
var block_id: i32 = 0;
var block_meta: i32 = 0;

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
        .depth_func => |v| print("F{d};", .{v}),
        .depth_mask => |v| print("M{d};", .{@intFromBool(v)}),
        .normal3f => |v| print("n{x} {x} {x};", .{ f(v[0]), f(v[1]), f(v[2]) }),
        .shade_model => |v| print("H{d};", .{v}),
        .matrix_mode, .load_identity => unreachable,
    }
}

fn modelSink(call: mc.ModelRenderer.GL11.Call) void {
    switch (call) {
        .call_list => |i| print("L{d};", .{i}),
        else => unreachable,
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

fn lighting(enabled: bool) void {
    print("J{d};", .{@intFromBool(enabled)});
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
    if (world_log) {
        print("i{d} {d} {d};", .{ x, y, z });
        return block_id;
    }
    const ids = [_]i32{ 0, 1, 44, 50, 4, 20, 1, 0 };
    return ids[mix(x, y, z) & 7];
}

fn getBlockMetadata(_: *anyopaque, x: i32, y: i32, z: i32) i32 {
    if (world_log) {
        print("m{d} {d} {d};", .{ x, y, z });
        return block_meta;
    }
    return @intCast((mix(z, y, x) >> 4) & 3);
}

fn getLightBrightness(_: *anyopaque, x: i32, y: i32, z: i32) f32 {
    if (world_log) print("L{d} {d} {d};", .{ x, y, z });
    return @as(f32, @floatFromInt(mix(y, z, x) % 17)) / 16.0;
}

fn getBrightness(_: *anyopaque, x: i32, y: i32, z: i32, min: i32) f32 {
    return @as(f32, @floatFromInt(@max(@as(i32, @intCast(mix(z, x, y) % 16)), min))) / 15.0;
}

fn getBlockTileEntity(_: *anyopaque, _: i32, _: i32, _: i32) ?*mc.TileEntity {
    return null;
}

fn measure(text: []const u8) i32 {
    return @as(i32, @intCast(text.len)) * 7 - 2;
}

fn drawText(text: []const u8, x: i32, y: i32, color: i32, shadow: bool) void {
    print("S{s} {d} {d} {d} {d};", .{ text, x, y, color, @intFromBool(shadow) });
}

fn managerSink(call: RenderManager.ManagerCall) void {
    switch (call) {
        .render_entity_with_pos_yaw => |a| {
            const e = a.entity;
            print("E{s} {d} {x} {x} {x} {x} {x} {x} {x} {x} {x};", .{ e.getEntityString().?, @intFromBool(e.world_obj != null), d(e.pos_x), d(e.pos_y), d(e.pos_z), f(e.rotation_yaw), d(a.x), d(a.y), d(a.z), f(a.yaw), f(a.partial) });
        },
        else => unreachable,
    }
}

fn takeLog(r: *const fixture.Record, i: usize) !void {
    try r.expectHashBytes(i, log.items);
    log.clearRetainingCapacity();
}

fn destroy(entity: *Entity) void {
    switch (entity.kind) {
        inline .pig, .zombie, .skeleton, .spider, .creeper, .chicken, .slime, .mob => |k| oop.cast(k.Type(), entity).destroy(),
        else => unreachable,
    }
}

test "paintings, thrown balls, signs, spawners and moving pistons are drawn as in b1.7.3" {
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
    vtable.getBlockMetadata = getBlockMetadata;
    vtable.getLightBrightness = getLightBrightness;
    vtable.getBrightness = getBrightness;
    vtable.getBlockTileEntity = getBlockTileEntity;
    var world: mc.World = .{ .gpa = gpa, .rand = .init(0) };
    world.hooks = .{ .ptr = &world, .vtable = &vtable };

    const engine_hooks: mc.RenderEngine.Hooks = .{ .getTexture = getTexture, .bindTexture = bindTexture };
    var engine: mc.RenderEngine = .{ .hooks = &engine_hooks };
    var options: mc.GameSettings = .initEmpty();
    var font: mc.FontRenderer = .{ .measure = measure, .draw = drawText };
    var manager: RenderManager = .{ .render_engine = &engine, .options = &options, .world_obj = &world };

    Render.GL11.sink = glSink;
    defer Render.GL11.sink = null;
    Tessellator.GL11.sink = drawSink;
    defer Tessellator.GL11.sink = null;
    mc.ModelRenderer.GL11.sink = modelSink;
    defer mc.ModelRenderer.GL11.sink = null;
    mc.RenderHelper.hook = lighting;
    defer mc.RenderHelper.hook = null;
    RenderManager.sink = managerSink;
    defer RenderManager.sink = null;

    const saved_game = mc.Minecraft.the_minecraft;
    defer mc.Minecraft.the_minecraft = saved_game;
    var game: mc.Minecraft = .{};
    game.game_settings = &options;
    mc.Minecraft.the_minecraft = &game;

    var tiles: mc.TileEntityRenderer = .{};
    tiles.render_engine = &engine;
    tiles.font_renderer = &font;

    var painter: mc.RenderPainting = .init();
    painter.base.setRenderManager(&manager);
    var painting: mc.EntityPainting = .{ .base = .{ .kind = .painting } };

    var signs: mc.TileEntitySignRenderer = .init(gpa);
    signs.base.setTileEntityRenderer(&tiles);
    for ([_]*mc.ModelRenderer{ &signs.sign_model.sign_board, &signs.sign_model.sign_stick }, 5..) |part, list| {
        part.compiled = true;
        part.display_list = @intCast(list);
    }
    const sign = try mc.TileEntitySign.init(gpa);
    defer gpa.destroy(sign);
    sign.base.world_obj = &world;

    var spawners: mc.TileEntityMobSpawnerRenderer = .init();
    spawners.gpa = gpa;
    defer {
        var made = spawners.entity_hash_map.iterator();
        while (made.next()) |entry| {
            destroy(entry.value_ptr.*);
            gpa.free(entry.key_ptr.*);
        }
        spawners.entity_hash_map.deinit(gpa);
    }
    const spawner = try mc.TileEntityMobSpawner.init(gpa);
    defer gpa.destroy(spawner);
    spawner.base.world_obj = &world;
    var owns_mob_id = false;
    defer if (owns_mob_id) gpa.free(spawner.mob_id);

    var pistons: mc.TileEntityRendererPiston = .init();
    pistons.base.setTileEntityRenderer(&tiles);
    pistons.func_31069_a(&world);

    var it = fixture.iter(@embedFile("fixtures/RenderPainting.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        world_log = r.is("painting") or r.is("sign");
        if (r.is("painting")) {
            painting.art = @fromBackingInt(@intCast(r.arg(i32, 0)));
            painting.direction = r.arg(i32, 1);
            painting.base.pos_x = r.arg(f64, 2);
            painting.base.pos_y = r.arg(f64, 3);
            painting.base.pos_z = r.arg(f64, 4);
            oop.virtual(Render, "doRender", &painter.base, .{ &painting.base, r.arg(f64, 5), r.arg(f64, 6), r.arg(f64, 7), r.arg(f32, 8), r.arg(f32, 9) });
        } else if (r.is("snowball")) {
            var ball: mc.RenderSnowball = .init(r.arg(i32, 0));
            ball.base.setRenderManager(&manager);
            manager.player_view_y = r.arg(f32, 1);
            manager.player_view_x = r.arg(f32, 2);
            oop.virtual(Render, "doRender", &ball.base, .{ &painting.base, r.arg(f64, 3), r.arg(f64, 4), r.arg(f64, 5), 0.0, 0.0 });
        } else if (r.is("sign")) {
            block_id = r.arg(i32, 0);
            block_meta = r.arg(i32, 1);
            sign.base.x_coord = r.arg(i32, 2);
            sign.base.y_coord = r.arg(i32, 3);
            sign.base.z_coord = r.arg(i32, 4);
            for (&sign.sign_text, 5..) |*line, i| line.* = r.args[i]["s:".len..];
            sign.line_being_edited = r.arg(i32, 9);
            oop.virtual(mc.TileEntitySpecialRenderer, "renderTileEntityAt", &signs.base, .{ &sign.base, r.arg(f64, 10), r.arg(f64, 11), r.arg(f64, 12), r.arg(f32, 13) });
        } else if (r.is("spawner")) {
            if (owns_mob_id) gpa.free(spawner.mob_id);
            spawner.setMobID(r.args[0]["s:".len..]);
            owns_mob_id = true;
            spawner.yaw = r.arg(f64, 1);
            spawner.yaw2 = r.arg(f64, 2);
            oop.virtual(mc.TileEntitySpecialRenderer, "renderTileEntityAt", &spawners.base, .{ &spawner.base, r.arg(f64, 3), r.arg(f64, 4), r.arg(f64, 5), r.arg(f32, 6) });
        } else if (r.is("piston")) {
            var piston = mc.TileEntityPiston.initExtended(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(bool, 3), r.arg(bool, 4));
            piston.base.x_coord = r.arg(i32, 5);
            piston.base.y_coord = r.arg(i32, 6);
            piston.base.z_coord = r.arg(i32, 7);
            piston.field_31022_k = r.arg(f32, 8);
            piston.field_31020_l = r.arg(f32, 9);
            options.ambient_occlusion = r.arg(bool, 10);
            oop.virtual(mc.TileEntitySpecialRenderer, "renderTileEntityAt", &pistons.base, .{ &piston.base, r.arg(f64, 11), r.arg(f64, 12), r.arg(f64, 13), r.arg(f32, 14) });
        } else {
            try cov.skip(gpa, &rec);
            continue;
        }
        try takeLog(r, 0);
    }
    try cov.finish();
}
