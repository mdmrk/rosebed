const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Block = mc.Block;
const Item = mc.Item;
const Entity = mc.Entity;
const Render = mc.Render;
const RenderManager = mc.RenderManager;
const Tessellator = mc.Tessellator;
const ModelRenderer = mc.ModelRenderer;

const gpa = std.testing.allocator;

var log: std.ArrayList(u8) = .empty;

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
        .depth_func => unreachable,
        .depth_mask => |v| print("M{d};", .{@intFromBool(v)}),
        .normal3f => |v| triple('n', v),
        .shade_model, .matrix_mode, .load_identity => unreachable,
    }
}

fn modelSink(call: ModelRenderer.GL11.Call) void {
    switch (call) {
        .call_list => |i| print("L{d};", .{i}),
        .push_matrix => print("P;", .{}),
        .pop_matrix => print("p;", .{}),
        .translatef => |v| triple('t', v),
        .rotatef => |v| quad('r', v),
        .color3f => |v| triple('c', v),
        .new_list, .end_list => unreachable,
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

const solid = [8]i32{ 0, 1, 44, 50, 92, 1, 1, 44 };
const rails = [8]i32{ 66, 66, 27, 28, 0, 1, 66, 66 };
const beds = [8]i32{ 26, 26, 0, 1, 26, 26, 2, 26 };
var ids: [8]i32 = solid;

fn mix(x: i32, y: i32, z: i32) u32 {
    return @as(u32, @bitCast((x *% 73428767) ^ (y *% 912931) ^ (z *% 4299))) >> 3;
}

fn getBlockId(_: *anyopaque, x: i32, y: i32, z: i32) i32 {
    print("i{d} {d} {d};", .{ x, y, z });
    return ids[mix(x, y, z) & 7];
}

fn getBlockMetadata(_: *anyopaque, x: i32, y: i32, z: i32) i32 {
    print("m", .{});
    const m = mix(y, x, z);
    return @intCast(if (ids[mix(x, y, z) & 7] == 66) m % 10 else m % 6);
}

fn getBlockLightValue(_: *anyopaque, x: i32, y: i32, z: i32) i32 {
    print("l", .{});
    return @intCast(mix(z, x, y) % 16);
}

fn getLightBrightness(_: *anyopaque, x: i32, y: i32, z: i32) f32 {
    print("B{d} {d} {d};", .{ x, y, z });
    return @as(f32, @floatFromInt(mix(y, z, x) % 17)) / 16.0;
}

fn getBrightness(_: *anyopaque, x: i32, y: i32, z: i32, min: i32) f32 {
    print("G{d} {d} {d} {d};", .{ x, y, z, min });
    return @as(f32, @floatFromInt(mix(z, y, x) % 17)) / 16.0;
}

fn checkChunksExist(_: *anyopaque, a: i32, b: i32, c: i32, d: i32, e: i32, g: i32) bool {
    print("K{d} {d} {d} {d} {d} {d};", .{ a, b, c, d, e, g });
    return (mix(a, b, c) & 3) != 0;
}

// The order the fixtures number the entity classes in.
const classes = [_]Entity.Kind{ .plain, .item, .falling_sand, .tnt_primed, .player, .player_sp, .player_client_mp, .other_player_mp, .boat, .fish, .living, .fireball, .arrow, .snowball, .egg, .minecart, .painting, .creature, .flying, .slime, .lightning_bolt, .mob, .giant_zombie, .ghast, .chicken, .cow, .sheep, .wolf, .creeper, .skeleton, .spider, .squid, .pig, .pig_zombie, .zombie };

const drawn = [_]Entity.Kind{ .plain, .arrow, .boat, .falling_sand, .lightning_bolt, .fireball, .fish, .minecart, .tnt_primed };

const ported = [_]struct { name: []const u8, kind: Render.Kind }{
    .{ .name = "RenderEntity", .kind = .render_entity },
    .{ .name = "RenderArrow", .kind = .render_arrow },
    .{ .name = "RenderPainting", .kind = .render_painting },
    .{ .name = "RenderSnowball", .kind = .render_snowball },
    .{ .name = "RenderBoat", .kind = .render_boat },
    .{ .name = "RenderFallingSand", .kind = .render_falling_sand },
    .{ .name = "RenderLightningBolt", .kind = .render_lightning_bolt },
    .{ .name = "RenderFireball", .kind = .render_fireball },
    .{ .name = "RenderFish", .kind = .render_fish },
    .{ .name = "RenderMinecart", .kind = .render_minecart },
    .{ .name = "RenderTNTPrimed", .kind = .render_tnt_primed },
    .{ .name = "RenderLiving", .kind = .render_living },
    .{ .name = "RenderItem", .kind = .render_item },
    .{ .name = "RenderBiped", .kind = .render_biped },
    .{ .name = "RenderChicken", .kind = .render_chicken },
    .{ .name = "RenderCow", .kind = .render_cow },
    .{ .name = "RenderCreeper", .kind = .render_creeper },
    .{ .name = "RenderGhast", .kind = .render_ghast },
    .{ .name = "RenderGiantZombie", .kind = .render_giant_zombie },
    .{ .name = "RenderPig", .kind = .render_pig },
    .{ .name = "RenderPlayer", .kind = .render_player },
    .{ .name = "RenderSheep", .kind = .render_sheep },
    .{ .name = "RenderSlime", .kind = .render_slime },
    .{ .name = "RenderSpider", .kind = .render_spider },
    .{ .name = "RenderSquid", .kind = .render_squid },
    .{ .name = "RenderWolf", .kind = .render_wolf },
};

const Entities = struct {
    plain: Entity = .{},
    arrow: mc.EntityArrow = .{ .base = .{} },
    boat: mc.EntityBoat = .{ .base = .{} },
    sand: mc.EntityFallingSand = .{ .base = .{} },
    bolt: mc.EntityLightningBolt = .{ .base = .{ .base = .{} } },
    fireball: mc.EntityFireball = .{ .base = .{} },
    fish: mc.EntityFish = .{ .base = .{} },
    cart: mc.EntityMinecart = .{ .base = .{} },
    tnt: mc.EntityTNTPrimed = .{ .base = .{} },

    fn all(self: *Entities) [drawn.len]*Entity {
        return .{ &self.plain, &self.arrow.base, &self.boat.base, &self.sand.base, oop.cast(Entity, &self.bolt), &self.fireball.base, &self.fish.base, &self.cart.base, &self.tnt.base };
    }
};

fn takeLog(r: *const fixture.Record, i: usize) !void {
    try r.expectHashBytes(i, log.items);
    log.clearRetainingCapacity();
}

fn place(r: *const fixture.Record, e: *Entity, first: usize) void {
    e.pos_x = r.arg(f64, first);
    e.pos_y = r.arg(f64, first + 1);
    e.pos_z = r.arg(f64, first + 2);
}

test "the render manager and the entity renderers of b1.7.3 issue the same calls" {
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
    var snowball: mc.ItemSnowball = undefined;
    snowball.init(76);
    _ = snowball.base.setIconCoord(14, 0);
    var egg: mc.ItemEgg = undefined;
    egg.init(88);
    _ = egg.base.setIconCoord(12, 0);

    const saved_pos = .{ RenderManager.render_pos_x, RenderManager.render_pos_y, RenderManager.render_pos_z };
    defer RenderManager.render_pos_x, RenderManager.render_pos_y, RenderManager.render_pos_z = saved_pos;

    var vtable: mc.World.Hooks.VTable = undefined;
    vtable.getBlockId = getBlockId;
    vtable.getBlockMetadata = getBlockMetadata;
    vtable.getBlockLightValue = getBlockLightValue;
    vtable.getLightBrightness = getLightBrightness;
    vtable.getBrightness = getBrightness;
    vtable.checkChunksExist = checkChunksExist;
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
    ModelRenderer.GL11.sink = modelSink;
    defer ModelRenderer.GL11.sink = null;

    var manager: RenderManager = .{};
    manager.init(gpa);
    defer manager.deinit();

    const boat_renderer = oop.cast(mc.RenderBoat, manager.getEntityClassRenderObject(.boat).?);
    for (&boat_renderer.model_boat.boat_sides, 0..) |*side, i| {
        side.compiled = true;
        side.display_list = @intCast(1 + i);
    }
    const cart_renderer = oop.cast(mc.RenderMinecart, manager.getEntityClassRenderObject(.minecart).?);
    for (&cart_renderer.model_minecart.side_models, 0..) |*side, i| {
        side.compiled = true;
        side.display_list = @intCast(10 + i);
    }

    var entities: Entities = .{};
    for (entities.all(), drawn) |e, kind| e.init(kind, &world);
    defer for (entities.all()) |e| e.deinit();
    var angler: mc.EntityPlayer = .{};
    angler.base.base.init(.player, &world);
    defer angler.base.base.deinit();

    var living: mc.EntityLiving = .{};
    var sleeper: mc.EntityPlayer = .{};
    var viewer: *mc.EntityLiving = &living;
    var found: [classes.len]*Render = undefined;
    var current: usize = 0;

    var it = fixture.iter(@embedFile("fixtures/RenderManager.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("lookup")) {
            const i: usize = @intCast(r.arg(i32, 0));
            found[i] = manager.getEntityClassRenderObject(classes[i]).?;
            var first: usize = 0;
            while (found[first] != found[i]) first += 1;
            try r.expect(i32, 0, @intCast(first));
            const name = r.rets[1]["s:".len..];
            for (ported) |p| {
                if (std.mem.eql(u8, p.name, name)) {
                    try std.testing.expectEqual(p.kind, found[i].kind);
                    try r.expect(f32, 2, found[i].shadow_size);
                }
            }
            try r.expect(bool, 3, found[i].render_manager == &manager);
        } else if (r.is("viewer")) {
            ids = beds;
            viewer = if (r.arg(bool, 0)) &sleeper.base else &living;
            sleeper.sleeping = r.arg(bool, 1);
            const e = &viewer.base;
            place(r, e, 2);
            e.last_tick_pos_x = r.arg(f64, 5);
            e.last_tick_pos_y = r.arg(f64, 6);
            e.last_tick_pos_z = r.arg(f64, 7);
            e.rotation_yaw = r.arg(f32, 8);
            e.rotation_pitch = r.arg(f32, 9);
            e.prev_rotation_yaw = r.arg(f32, 10);
            e.prev_rotation_pitch = r.arg(f32, 11);
            log.clearRetainingCapacity();
        } else if (r.is("cacheActiveRenderInfo")) {
            manager.cacheActiveRenderInfo(&world, &engine, &font, viewer, &options, r.arg(f32, 0));
            try r.expect(f32, 0, manager.player_view_y);
            try r.expect(f32, 1, manager.player_view_x);
            try r.expect(f64, 2, manager.field_1222_l);
            try r.expect(f64, 3, manager.field_1221_m);
            try r.expect(f64, 4, manager.field_1220_n);
            try takeLog(r, 5);
        } else if (r.is("func_851_a")) {
            try r.expect(f64, 0, manager.func_851_a(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2)));
        } else if (r.is("getFontRenderer")) {
            try r.expect(bool, 0, manager.getFontRenderer() == &font);
        } else if (r.is("func_852_a")) {
            const given: ?*mc.World = if (r.arg(bool, 0)) &world else null;
            manager.func_852_a(given);
            try r.expect(bool, 0, manager.world_obj == given);
        } else if (r.is("entity")) {
            current = @intCast(r.arg(i32, 0));
            const e = entities.all()[current];
            place(r, e, 1);
            e.last_tick_pos_x = r.arg(f64, 4);
            e.last_tick_pos_y = r.arg(f64, 5);
            e.last_tick_pos_z = r.arg(f64, 6);
            e.prev_pos_x = r.arg(f64, 7);
            e.prev_pos_y = r.arg(f64, 8);
            e.prev_pos_z = r.arg(f64, 9);
            e.rotation_yaw = r.arg(f32, 10);
            e.rotation_pitch = r.arg(f32, 11);
            e.prev_rotation_yaw = r.arg(f32, 12);
            e.prev_rotation_pitch = r.arg(f32, 13);
            e.width = r.arg(f32, 14);
            e.height = r.arg(f32, 15);
            e.y_offset = r.arg(f32, 16);
            e.entity_brightness = r.arg(f32, 17);
            e.fire = r.arg(i32, 18);
        } else if (r.is("box")) {
            entities.all()[current].bounding_box = .{ .min_x = r.arg(f64, 0), .min_y = r.arg(f64, 1), .min_z = r.arg(f64, 2), .max_x = r.arg(f64, 3), .max_y = r.arg(f64, 4), .max_z = r.arg(f64, 5) };
        } else if (r.is("extra")) {
            const a = r.arg(i32, 0);
            const b = r.arg(i32, 1);
            const c = r.arg(i32, 2);
            ids = solid;
            switch (drawn[current]) {
                .arrow => entities.arrow.arrow_shake = a,
                .boat => {
                    entities.boat.boat_time_since_hit = a;
                    entities.boat.boat_current_damage = b;
                    entities.boat.boat_rock_direction = c;
                },
                .falling_sand => entities.sand.block_id = a,
                .lightning_bolt => entities.bolt.field_27029_a = r.arg(i64, 4),
                .tnt_primed => entities.tnt.fuse = a,
                .minecart => {
                    entities.cart.minecart_type = a;
                    entities.cart.minecart_time_since_hit = b;
                    entities.cart.minecart_current_damage = c;
                    entities.cart.minecart_rock_direction = r.arg(i32, 3);
                    ids = rails;
                },
                .fish => entities.fish.angler = null,
                else => {},
            }
        } else if (r.is("angler")) {
            const e = &angler.base.base;
            place(r, e, 0);
            e.prev_pos_x = r.arg(f64, 3);
            e.prev_pos_y = r.arg(f64, 4);
            e.prev_pos_z = r.arg(f64, 5);
            e.rotation_yaw = r.arg(f32, 6);
            e.prev_rotation_yaw = r.arg(f32, 7);
            e.rotation_pitch = r.arg(f32, 8);
            e.prev_rotation_pitch = r.arg(f32, 9);
            angler.base.render_yaw_offset = r.arg(f32, 10);
            angler.base.prev_render_yaw_offset = r.arg(f32, 11);
            angler.base.swing_progress = r.arg(f32, 12);
            angler.base.prev_swing_progress = r.arg(f32, 13);
            entities.fish.angler = &angler;
        } else if (r.is("manager")) {
            options.fancy_graphics = r.arg(bool, 0);
            options.third_person_view = r.arg(bool, 1);
            manager.player_view_y = r.arg(f32, 2);
            manager.player_view_x = r.arg(f32, 3);
            manager.field_1222_l = r.arg(f64, 4);
            manager.field_1221_m = r.arg(f64, 5);
            manager.field_1220_n = r.arg(f64, 6);
            RenderManager.render_pos_x = r.arg(f64, 7);
            RenderManager.render_pos_y = r.arg(f64, 8);
            RenderManager.render_pos_z = r.arg(f64, 9);
        } else if (r.is("render")) {
            const e = entities.all()[current];
            const mode = r.arg(i32, 0);
            const x = r.arg(f64, 1);
            const y = r.arg(f64, 2);
            const z = r.arg(f64, 3);
            const yaw = r.arg(f32, 4);
            const partial = r.arg(f32, 5);
            log.clearRetainingCapacity();
            if (mode == 0) {
                const render = manager.getEntityClassRenderObject(drawn[current]).?;
                oop.virtual(Render, "doRender", render, .{ e, x, y, z, yaw, partial });
            } else if (mode == 1) {
                manager.renderEntityWithPosYaw(e, x, y, z, yaw, partial);
            } else {
                manager.renderEntity(e, partial);
            }
            try takeLog(r, 0);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
