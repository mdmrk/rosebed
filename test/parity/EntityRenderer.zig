const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Renderer = mc.EntityRenderer;
const Minecraft = mc.Minecraft;
const Entity = mc.Entity;
const EntityLiving = mc.EntityLiving;
const EntityPlayer = mc.EntityPlayer;
const World = mc.World;
const AxisAlignedBB = mc.AxisAlignedBB;
const Vec3D = mc.Vec3D;
const MovingObjectPosition = mc.MovingObjectPosition;
const GuiScreen = Minecraft.GuiScreen;

const gpa = std.testing.allocator;

var log: std.ArrayList(u8) = .empty;

fn print(comptime fmt: []const u8, args: anytype) void {
    log.print(gpa, fmt, args) catch @panic("OOM");
}

// One value followed by a space, floats as their Java bits.
fn value(v: anytype) void {
    const T = @TypeOf(v);
    switch (@typeInfo(T)) {
        .float => if (T == f32)
            print("{x} ", .{if (std.math.isNan(v)) @as(u32, 0x7fc00000) else @as(u32, @bitCast(v))})
        else
            print("{x} ", .{if (std.math.isNan(v)) @as(u64, 0x7ff8000000000000) else @as(u64, @bitCast(v))}),
        .int, .comptime_int => print("{d} ", .{v}),
        .bool => print("{} ", .{v}),
        else => print("{s} ", .{v}),
    }
}

fn note(parts: anytype) void {
    inline for (parts) |p| value(p);
    print(";", .{});
}

fn glSink(call: Renderer.GL11.Call) void {
    switch (call) {
        .rotatef => |a| note(.{ "rot", a[0], a[1], a[2], a[3] }),
        .translatef => |a| note(.{ "tr", a[0], a[1], a[2] }),
        .scaled => |a| note(.{ "scd", a[0], a[1], a[2] }),
        .scalef => |a| note(.{ "scf", a[0], a[1], a[2] }),
        .matrix_mode => |m| note(.{ "mm", m }),
        .load_identity => note(.{"li"}),
        .push_matrix => note(.{"push"}),
        .pop_matrix => note(.{"pop"}),
        .viewport => |a| note(.{ "vp", a[0], a[1], a[2], a[3] }),
        .clear => |m| note(.{ "clr", m }),
        .clear_color => |a| note(.{ "cc", a[0], a[1], a[2], a[3] }),
        .enable => |c| note(.{ "en", c }),
        .disable => |c| note(.{ "dis", c }),
        .color_mask => |a| note(.{ "mask", a[0], a[1], a[2], a[3] }),
        .shade_model => |m| note(.{ "shade", m }),
        .bind_texture => |a| note(.{ "bind", a[0], a[1] }),
        .blend_func => |a| note(.{ "blend", a[0], a[1] }),
        .depth_mask => |m| note(.{ "dm", m }),
        .normal3f => |a| note(.{ "nrm", a[0], a[1], a[2] }),
        .color4f => |a| note(.{ "col", a[0], a[1], a[2], a[3] }),
        .alpha_func => |a| note(.{ "af", a.func, a.ref }),
        .ortho => |a| note(.{ "ortho", a[0], a[1], a[2], a[3], a[4], a[5] }),
        .fog => |a| note(.{ "fog", a.pname, a.values[0], a.values[1], a.values[2], a.values[3], @as(i32, @intCast(a.values.len)) }),
        .fogi => |a| note(.{ "fogi", a[0], a[1] }),
        .fogf => |a| note(.{ "fogf", a.pname, a.value }),
        .color_material => |a| note(.{ "cm", a[0], a[1] }),
        .perspective => |a| note(.{ "persp", a[0], a[1], a[2], a[3] }),
    }
}

fn noTexture(_: *Minecraft.RenderEngine, _: @import("java").ImageIO.Image) i32 {
    return 0;
}

fn itemSink(call: Renderer.ItemRenderer.Call) void {
    switch (call) {
        .update_equipped_item => note(.{"item_update"}),
        .render_item_in_first_person => |p| note(.{ "item_first", p }),
        .render_overlays => |p| note(.{ "item_overlays", p }),
    }
}

fn camera(c: mc.ICamera) void {
    const f: *mc.Frustrum = @ptrCast(@alignCast(c.ptr));
    print("{x} {x} {x} ", .{ @as(u64, @bitCast(f.x_position)), @as(u64, @bitCast(f.y_position)), @as(u64, @bitCast(f.z_position)) });
}

fn entityIndex(e: ?*const Entity) i32 {
    for (scene.entities[0..scene.entity_count], 0..) |other, i| if (other == e) return @intCast(i);
    return -1;
}

// The same text as the Java `hit`, without the trailing space.
fn hit(h: MovingObjectPosition) void {
    const v = h.hit_vec;
    if (h.type_of_hit == .entity) {
        print("E {d} ", .{entityIndex(h.entity_hit)});
    } else {
        print("T {d} {d} {d} {d} ", .{ h.block_x, h.block_y, h.block_z, h.side_hit });
    }
    print("{x} {x} {x} ", .{ @as(u64, @bitCast(v.x_coord)), @as(u64, @bitCast(v.y_coord)), @as(u64, @bitCast(v.z_coord)) });
}

fn highlight(name: []const u8, h: Minecraft.RenderGlobal.Highlight) void {
    value(name);
    hit(h.hit);
    value(h.pass);
    value(if (h.stack) |s| s.item_id else @as(i32, -1));
    value(h.partial);
    print(";", .{});
}

fn globeSink(call: Minecraft.RenderGlobal.Call) i32 {
    switch (call) {
        .func_27307_a => |a| {
            note(.{ "rg27307", a.x, a.y, a.z, a.partial });
            return @intFromBool(scene.clouds);
        },
        .render_sky => |p| note(.{ "rgsky", p }),
        .clip_renderers_by_frustrum => |a| {
            value("rgclip");
            camera(a.camera);
            note(.{a.partial});
        },
        .update_renderers => |a| {
            note(.{ "rgupdate", a.all });
            scene.updates -= 1;
            return @intFromBool(scene.updates < 0);
        },
        .sort_and_render => |a| {
            note(.{ "rgsort", a.pass, a.partial });
            return scene.sorted;
        },
        .render_entities => |a| {
            value("rgentities");
            value(a.from.x_coord);
            value(a.from.y_coord);
            value(a.from.z_coord);
            camera(a.camera);
            note(.{a.partial});
        },
        .render_all_render_lists => |a| note(.{ "rgall", a.pass, a.partial }),
        .draw_block_breaking => |h| highlight("rgbreak", h),
        .draw_selection_box => |h| highlight("rgbox", h),
        .render_clouds => |p| note(.{ "rgclouds", p }),
        .load_renderers => unreachable,
    }
    return 0;
}

fn fxRender(_: *mc.EffectRenderer, _: *Entity, p: f32) void {
    note(.{ "fxrender", p });
}

fn fxLit(_: *mc.EffectRenderer, _: *Entity, p: f32) void {
    note(.{ "fxlit", p });
}

const effect_hooks: mc.EffectRenderer.Hooks = .{ .renderParticles = fxRender, .func_1187_b = fxLit };

var fx_byte: u8 = 0;

const fx_vtable: mc.EffectRenderer.EntityFX.VTable = .{
    .getFXLayer = fxLayer,
    .onUpdate = fxNothing,
    .isDead = fxDead,
    .renderParticle = fxDraw,
    .destroy = fxNothing,
};

fn fxLayer(_: *anyopaque) i32 {
    return 0;
}
fn fxNothing(_: *anyopaque) void {}
fn fxDead(_: *anyopaque) bool {
    return false;
}
fn fxDraw(_: *anyopaque, _: *mc.Tessellator, _: f32, _: f32, _: f32, _: f32, _: f32, _: f32) void {}

fn smokeFx(a: Renderer.FxArgs) mc.EffectRenderer.EntityFX {
    note(.{ "smoke", a.x, a.y, a.z });
    return .{ .ptr = &fx_byte, .vtable = &fx_vtable };
}

fn rainFx(a: Renderer.FxArgs) mc.EffectRenderer.EntityFX {
    note(.{ "rain", a.x, a.y, a.z });
    return .{ .ptr = &fx_byte, .vtable = &fx_vtable };
}

fn getTexture(_: *Minecraft.RenderEngine, name: []const u8) i32 {
    print("t{s} ;", .{name});
    return @intCast(name.len);
}

const engine_hooks: Minecraft.RenderEngine.Hooks = .{ .getTexture = getTexture };

fn engineSink(call: Minecraft.RenderEngine.GL11.Call) void {
    switch (call) {
        .bind_texture => |a| note(.{ "bind", a.target, a.texture }),
        else => unreachable,
    }
}

// The draw uploads the raw buffer: eight words a vertex, of which the first five are set here.
fn tessSink(call: mc.Tessellator.GL11.Call) void {
    switch (call) {
        .vertex_pointer => |p| {
            print("draw {d} ", .{p.data.len / 32});
            var i: usize = 0;
            while (i < p.data.len) : (i += 32) {
                for (0..5) |j| print("{x} ", .{std.mem.readInt(u32, p.data[i + j * 4 ..][0..4], .little)});
            }
            print(";", .{});
        },
        else => {},
    }
}

fn clipSink(name: i32, _: *java.nio.FloatBuffer) void {
    if (name == mc.ClippingHelperImpl.GL11.GL_PROJECTION_MATRIX) note(.{"clip"});
}

fn lights(enable: bool) void {
    note(.{ "light", @as(i32, @intFromBool(enable)) });
}

fn overlay(partial: f32, open: bool, x: i32, y: i32) void {
    note(.{ "overlay", partial, open, x, y });
}

fn drawScreen(_: *GuiScreen, x: i32, y: i32, partial: f32) void {
    note(.{ "screen", x, y, partial });
}

fn displayGuiScreen(game: *Minecraft, _: ?*GuiScreen) anyerror!void {
    if (game.current_screen == null) note(.{"menu"});
}

fn millisNow() i64 {
    return scene.millis;
}

fn nanosNow() i64 {
    scene.nanos += scene.nano_step;
    return scene.nanos;
}

fn sleepFor(ms: i64) void {
    note(.{ "sleep", ms });
}

const clock: Renderer.Clock = .{ .millis = millisNow, .nanos = nanosNow, .sleep = sleepFor };

fn mouseX() i32 {
    return scene.mouse_x;
}
fn mouseY() i32 {
    return scene.mouse_y;
}
fn moveX() i32 {
    return scene.move_x;
}
fn moveY() i32 {
    return scene.move_y;
}
fn isActive() bool {
    return scene.active;
}

/// What the Java generator's World0 and statics hold.
const Scene = struct {
    salt: i32 = 0,
    ids: []const i32 = &.{0},
    light: f32 = 0,
    top_base: i32 = 0,
    ray_every: i32 = 1,
    rays: i32 = 0,
    ray_at: f64 = 0,
    entities: [3]*Entity = undefined,
    plain: [3]Entity = undefined,
    living: [3]EntityLiving = undefined,
    entity_count: usize = 0,
    clouds: bool = false,
    active: bool = true,
    updates: i32 = 0,
    sorted: i32 = 0,
    millis: i64 = 0,
    nanos: i64 = 0,
    nano_step: i64 = 0,
    mouse_x: i32 = 0,
    mouse_y: i32 = 0,
    move_x: i32 = 0,
    move_y: i32 = 0,
};

var scene: Scene = .{};

fn blockId(_: *anyopaque, x: i32, y: i32, z: i32) i32 {
    note(.{ "id", x, y, z });
    return scene.ids[@intCast(@mod(x *% 7 +% y *% 13 +% z *% 3 +% scene.salt, @as(i32, @intCast(scene.ids.len))))];
}

fn blockMetadata(_: *anyopaque, x: i32, y: i32, z: i32) i32 {
    note(.{ "md", x, y, z });
    return @mod(x +% y +% z +% scene.salt, 16);
}

fn lightBrightness(_: *anyopaque, x: i32, y: i32, z: i32) f32 {
    note(.{ "lb", x, y, z });
    return scene.light;
}

fn topSolidBlock(_: *anyopaque, x: i32, z: i32) i32 {
    note(.{ "top", x, z });
    return scene.top_base +% @mod(x *% 31 +% z *% 17 +% scene.salt, 7) -% 3;
}

fn rayTrace(_: *anyopaque, a: Vec3D, b: Vec3D, _: bool) ?MovingObjectPosition {
    note(.{ "ray", a.x_coord, a.y_coord, a.z_coord, b.x_coord, b.y_coord, b.z_coord });
    const n = scene.rays;
    scene.rays += 1;
    if (@mod(n, scene.ray_every) != 0) return null;
    const t = scene.ray_at;
    return .initTile(1, 2, 3, 4, Vec3D.createVector(a.x_coord + (b.x_coord - a.x_coord) * t, a.y_coord + (b.y_coord - a.y_coord) * t, a.z_coord + (b.z_coord - a.z_coord) * t));
}

fn chunkManager(ptr: *anyopaque) *mc.WorldChunkManager {
    const h: *Harness = @ptrCast(@alignCast(ptr));
    return &h.manager.base;
}

fn entitiesWithin(_: *anyopaque, _: ?*Entity, b: *AxisAlignedBB) []const *Entity {
    note(.{ "ents", b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z });
    return scene.entities[0..scene.entity_count];
}

fn playSound(_: *anyopaque, x: f64, y: f64, z: f64, name: []const u8, volume: f32, pitch: f32) void {
    note(.{ "snd", x, y, z, name, volume, pitch });
}

fn coord(r: *java.Random) f64 {
    return switch (r.nextIntBound(4)) {
        0 => r.nextDouble() * 64.0 - 32.0,
        1 => r.nextDouble() * 4000.0 - 2000.0,
        2 => r.nextDouble() * 2.0e6 - 1.0e6,
        else => @floatFromInt(r.nextIntBound(64) - 32),
    };
}

fn unit(r: *java.Random) f32 {
    return switch (r.nextIntBound(6)) {
        0 => 0.0,
        1 => 1.0,
        else => r.nextFloat(),
    };
}

fn angle(r: *java.Random) f32 {
    return if (r.nextIntBound(8) == 0) 0.0 else r.nextFloat() * 720.0 - 360.0;
}

fn entity(r: *java.Random, i: usize, x: f64, y: f64, z: f64) void {
    const living = r.nextIntBound(3) != 0;
    const e = if (living) &scene.living[i].base else &scene.plain[i];
    if (living) {
        scene.living[i] = .{};
    } else {
        scene.plain[i] = .{};
    }
    e.is_dead = r.nextIntBound(6) == 0;
    const cx = x + r.nextDouble() * 6.0 - 3.0;
    const cy = y + r.nextDouble() * 4.0 - 2.0;
    const cz = z + r.nextDouble() * 6.0 - 3.0;
    const half = if (r.nextIntBound(5) == 0) 4.0 else 0.2 + r.nextDouble();
    e.bounding_box = AxisAlignedBB.getBoundingBox(cx - half, cy - half, cz - half, cx + half, cy + half, cz + half);
    e.pos_x = cx;
    e.pos_y = cy;
    e.pos_z = cz;
    scene.entities[i] = e;
}

const Harness = struct {
    world: World,
    hooks: World.Hooks.VTable = undefined,
    manager: mc.WorldChunkManagerHell = undefined,
    manager_live: bool = false,
    provider: mc.WorldProvider,
    info: mc.WorldInfo = undefined,
    info_live: bool = false,
    chunks: mc.ChunkProviderLoadOrGenerate,
    settings: mc.GameSettings,
    player: EntityPlayer = .{},
    stack: mc.ItemStack = undefined,
    screen: GuiScreen = .{},
    controller: mc.PlayerController = undefined,
    controller_sp: mc.PlayerControllerSP = undefined,
    controller_test: mc.PlayerControllerTest = undefined,
    controller_mp: mc.PlayerControllerMP = undefined,
    mouse: mc.MouseHelper = undefined,
    component: mc.MouseHelper.Component = undefined,
    game: Minecraft = .{},
    er: Renderer = .{},

    fn scenario(h: *Harness, seed: i64) !void {
        var random: java.Random = .init(seed);
        const r = &random;
        const game = &h.game;
        const s = &h.settings;
        s.* = .initEmpty();
        s.render_distance = r.nextIntBound(4);
        s.anaglyph = r.nextIntBound(4) == 0;
        s.third_person_view = r.nextIntBound(3) == 0;
        s.field_22273_e = r.nextIntBound(4) == 0;
        s.view_bobbing = r.nextBoolean();
        s.fancy_graphics = r.nextBoolean();
        s.ambient_occlusion = r.nextBoolean();
        s.hide_gui = r.nextIntBound(4) == 0;
        s.invert_mouse = r.nextBoolean();
        s.smooth_camera = r.nextIntBound(4) == 0;
        s.limit_framerate = r.nextIntBound(3);
        s.mouse_sensitivity = r.nextFloat();
        s.gui_scale = r.nextIntBound(3);

        const p = &h.player;
        p.* = .{};
        const living = &p.base;
        const e = &living.base;
        e.world_obj = &h.world;
        e.pos_x = coord(r);
        e.pos_y = r.nextDouble() * 140.0 - 10.0;
        e.pos_z = coord(r);
        e.prev_pos_x = e.pos_x + r.nextDouble() - 0.5;
        e.prev_pos_y = e.pos_y + r.nextDouble() - 0.5;
        e.prev_pos_z = e.pos_z + r.nextDouble() - 0.5;
        e.last_tick_pos_x = e.pos_x + r.nextDouble() - 0.5;
        e.last_tick_pos_y = e.pos_y + r.nextDouble() - 0.5;
        e.last_tick_pos_z = e.pos_z + r.nextDouble() - 0.5;
        e.rotation_yaw = angle(r);
        e.rotation_pitch = angle(r) / 4.0;
        e.prev_rotation_yaw = angle(r);
        e.prev_rotation_pitch = angle(r) / 4.0;
        e.y_offset = if (r.nextIntBound(3) == 0) r.nextFloat() * 2.0 else 1.62;
        living.health = r.nextIntBound(5) - 1;
        living.death_time = r.nextIntBound(30);
        living.hurt_time = r.nextIntBound(12);
        living.max_hurt_time = 1 + r.nextIntBound(10);
        living.attacked_at_yaw = angle(r);
        e.distance_walked_modified = r.nextFloat() * 100.0;
        e.prev_distance_walked_modified = e.distance_walked_modified - r.nextFloat() * 0.3;
        p.field_775_e = r.nextFloat() * 0.2;
        p.field_774_f = r.nextFloat() * 0.2;
        living.camera_pitch = angle(r) / 10.0;
        living.field_9328_r = angle(r) / 10.0;
        p.sleeping = r.nextIntBound(5) == 0;
        p.time_in_portal = if (r.nextIntBound(3) == 0) r.nextFloat() else 0.0;
        p.prev_time_in_portal = if (r.nextIntBound(3) == 0) r.nextFloat() else 0.0;
        e.bounding_box = AxisAlignedBB.getBoundingBox(e.pos_x - 0.3, e.pos_y - 1.62, e.pos_z - 0.3, e.pos_x + 0.3, e.pos_y + 0.18, e.pos_z + 0.3);
        if (r.nextBoolean()) {
            h.stack = .init(1 + r.nextIntBound(4), 1, 0);
            p.inventory.main_inventory[0] = &h.stack;
        }

        scene = .{};
        scene.salt = r.nextIntBound(1000);
        const all = &[_]i32{ 0, 1, 9, 11, 26 };
        scene.ids = switch (r.nextIntBound(3)) {
            0 => all[@intCast(r.nextIntBound(5))..][0..1],
            1 => &.{ 0, 0, 0, 9 },
            else => all,
        };
        scene.light = r.nextFloat();
        scene.top_base = java.int.d2i(@floor(e.pos_y)) + r.nextIntBound(25) - 12;
        if (r.nextIntBound(8) == 0) scene.top_base = -2;
        scene.ray_every = 1 + r.nextIntBound(4);
        scene.ray_at = r.nextDouble();
        var n = r.nextIntBound(4);
        while (n > 0) : (n -= 1) {
            entity(r, scene.entity_count, e.pos_x, e.pos_y, e.pos_z);
            scene.entity_count += 1;
        }

        if (h.info_live) h.info.deinit();
        h.info = try .initSeed(gpa, r.nextInt(), "w");
        h.info_live = true;
        h.info.setWorldTime(r.nextIntBound(48000));
        const w = &h.world;
        w.world_info = &h.info;
        w.prev_raining_strength = if (r.nextIntBound(3) == 0) 0.0 else r.nextFloat();
        w.raining_strength = if (r.nextIntBound(3) == 0) 0.0 else r.nextFloat();
        w.prev_thundering_strength = if (r.nextIntBound(2) == 0) 0.0 else r.nextFloat();
        w.thundering_strength = if (r.nextIntBound(2) == 0) 0.0 else r.nextFloat();
        const biomes = [_]*mc.BiomeGenBase{ mc.BiomeGenBase.forest, mc.BiomeGenBase.taiga, mc.BiomeGenBase.desert };
        const biome = r.nextIntBound(3);
        if (h.manager_live) h.manager.base.deinit();
        const temperature = r.nextDouble();
        const humidity = r.nextDouble();
        h.manager = .init(gpa, biomes[@intCast(biome)], temperature, humidity);
        h.manager_live = true;
        h.provider.world_chunk_mgr = &h.manager.base;
        h.provider.is_nether = r.nextIntBound(6) == 0;
        w.provider = &h.provider;
        h.chunks.cur_chunk_x = 0;
        h.chunks.cur_chunk_y = 0;
        w.chunk_provider = if (r.nextBoolean()) h.chunks.iface() else null;

        scene.clouds = r.nextIntBound(5) == 0;
        Renderer.GL11.nv_fog_distance = r.nextBoolean();
        scene.active = r.nextIntBound(4) != 0;
        scene.updates = r.nextIntBound(4);
        scene.sorted = r.nextIntBound(2);
        scene.millis = 100000 + r.nextIntBound(1000);
        scene.nanos = 1000000000 + r.nextIntBound(1000000);
        scene.nano_step = if (r.nextBoolean()) r.nextIntBound(3000000) else r.nextIntBound(600000000);
        scene.mouse_x = r.nextIntBound(2000) - 100;
        scene.mouse_y = r.nextIntBound(2000) - 100;
        scene.move_x = r.nextIntBound(400) - 200;
        scene.move_y = r.nextIntBound(400) - 200;

        game.game_settings = s;
        game.display_width = 100 + r.nextIntBound(1800);
        game.display_height = 100 + r.nextIntBound(1000);
        game.the_player = p;
        game.render_view_entity = if (r.nextIntBound(5) == 0) null else p;
        game.the_world = w;
        game.in_game_has_focus = r.nextBoolean();
        game.skip_render_world = r.nextIntBound(8) == 0;
        game.current_screen = null;
        if (r.nextIntBound(3) == 0) {
            h.screen = .{ .mc = game, .draw_screen_override = drawScreen };
            game.current_screen = &h.screen;
            if (r.nextBoolean()) h.screen.field_25091_h = .init(game);
        }
        const controllers = [_]*mc.PlayerController{ &h.controller_sp.base, &h.controller_test.base, &h.controller_mp.base };
        game.player_controller = controllers[@intCast(r.nextIntBound(3))];
        game.object_mouse_over = null;
        if (r.nextBoolean()) game.object_mouse_over = .initTile(4, 5, 6, 1, Vec3D.createVector(e.pos_x, e.pos_y, e.pos_z));

        const er = &h.er;
        er.fog_color1 = r.nextFloat();
        er.fog_color2 = r.nextFloat();
        er.field_22228_r = r.nextFloat() * 8.0;
        er.field_22227_s = r.nextFloat() * 8.0;
        er.field_22226_t = angle(r);
        er.field_22225_u = angle(r);
        er.field_22224_v = angle(r);
        er.field_22223_w = angle(r);
        er.field_22222_x = r.nextFloat() * 10.0;
        er.field_22221_y = r.nextFloat() * 10.0;
        er.field_22220_z = angle(r);
        er.field_22230_a = angle(r);
        er.camera_zoom = if (r.nextIntBound(4) == 0) 1.0 + r.nextDouble() else 1.0;
        er.camera_yaw = r.nextDouble() - 0.5;
        er.camera_pitch = r.nextDouble() - 0.5;
        er.renderer_update_count = if (r.nextBoolean()) r.nextIntBound(5000) else r.nextInt();
        er.rain_sound_counter = r.nextIntBound(5);
        er.far_plane_distance = @floatFromInt(java.int.ishr(256, r.nextIntBound(4)));
        er.cloud_fog = r.nextIntBound(5) == 0;
        er.fog_color_red = r.nextFloat();
        er.fog_color_green = r.nextFloat();
        er.fog_color_blue = r.nextFloat();
        er.field_28133_i = scene.nanos - r.nextIntBound(100000000);
        er.prev_frame_time = scene.millis - r.nextIntBound(1000);
        er.pointed_entity = null;
        er.random.setSeed(seed);
        er.mouse_filter_x_axis = .{};
        er.mouse_filter_y_axis = .{};
    }

    fn state(h: *Harness) void {
        const er = &h.er;
        inline for (.{ er.fog_color_red, er.fog_color_green, er.fog_color_blue, er.fog_color1, er.fog_color2, er.far_plane_distance, er.cloud_fog, er.renderer_update_count, er.rain_sound_counter, er.prev_frame_time, er.field_28133_i }) |v| note(.{v});
        note(.{if (er.pointed_entity) |e| entityIndex(e) else @as(i32, -1)});
        if (h.game.object_mouse_over) |found| {
            hit(found);
        } else {
            value("none");
        }
        print(";", .{});
        const e = &h.player.base.base;
        note(.{ e.rotation_yaw, e.rotation_pitch, e.prev_rotation_yaw, e.prev_rotation_pitch });
        note(.{h.game.render_view_entity == &h.player});
        note(.{ Renderer.field_28135_a, Renderer.anaglyph_field });
        if (h.world.chunk_provider != null) note(.{ h.chunks.cur_chunk_x, h.chunks.cur_chunk_y });
    }
};

test "the renderer makes the calls of b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    defer log.deinit(gpa);

    mc.Material.clinit();
    // Other tests leave their own blocks in the tables.
    mc.Block.blocksList = @splat(null);
    mc.Block.tickOnLoad = @splat(false);
    mc.Block.opaqueCubeLookup = @splat(false);
    mc.Block.isBlockContainer = @splat(false);
    mc.Block.lightOpacity = @splat(0);
    mc.Block.canBlockGrass = @splat(false);
    mc.Block.lightValue = @splat(0);
    mc.Block.requiresSelfNotify = @splat(false);
    mc.Blocks.clinit();
    mc.BiomeGenBase.clinit();
    const saved_unseeded = java.Random.unseeded_count.load(.monotonic);
    defer java.Random.unseeded_count.store(saved_unseeded, .monotonic);

    Renderer.GL11.sink = glSink;
    Renderer.ItemRenderer.sink = itemSink;
    Renderer.new_smoke_fx = smokeFx;
    Renderer.new_rain_fx = rainFx;
    Renderer.clock = &clock;
    Minecraft.RenderGlobal.sink = globeSink;
    Minecraft.RenderEngine.GL11.sink = engineSink;
    mc.Tessellator.GL11.sink = tessSink;
    mc.ClippingHelperImpl.GL11.sink = clipSink;
    mc.RenderHelper.hook = lights;
    Minecraft.GuiIngame.render_override = overlay;
    const lwjgl = Minecraft.lwjgl;
    Minecraft.lwjgl.getMouseX = mouseX;
    Minecraft.lwjgl.getMouseY = mouseY;
    Minecraft.lwjgl.getDX = moveX;
    Minecraft.lwjgl.getDY = moveY;
    Minecraft.lwjgl.isActive = isActive;
    defer {
        Renderer.GL11.sink = null;
        Renderer.GL11.nv_fog_distance = false;
        Renderer.ItemRenderer.sink = null;
        Renderer.new_smoke_fx = null;
        Renderer.new_rain_fx = null;
        Renderer.clock = null;
        Renderer.field_28135_a = false;
        Minecraft.RenderGlobal.sink = null;
        Minecraft.RenderEngine.GL11.sink = null;
        mc.Tessellator.GL11.sink = null;
        mc.ClippingHelperImpl.GL11.sink = null;
        mc.RenderHelper.hook = null;
        Minecraft.GuiIngame.render_override = null;
        Minecraft.lwjgl = lwjgl;
    }

    const h = try gpa.create(Harness);
    defer gpa.destroy(h);
    h.* = .{
        .world = .{ .gpa = gpa, .rand = .init(0) },
        .provider = .init(gpa, .surface),
        .chunks = .init(gpa),
        .settings = .initEmpty(),
    };
    defer {
        h.game.effect_renderer.deinit();
        h.chunks.deinit();
        if (h.info_live) h.info.deinit();
        if (h.manager_live) h.manager.base.deinit();
    }
    h.hooks.getBlockId = blockId;
    h.hooks.getBlockMetadata = blockMetadata;
    h.hooks.getLightBrightness = lightBrightness;
    h.hooks.findTopSolidBlock = topSolidBlock;
    h.hooks.rayTraceBlocks_do = rayTrace;
    h.hooks.getWorldChunkManager = chunkManager;
    h.hooks.getEntitiesWithinAABBExcludingEntity = entitiesWithin;
    h.hooks.playSoundEffect = playSound;
    h.world.hooks = .{ .ptr = h, .vtable = &h.hooks };

    const game = &h.game;
    game.gpa = gpa;
    game.render_engine.hooks = &engine_hooks;
    game.effect_renderer = .{ .gpa = gpa, .hooks = &effect_hooks };
    game.ingame_gui.mc = game;
    game.display_gui_screen_override = displayGuiScreen;
    h.component = .{ .width = 0, .height = 0 };
    h.mouse = .init(&h.component);
    game.mouse_helper = h.mouse;
    h.controller_sp = .init(game);
    h.controller_test = .init(game);
    h.controller_mp.base = .{ .kind = .mp, .mc = game };

    var it = fixture.iter(@embedFile("fixtures/EntityRenderer.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            scene = .{ .millis = 4242 };
            // The fixture's ItemRenderer is a stand-in; the real one makes the map texture.
            const item_hooks: Minecraft.RenderEngine.Hooks = .{ .allocateAndSetupTexture = noTexture };
            const scene_hooks = game.render_engine.hooks;
            game.render_engine.hooks = &item_hooks;
            h.er = .init(game);
            game.render_engine.hooks = scene_hooks;
            try r.expect(i64, 0, h.er.prev_frame_time);
            continue;
        }

        const seed = r.arg(i64, 0);
        const partial = r.arg(f32, 1);
        const extra = r.arg(i32, 2);
        try h.scenario(seed);
        if (r.arg(bool, 3)) game.the_world = null;
        for ([_][]const u8{ "getMouseOver", "getFOVModifier", "hurtCameraEffect", "setupViewBobbing", "orientCamera", "setupCameraTransform", "func_4135_b", "addRainParticles", "renderRainSnow", "updateFogColor", "setupFog" }) |name| {
            if (r.is(name)) game.render_view_entity = &h.player;
        }

        const er = &h.er;
        log.clearRetainingCapacity();
        var result: f32 = 0;
        if (r.is("updateRenderer")) {
            er.updateRenderer();
        } else if (r.is("getMouseOver")) {
            er.getMouseOver(partial);
        } else if (r.is("getFOVModifier")) {
            result = er.getFOVModifier(partial);
        } else if (r.is("hurtCameraEffect")) {
            er.hurtCameraEffect(partial);
        } else if (r.is("setupViewBobbing")) {
            er.setupViewBobbing(partial);
        } else if (r.is("orientCamera")) {
            er.orientCamera(partial);
        } else if (r.is("setupCameraTransform")) {
            er.setupCameraTransform(partial, extra & 1);
        } else if (r.is("func_4135_b")) {
            er.func_4135_b(partial, extra & 1);
        } else if (r.is("updateCameraAndRender")) {
            try er.updateCameraAndRender(partial);
        } else if (r.is("renderWorld")) {
            er.renderWorld(partial, r.arg(i64, 4));
        } else if (r.is("addRainParticles")) {
            er.addRainParticles();
        } else if (r.is("renderRainSnow")) {
            er.renderRainSnow(partial);
        } else if (r.is("func_905_b")) {
            er.func_905_b();
        } else if (r.is("updateFogColor")) {
            er.updateFogColor(partial);
        } else if (r.is("setupFog")) {
            er.setupFog(extra, partial);
        } else if (r.is("func_908_a")) {
            const b = er.func_908_a(partial, -0.0, 2.0 * @as(f32, @floatFromInt(extra)), 1.0);
            note(.{ b.position, b.limit, b.get(0), b.get(1), b.get(2), b.get(3) });
        } else {
            try cov.skip(gpa, &rec);
            continue;
        }
        note(.{ "ret", result });
        h.state();
        try r.expectHashBytes(0, log.items);
    }
    try cov.finish();
}
