const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Block = mc.Block;
const Item = mc.Item;
const Entity = mc.Entity;
const EntityLiving = mc.EntityLiving;
const ModelBase = mc.ModelBase;
const Render = mc.Render;
const RenderItem = mc.RenderItem;
const RenderLiving = mc.RenderLiving;
const Tessellator = mc.Tessellator;

const gpa = std.testing.allocator;

var log: std.ArrayList(u8) = .empty;
var light: f32 = 0;
var passes: i32 = 0;
var tint: i32 = 0;
var models: [2]ModelBase = undefined;

fn print(comptime fmt: []const u8, args: anytype) void {
    log.print(gpa, fmt, args) catch @panic("OOM");
}

fn f(v: f32) u32 {
    return if (std.math.isNan(v)) 0x7fc00000 else @bitCast(v);
}

fn triple(tag: u8, v: [3]f32) void {
    print("{c}{x} {x} {x};", .{ tag, f(v[0]), f(v[1]), f(v[2]) });
}

fn quad(tag: u8, v: [4]f32) void {
    print("{c}{x} {x} {x} {x};", .{ tag, f(v[0]), f(v[1]), f(v[2]), f(v[3]) });
}

fn glSink(call: Render.GL11.Call) void {
    switch (call) {
        .enable => |c| print("e{d};", .{c}),
        .disable => |c| print("d{d};", .{c}),
        .push_matrix => print("P;", .{}),
        .pop_matrix => print("p;", .{}),
        .translatef => |v| triple('t', v),
        .scalef => |v| triple('s', v),
        .rotatef => |v| quad('r', v),
        .color3f => |v| triple('c', v),
        .color4f => |v| quad('C', v),
        .blend_func => |v| print("B{d} {d};", .{ v[0], v[1] }),
        .depth_mask => |v| print("M{d};", .{@intFromBool(v)}),
        .depth_func => |v| print("F{d};", .{v}),
        .normal3f => |v| triple('n', v),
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
        .color4f => |v| quad('C', v),
        .translatef => |v| triple('t', v),
    }
}

fn getTexture(_: *mc.RenderEngine, name: []const u8) i32 {
    print("T{s};", .{name});
    return @intCast(name.len);
}

fn bindTexture(_: *mc.RenderEngine, texture: i32) void {
    print("b{d};", .{texture});
}

fn getLightBrightness(_: *anyopaque, _: i32, _: i32, _: i32) f32 {
    return light;
}

fn checkChunksExist(_: *anyopaque, _: i32, _: i32, _: i32, _: i32, _: i32, _: i32) bool {
    return true;
}

fn measure(text: []const u8) i32 {
    return @as(i32, @intCast(text.len)) * 7 - 2;
}

fn drawText(text: []const u8, x: i32, y: i32, color: i32, shadow: bool) void {
    print("S{s} {d} {d} {d} {d};", .{ text, x, y, color, @intFromBool(shadow) });
}

fn modelState(tag: u8, model: *ModelBase) void {
    print("{c}{d} {x} {d}", .{ tag, @intFromBool(model == &models[1]), f(model.on_ground), @intFromBool(model.is_riding) });
}

fn modelRender(model: *ModelBase, v: [6]f32) void {
    modelState('m', model);
    for (v) |a| print(" {x}", .{f(a)});
    print(";", .{});
}

fn modelAnimate(model: *ModelBase, _: *EntityLiving, v: [3]f32) void {
    modelState('a', model);
    for (v) |a| print(" {x}", .{f(a)});
    print(";", .{});
}

fn shouldRenderPass(_: *RenderLiving, _: *EntityLiving, pass: i32, _: f32) bool {
    print("q{d};", .{pass});
    return (java.int.ishr(passes, pass) & 1) != 0;
}

fn getColorMultiplier(_: *RenderLiving, _: *EntityLiving, brightness: f32, _: f32) i32 {
    print("k{x};", .{f(brightness)});
    return tint;
}

fn takeLog(r: *const fixture.Record, i: usize) !void {
    try r.expectHashBytes(i, log.items);
    log.clearRetainingCapacity();
}

test "dropped and inventory items and living entities are drawn as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    defer log.deinit(gpa);
    // Later tests hash the shared buffer, unused slots included.
    defer @memset(Tessellator.instance.raw_buffer, 0);

    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify, Item.itemsList };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify, Item.itemsList = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.opaqueCubeLookup = @splat(false);
    Block.lightOpacity = @splat(0);
    Block.canBlockGrass = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    Item.itemsList = @splat(null);
    mc.Material.clinit();
    mc.Blocks.clinit();

    var block_items: [10]mc.ItemBlock = undefined;
    for (&block_items, [_]i32{ 1, 44, 53, 81, 85, 92, 96, 86, 50, 27 }) |*item, id| item.init(id - 256);
    var sapling: mc.ItemSapling = undefined;
    sapling.init(6 - 256);
    var leaves: mc.ItemLeaves = undefined;
    leaves.init(18 - 256);
    var plain: [4]Item = undefined;
    var plain_count: usize = 0;

    var vtable: mc.World.Hooks.VTable = undefined;
    vtable.getLightBrightness = getLightBrightness;
    vtable.checkChunksExist = checkChunksExist;
    var world: mc.World = .{ .rand = .init(0) };
    world.hooks = .{ .ptr = &world, .vtable = &vtable };

    const engine_hooks: mc.RenderEngine.Hooks = .{ .getTexture = getTexture, .bindTexture = bindTexture };
    var engine: mc.RenderEngine = .{ .hooks = &engine_hooks };
    var options: mc.GameSettings = .initEmpty();
    var font: mc.FontRenderer = .{ .measure = measure, .draw = drawText };
    var manager: Render.RenderManager = .{ .render_engine = &engine, .options = &options, .world_obj = &world, .font_renderer = &font };

    Render.GL11.sink = glSink;
    defer Render.GL11.sink = null;
    Tessellator.GL11.sink = drawSink;
    defer Tessellator.GL11.sink = null;

    var items: RenderItem = .init();
    items.base.setRenderManager(&manager);

    const model_hooks: ModelBase.Hooks = .{ .render = modelRender, .setLivingAnimations = modelAnimate };
    for (&models) |*m| {
        m.* = .init(.plain);
        m.hooks = &model_hooks;
    }
    const living_hooks: RenderLiving.Hooks = .{ .shouldRenderPass = shouldRenderPass, .getColorMultiplier = getColorMultiplier };
    var renderer: RenderLiving = .init(&models[0], 0.5);
    renderer.hooks = &living_hooks;
    renderer.setRenderPassModel(&models[1]);
    renderer.base.setRenderManager(&manager);

    const saved_game = mc.Minecraft.the_minecraft;
    defer mc.Minecraft.the_minecraft = saved_game;
    var game: mc.Minecraft = .{};
    game.game_settings = &options;
    mc.Minecraft.the_minecraft = &game;

    var dropped: mc.EntityItem = .{ .base = .{} };
    dropped.base.init(.item, &world);
    defer dropped.base.deinit();
    var living: EntityLiving = .{};
    living.base.init(.living, &world);
    defer living.base.deinit();
    var viewer: EntityLiving = .{};
    viewer.base.init(.living, &world);
    defer viewer.base.deinit();
    var mount: Entity = .{};
    living.texture = "/mob/pig.png";

    var it = fixture.iter(@embedFile("fixtures/RenderItem.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("item")) {
            const item = &plain[plain_count];
            plain_count += 1;
            item.init(.plain, r.arg(i32, 0) - 256);
            _ = item.setIconIndex(r.arg(i32, 1));
            _ = item.setMaxDamage(r.arg(i32, 2));
        } else if (r.is("doRender")) {
            dropped.item = .init(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
            dropped.age = r.arg(i32, 3);
            dropped.field_804_d = r.arg(f32, 4);
            light = r.arg(f32, 5);
            manager.player_view_y = r.arg(f32, 6);
            items.field_27004_a = r.arg(bool, 11);
            oop.virtual(Render, "doRender", &items.base, .{ &dropped.base, r.arg(f64, 7), r.arg(f64, 8), r.arg(f64, 9), 0.0, r.arg(f32, 10) });
            try takeLog(r, 0);
        } else if (r.is("drawItemIntoGui")) {
            items.field_27004_a = r.arg(bool, 5);
            items.drawItemIntoGui(&font, &engine, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4));
            try takeLog(r, 0);
        } else if (r.is("renderItemIntoGUI") or r.is("renderItemOverlayIntoGUI")) {
            items.field_27004_a = true;
            var stack: mc.ItemStack = .init(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
            const given: ?*mc.ItemStack = if (stack.item_id < 0) null else &stack;
            if (r.is("renderItemIntoGUI")) {
                items.renderItemIntoGUI(&font, &engine, given, r.arg(i32, 3), r.arg(i32, 4));
            } else {
                items.renderItemOverlayIntoGUI(&font, &engine, given, r.arg(i32, 3), r.arg(i32, 4));
            }
            try takeLog(r, 0);
        } else if (r.is("renderTexturedQuad")) {
            items.renderTexturedQuad(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5));
            try takeLog(r, 0);
        } else if (r.is("living")) {
            try std.testing.expectEqual(r.arg(f32, 0), renderer.base.shadow_size);
        } else if (r.is("entity")) {
            living.prev_render_yaw_offset = r.arg(f32, 0);
            living.render_yaw_offset = r.arg(f32, 1);
            living.base.prev_rotation_yaw = r.arg(f32, 2);
            living.base.rotation_yaw = r.arg(f32, 3);
            living.base.prev_rotation_pitch = r.arg(f32, 4);
            living.base.rotation_pitch = r.arg(f32, 5);
            living.base.ticks_existed = r.arg(i32, 6);
            living.field_705_q = r.arg(f32, 7);
            living.field_704_r = r.arg(f32, 8);
            living.field_703_s = r.arg(f32, 9);
            living.prev_swing_progress = r.arg(f32, 10);
            living.swing_progress = r.arg(f32, 11);
            living.hurt_time = r.arg(i32, 12);
            living.death_time = r.arg(i32, 13);
            living.base.entity_id = r.arg(i32, 14);
            living.base.riding_entity = if (r.arg(bool, 15)) &mount else null;
            light = r.arg(f32, 16);
        } else if (r.is("doRenderLiving")) {
            passes = r.arg(i32, 0);
            tint = r.arg(i32, 1);
            options.show_debug_info = r.arg(bool, 2);
            viewer.base.pos_x = r.arg(f64, 3);
            manager.living_player = &viewer;
            manager.player_view_x = r.arg(f32, 4);
            manager.player_view_y = r.arg(f32, 5);
            oop.virtual(Render, "doRender", &renderer.base, .{ &living.base, r.arg(f64, 6), r.arg(f64, 7), r.arg(f64, 8), 0.0, r.arg(f32, 9) });
            try takeLog(r, 0);
        } else if (r.is("renderLivingLabel")) {
            viewer.base.pos_x = r.arg(f64, 1);
            manager.living_player = &viewer;
            manager.player_view_x = r.arg(f32, 2);
            manager.player_view_y = r.arg(f32, 3);
            living.base.riding_entity = null;
            renderer.renderLivingLabel(&living, r.args[0]["s:".len..], r.arg(f64, 4), r.arg(f64, 5), r.arg(f64, 6), 64);
            try takeLog(r, 0);
        } else if (r.is("plain")) {
            var bare: RenderLiving = .init(&models[0], 0.5);
            bare.base.setRenderManager(&manager);
            var mob: EntityLiving = .{};
            mob.base.init(.living, &world);
            defer mob.base.deinit();
            mob.texture = "/mob/pig.png";
            mob.hurt_time = r.arg(i32, 0);
            mob.death_time = r.arg(i32, 1);
            light = r.arg(f32, 2);
            options.show_debug_info = false;
            oop.virtual(Render, "doRender", &bare.base, .{ &mob.base, 1.0, 2.0, 3.0, 0.0, r.arg(f32, 3) });
            try takeLog(r, 0);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
