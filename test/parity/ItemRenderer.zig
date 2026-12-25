const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const Block = mc.Block;
const Item = mc.Item;
const ItemStack = mc.ItemStack;
const Renderer = mc.ItemRenderer;
const Tessellator = mc.Tessellator;

const gpa = std.testing.allocator;

var log: std.ArrayList(u8) = .empty;
var seed: i32 = 0;
var light: f32 = 0;

fn print(comptime fmt: []const u8, args: anytype) void {
    log.print(gpa, fmt, args) catch @panic("OOM");
}

fn f(v: f32) u32 {
    return if (std.math.isNan(v)) 0x7fc00000 else @bitCast(v);
}

fn glSink(call: Renderer.GL11.GlCall) void {
    switch (call) {
        .enable => |c| print("e{d};", .{c}),
        .disable => |c| print("d{d};", .{c}),
        .push_matrix => print("P;", .{}),
        .pop_matrix => print("p;", .{}),
        .translatef => |v| print("t{x} {x} {x};", .{ f(v[0]), f(v[1]), f(v[2]) }),
        .scalef => |v| print("s{x} {x} {x};", .{ f(v[0]), f(v[1]), f(v[2]) }),
        .rotatef => |v| print("r{x} {x} {x} {x};", .{ f(v[0]), f(v[1]), f(v[2]), f(v[3]) }),
        .color4f => |v| print("C{x} {x} {x} {x};", .{ f(v[0]), f(v[1]), f(v[2]), f(v[3]) }),
        .normal3f => |v| print("n{x} {x} {x};", .{ f(v[0]), f(v[1]), f(v[2]) }),
        .blend_func => |v| print("B{d} {d};", .{ v[0], v[1] }),
        .bind_texture => |v| print("G{d} {d};", .{ v[0], v[1] }),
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
        .color4f => |v| print("C{x} {x} {x} {x};", .{ f(v[0]), f(v[1]), f(v[2]), f(v[3]) }),
        .translatef => |v| print("t{x} {x} {x};", .{ f(v[0]), f(v[1]), f(v[2]) }),
    }
}

fn getTexture(_: *mc.RenderEngine, name: []const u8) i32 {
    print("T{s};", .{name});
    return @intCast(name.len);
}

fn bindTexture(_: *mc.RenderEngine, texture: i32) void {
    print("K{d};", .{texture});
}

fn allocateTexture(_: *mc.RenderEngine, _: java.ImageIO.Image) i32 {
    return 0;
}

fn lights(on: bool) void {
    print("R{d};", .{@intFromBool(on)});
}

fn hand(_: *mc.EntityPlayer) void {
    print("H;", .{});
}

fn drawMap(data: *const mc.MapData) void {
    print("M{s};", .{data.base.name});
}

fn mix(x: i32, y: i32, z: i32) u32 {
    return @as(u32, @bitCast((x *% 73428767) ^ (y *% 912931) ^ (z *% 4299))) >> 3;
}

fn getBlockId(_: *anyopaque, x: i32, y: i32, z: i32) i32 {
    print("i{d} {d} {d};", .{ x, y, z });
    const ids = [_]i32{ 0, 0, 1, 8, 9, 20, 18, 0, 10, 2, 0, 9, 44, 0, 17, 0 };
    return if (seed == 0) 0 else ids[mix(x +% seed, y, z) & 15];
}

fn getBlockMetadata(_: *anyopaque, x: i32, y: i32, z: i32) i32 {
    print("m", .{});
    return @intCast(mix(z, x, y +% seed) & 7);
}

fn getLightBrightness(_: *anyopaque, x: i32, y: i32, z: i32) f32 {
    print("L{d} {d} {d};", .{ x, y, z });
    return light;
}

fn checkChunksExist(_: *anyopaque, _: i32, _: i32, _: i32, _: i32, _: i32, _: i32) bool {
    return true;
}

fn takeLog(r: *const fixture.Record, i: usize) !void {
    try r.expectHashBytes(i, log.items);
    log.clearRetainingCapacity();
}

test "items in hand and the screen overlays are drawn as in b1.7.3" {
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

    var vtable: mc.World.Hooks.VTable = undefined;
    vtable.getBlockId = getBlockId;
    vtable.getBlockMetadata = getBlockMetadata;
    vtable.getLightBrightness = getLightBrightness;
    vtable.checkChunksExist = checkChunksExist;
    var storage: mc.MapStorage = .init(gpa, std.testing.io, null);
    defer storage.deinit();
    for ([_][]const u8{ "map_0", "map_1", "map_2" }) |name| {
        const data: *mc.MapData = try .init(gpa, name);
        try storage.setData(name, &data.base);
    }
    var world: mc.World = .{ .rand = .init(0), .map_storage = &storage };
    world.hooks = .{ .ptr = &world, .vtable = &vtable };

    const engine_hooks: mc.RenderEngine.Hooks = .{ .getTexture = getTexture, .bindTexture = bindTexture, .allocateAndSetupTexture = allocateTexture };

    Renderer.GL11.sink = glSink;
    Tessellator.GL11.sink = drawSink;
    mc.RenderHelper.hook = lights;
    Renderer.draw_first_person_hand = hand;
    Renderer.draw_map_hook = drawMap;
    defer {
        Renderer.GL11.sink = null;
        Tessellator.GL11.sink = null;
        mc.RenderHelper.hook = null;
        Renderer.draw_first_person_hand = null;
        Renderer.draw_map_hook = null;
    }

    var player: mc.EntityPlayer = .{};
    const living = &player.base;
    const entity = &living.base;
    entity.gpa = gpa;
    entity.world_obj = &world;
    try entity.data_watcher.addObject(gpa, 0, .{ .byte = 0 });
    defer entity.data_watcher.deinit(gpa);
    var fish: mc.EntityFish = undefined;

    var settings: mc.GameSettings = .initEmpty();
    var game: mc.Minecraft = .{};
    game.the_world = &world;
    game.the_player = &player;
    game.game_settings = &settings;
    game.render_engine = .{ .hooks = &engine_hooks };

    var renderer: Renderer = undefined;

    var apple: Item = undefined;
    var sword: Item = undefined;
    var rod: mc.ItemFishingRod = undefined;
    var map: mc.ItemMap = undefined;
    var sapling: mc.ItemSapling = undefined;
    var block_items: [16]mc.ItemBlock = undefined;
    var block_count: usize = 0;
    var pool: [8]ItemStack = undefined;
    var held: ItemStack = undefined;

    var it = fixture.iter(@embedFile("fixtures/ItemRenderer.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("<init>")) {
            renderer = .init(&game);
            try r.expect(i32, 0, renderer.field_20099_f);
            try r.expect(f32, 1, renderer.equipped_progress);
            log.clearRetainingCapacity();
        } else if (r.is("item")) {
            const id = r.arg(i32, 0);
            const item: *Item = switch (id) {
                260 => blk: {
                    apple.init(.plain, id - 256);
                    break :blk &apple;
                },
                276 => blk: {
                    sword.init(.plain, id - 256);
                    break :blk &sword;
                },
                346 => blk: {
                    rod.init(id - 256);
                    break :blk &rod.base;
                },
                358 => blk: {
                    map.init(id - 256);
                    break :blk &map.base.base;
                },
                6 => blk: {
                    sapling.init(id - 256);
                    break :blk &sapling.base.base;
                },
                else => blk: {
                    const b = &block_items[block_count];
                    block_count += 1;
                    b.init(id - 256);
                    break :blk &b.base;
                },
            };
            if (id >= 256) _ = item.setIconIndex(r.ret(i32, 0));
            try r.expect(i32, 0, item.getIconFromDamage(0));
            log.clearRetainingCapacity();
        } else if (r.is("renderItem")) {
            var stack: ItemStack = .init(r.arg(i32, 0), 1, r.arg(i32, 1));
            light = r.arg(f32, 2);
            entity.entity_brightness = 0;
            player.fish_entity = if (r.arg(bool, 3)) &fish else null;
            renderer.renderItem(living, &stack);
            try takeLog(r, 0);
        } else if (r.is("first")) {
            player.fish_entity = null;
            renderer.prev_equipped_progress = r.arg(f32, 0);
            renderer.equipped_progress = r.arg(f32, 1);
            entity.prev_rotation_pitch = r.arg(f32, 3);
            entity.rotation_pitch = r.arg(f32, 4);
            entity.prev_rotation_yaw = r.arg(f32, 5);
            entity.rotation_yaw = r.arg(f32, 6);
            entity.pos_x = r.arg(f64, 7);
            entity.pos_y = r.arg(f64, 8);
            entity.pos_z = r.arg(f64, 9);
            living.prev_swing_progress = r.arg(f32, 10);
            living.swing_progress = r.arg(f32, 11);
            const id = r.arg(i32, 12);
            if (id >= 0) held = .init(id, 1, r.arg(i32, 13));
            renderer.item_to_render = if (id < 0) null else &held;
            entity.skin_url = if (r.arg(bool, 14)) "http://skin" else null;
            light = r.arg(f32, 15);
            entity.entity_brightness = r.arg(f32, 16);
            renderer.renderItemInFirstPerson(r.arg(f32, 2));
            try takeLog(r, 0);
        } else if (r.is("overlays")) {
            entity.pos_x = r.arg(f64, 1);
            entity.pos_y = r.arg(f64, 2);
            entity.pos_z = r.arg(f64, 3);
            entity.width = r.arg(f32, 4);
            entity.height = r.arg(f32, 5);
            player.sleeping = r.arg(bool, 6);
            entity.fire = r.arg(i32, 7);
            seed = r.arg(i32, 8);
            light = r.arg(f32, 9);
            entity.rotation_yaw = r.arg(f32, 10);
            entity.rotation_pitch = r.arg(f32, 11);
            entity.entity_brightness = 0;
            renderer.renderOverlays(r.arg(f32, 0));
            try takeLog(r, 0);
        } else if (r.is("stack")) {
            pool[@intCast(r.arg(i32, 0))] = .init(r.arg(i32, 1), 1, r.arg(i32, 2));
            renderer.item_to_render = null;
            renderer.equipped_progress = 0;
            renderer.field_20099_f = -1;
        } else if (r.is("updateEquippedItem")) {
            const slot = r.arg(i32, 0);
            const pick = r.arg(i32, 1);
            player.inventory.current_item = slot;
            player.inventory.main_inventory[@intCast(slot)] = if (pick < 0) null else &pool[@intCast(pick)];
            renderer.updateEquippedItem();
            try r.expect(f32, 0, renderer.prev_equipped_progress);
            try r.expect(f32, 1, renderer.equipped_progress);
            var index: i32 = -1;
            for (&pool, 0..) |*stack, i| {
                if (renderer.item_to_render == stack) index = @intCast(i);
            }
            try r.expect(i32, 2, index);
            try r.expect(i32, 3, renderer.field_20099_f);
        } else if (r.is("func_9449_b")) {
            renderer.func_9449_b();
            try r.expect(f32, 0, renderer.equipped_progress);
        } else if (r.is("func_9450_c")) {
            renderer.func_9450_c();
            try r.expect(f32, 0, renderer.equipped_progress);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
