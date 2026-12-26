const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const AxisAlignedBB = mc.AxisAlignedBB;
const Block = mc.Block;
const Chunk = mc.Chunk;
const Entity = mc.Entity;
const RenderGlobal = mc.Minecraft.RenderGlobal;
const Tessellator = mc.Tessellator;
const World = mc.World;

const gpa = std.testing.allocator;

// The calls as Java's Gl writes them.
var log: std.ArrayList(u8) = .empty;
var vertices: []const u8 = &.{};
var has_texture = false;
var has_color = false;
var has_normals = false;
var lists: i32 = 0;
var queries: java.Random = .init(5);
var now: i64 = 0;

fn print(comptime fmt: []const u8, args: anytype) void {
    log.print(gpa, fmt, args) catch @panic("out of memory");
}

fn floats(name: []const u8, values: []const f32) void {
    print("{s}", .{name});
    for (values) |v| print(" {x:0>8}", .{@as(u32, @bitCast(v))});
    print("\n", .{});
}

fn doubles(values: []const f64) void {
    for (values) |v| print(" {x:0>16}", .{@as(u64, @bitCast(v))});
}

fn globalSink(call: RenderGlobal.GL11.GlCall) i32 {
    switch (call) {
        .push_matrix => print("push\n", .{}),
        .pop_matrix => print("pop\n", .{}),
        .new_list => |l| print("newlist {d} {d}\n", .{ l[0], l[1] }),
        .end_list => print("endlist\n", .{}),
        .call_list => |l| print("call {d}\n", .{l}),
        .enable => |c| print("enable {d}\n", .{c}),
        .disable => |c| print("disable {d}\n", .{c}),
        .color_mask => |m| print("colormask {d} {d} {d} {d}\n", .{ @intFromBool(m[0]), @intFromBool(m[1]), @intFromBool(m[2]), @intFromBool(m[3]) }),
        .depth_mask => |m| print("depthmask {d}\n", .{@intFromBool(m)}),
        .translatef => |v| floats("translate", &v),
        .rotatef => |v| floats("rotate", &v),
        .scalef => |v| floats("scale", &v),
        .color3f => |v| floats("color3", &v),
        .color4f => |v| floats("color", &v),
        .blend_func => |b| print("blend {d} {d}\n", .{ b[0], b[1] }),
        .shade_model => |m| print("shade {d}\n", .{m}),
        .bind_texture => |b| print("bind {d} {d}\n", .{ b[0], b[1] }),
        .polygon_offset => |v| floats("offset", &v),
        .line_width => |w| floats("width", &.{w}),
        .gen_queries => |b| {
            print("genqueries {d}\n", .{b.limit - b.position});
            var i = b.position;
            while (i < b.limit) : (i += 1) b.data[@intCast(i)] = 1000 + i;
        },
        .get_query_object => |q| {
            print("getquery {d} {d}\n", .{ q[0], q[1] });
            return queries.nextIntBound(2);
        },
        .begin_query => |q| print("begin {d} {d}\n", .{ q[0], q[1] }),
        .end_query => |t| print("endq {d}\n", .{t}),
    }
    return 0;
}

fn worldSink(call: mc.WorldRenderer.GL11.Call) void {
    switch (call) {
        .new_list => |l| print("newlist {d} {d}\n", .{ l.list, l.mode }),
        .end_list => print("endlist\n", .{}),
        .call_list => |l| print("call {d}\n", .{l}),
        .push_matrix => print("push\n", .{}),
        .pop_matrix => print("pop\n", .{}),
        .translatef => |v| floats("translate", &v),
        .scalef => |v| floats("scale", &v),
    }
}

fn listSink(call: mc.RenderList.GL11.Call) void {
    switch (call) {
        .push_matrix => print("push\n", .{}),
        .pop_matrix => print("pop\n", .{}),
        .translatef => |v| floats("translate", &v),
        .call_lists => |b| {
            print("calllists", .{});
            var i = b.position;
            while (i < b.limit) : (i += 1) print(" {d}", .{b.data[@intCast(i)]});
            print("\n", .{});
        },
    }
}

fn tessellatorSink(call: Tessellator.GL11.Call) void {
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

fn genLists(n: i32) i32 {
    print("genlists {d}\n", .{n});
    const first = lists + 1;
    lists += n;
    return first;
}

fn deleteLists(list: i32, count: i32) void {
    print("deletelists {d} {d}\n", .{ list, count });
}

fn lighting(enable: bool) void {
    print("lighting {d}\n", .{@intFromBool(enable)});
}

fn getTexture(_: *mc.RenderEngine, name: []const u8) i32 {
    print("tex {s}\n", .{name});
    return @intCast(name.len);
}

const engine_hooks: mc.RenderEngine.Hooks = .{ .getTexture = getTexture };

fn millis() i64 {
    now += 777;
    return now;
}

fn nanos() i64 {
    unreachable;
}

fn sleep(_: i64) void {
    unreachable;
}

const clock: mc.EntityRenderer.Clock = .{ .millis = millis, .nanos = nanos, .sleep = sleep };

fn managerSink(call: RenderGlobal.RenderManager.ManagerCall) void {
    switch (call) {
        .func_852_a => |w| print("manager world {d}\n", .{@intFromBool(w != null)}),
        .cache_active_render_info => |a| {
            floats("tiles cache", &.{a.partial});
            floats("manager cache", &.{a.partial});
        },
        .render_entity => |a| {
            print("manager render {d}", .{a.entity.entity_id});
            floats("", &.{a.partial});
        },
        .render_entity_with_pos_yaw => unreachable,
    }
}

fn destroyEffects(_: *mc.EffectRenderer, x: i32, y: i32, z: i32, id: i32, meta: i32) void {
    print("destroy {d} {d} {d} {d} {d}\n", .{ x, y, z, id, meta });
}

const effect_hooks: mc.EffectRenderer.Hooks = .{ .addBlockDestroyEffects = destroyEffects };

fn fxLayer(_: *anyopaque) i32 {
    return 0;
}
fn fxUpdate(_: *anyopaque) void {}
fn fxDead(_: *anyopaque) bool {
    return false;
}
fn fxRender(_: *anyopaque, _: *Tessellator, _: f32, _: f32, _: f32, _: f32, _: f32, _: f32) void {}
fn fxDestroy(_: *anyopaque) void {}

const fx_vtable: mc.EffectRenderer.Fx.VTable = .{ .getFXLayer = fxLayer, .onUpdate = fxUpdate, .isDead = fxDead, .renderParticle = fxRender, .destroy = fxDestroy };
var fx_object: u8 = 0;

fn newParticle(p: RenderGlobal.Particle) mc.EffectRenderer.Fx {
    print("fx {t}", .{p.class});
    doubles(&.{ p.x, p.y, p.z });
    switch (p.class) {
        .lava, .footstep => {},
        .slime => doubles(&.{@floatFromInt(p.item.?.shifted_index)}),
        else => doubles(&.{ p.vx, p.vy, p.vz }),
    }
    if (p.scale) |s| doubles(&.{s});
    print("\n", .{});
    return .{ .ptr = &fx_object, .vtable = &fx_vtable };
}

fn sound(s: mc.SoundManager.Positional) void {
    print("{s} {s}", .{ if (s.streaming) "streaming" else "sound", s.name orelse "null" });
    floats("", &.{ s.x, s.y, s.z, s.volume, s.pitch });
}

const Recorder = struct {
    pub fn markBlockAndNeighborsNeedsUpdate(_: *Recorder, _: i32, _: i32, _: i32) void {}
    pub fn markBlockRangeNeedsUpdate(_: *Recorder, _: i32, _: i32, _: i32, _: i32, _: i32, _: i32) void {}
    pub fn playSound(_: *Recorder, name: []const u8, x: f64, y: f64, z: f64, volume: f32, pitch: f32) void {
        print("world sound {s}", .{name});
        doubles(&.{ x, y, z });
        floats("", &.{ volume, pitch });
    }
    pub fn spawnParticle(_: *Recorder, _: []const u8, _: f64, _: f64, _: f64, _: f64, _: f64, _: f64) void {}
    pub fn obtainEntitySkin(_: *Recorder, _: *Entity) void {}
    pub fn releaseEntitySkin(_: *Recorder, _: *Entity) void {}
    pub fn updateAllRenderers(_: *Recorder) void {}
    pub fn playRecord(_: *Recorder, name: ?[]const u8, x: i32, y: i32, z: i32) void {
        print("world record {s} {d} {d} {d}\n", .{ name orelse "null", x, y, z });
    }
    pub fn doNothingWithTileEntity(_: *Recorder, _: i32, _: i32, _: i32, _: *mc.TileEntity) void {}
    pub fn playAuxSFX(_: *Recorder, _: ?*mc.EntityPlayer, _: i32, _: i32, _: i32, _: i32, _: i32) void {}
};

const Land = struct {
    world: World,
    info: mc.WorldInfo,
    chunks: std.AutoHashMapUnmanaged([2]i32, *Chunk) = .empty,
    vtable: World.LightHooks.VTable = undefined,
    recorder: Recorder = .{},

    fn getChunk(p: *anyopaque, x: i32, z: i32) *Chunk {
        const self: *Land = @ptrCast(@alignCast(p));
        return self.chunks.get(.{ x, z }) orelse self.makeChunk(x, z) catch @panic("chunk");
    }

    fn makeChunk(self: *Land, x: i32, z: i32) !*Chunk {
        const blocks = try gpa.alloc(i8, 32768);
        for (blocks, 0..) |*b, i| {
            const y: i32 = @intCast(i & 127);
            const bx: i32 = @intCast(i >> 11);
            const bz: i32 = @intCast((i >> 7) & 15);
            b.* = 0;
            if (y < 3 or y == 3 and ((bx * 7 + bz * 3 + x + z) & 15) == 0) b.* = if (y == 3) 44 else 1;
        }
        const c = try Chunk.initBlocks(gpa, &self.world, blocks, x, z);
        try self.chunks.put(gpa, .{ x, z }, c);
        return c;
    }

    pub fn chunkExists(_: *Land, x: i32, _: i32) bool {
        return x < 2;
    }
    pub fn provideChunk(self: *Land, _: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
        return getChunk(self, x, z);
    }
    pub fn prepareChunk(self: *Land, _: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
        return getChunk(self, x, z);
    }
    pub fn populate(_: *Land, _: mc.IChunkProvider, _: i32, _: i32) anyerror!void {}
    pub fn saveChunks(_: *Land, _: bool, _: ?mc.IProgressUpdate) anyerror!bool {
        return true;
    }
    pub fn unload100OldestChunks(_: *Land) anyerror!bool {
        return false;
    }
    pub fn canSave(_: *Land) bool {
        return false;
    }
    pub fn makeString(_: *Land) []const u8 {
        return "Land";
    }

    fn deinit(self: *Land) void {
        var it = self.chunks.valueIterator();
        while (it.next()) |c| c.*.deinit();
        self.chunks.deinit(gpa);
        self.world.world_accesses.deinit(gpa);
        self.world.weather_effects.deinit(gpa);
        self.world.loaded_entity_list.deinit(gpa);
    }
};

const Camera = struct {
    edge: f32 = 20,

    pub fn isBoundingBoxInFrustum(self: *Camera, box: *const AxisAlignedBB) bool {
        return box.min_x + box.min_z < self.edge;
    }
    pub fn setPosition(_: *Camera, _: f64, _: f64, _: f64) void {}
};

fn flags(r: *const mc.WorldRenderer) i32 {
    var bits: i32 = 0;
    for ([_]bool{ r.skip_render_pass[0], r.skip_render_pass[1], r.needs_update, r.is_in_frustum, r.is_visible, r.is_waiting_on_occlusion_query, r.is_initialized, r.is_chunk_lit }, 0..) |v, i| {
        if (v) bits |= @as(i32, 1) << @intCast(i);
    }
    return bits;
}

const Script = struct {
    it: fixture.Iterator,
    cov: fixture.Coverage = .{},
    global: *RenderGlobal = undefined,

    fn next(s: *Script, name: []const u8) !fixture.Record {
        const rec = s.it.next() orelse return error.FixtureEnded;
        try s.cov.handled(gpa, &rec);
        try std.testing.expectEqualStrings(name, rec.method);
        return rec;
    }

    // The log of the calls and the state they left.
    fn expect(s: *Script, name: []const u8) !void {
        const rec = try s.next(name);
        try rec.expectHashBytes(0, log.items);
        log.clearRetainingCapacity();

        const g = s.global;
        var state: std.ArrayList(u8) = .empty;
        defer state.deinit(gpa);
        if (g.world_renderers.len != 0) {
            for (g.world_renderers) |r| try state.print(gpa, "{d} {d} {d} {d} {d} {d}\n", .{ r.pos_x, r.pos_y, r.pos_z, r.chunk_index, r.gl_occlusion_query, flags(r) });
            try state.appendSlice(gpa, "sorted");
            for (g.sorted_world_renderers) |r| try state.print(gpa, " {d}", .{r.chunk_index});
            try state.appendSlice(gpa, "\nupdate");
            for (g.world_renderers_to_update.items) |r| try state.print(gpa, " {d}", .{r.?.chunk_index});
            try state.append(gpa, '\n');
        }
        for ([_]i32{ g.render_chunks_wide, g.render_chunks_tall, g.render_chunks_deep, g.min_block_x, g.min_block_y, g.min_block_z, g.max_block_x, g.max_block_y, g.max_block_z, g.render_distance, g.cloud_offset_x, g.world_renderers_check_index, g.frustrum_check_offset }) |v| {
            try state.print(gpa, "{d} ", .{v});
        }
        try state.print(gpa, "\n{s}\n", .{g.getDebugInfoRenders()});
        try state.print(gpa, "{s}\n", .{g.getDebugInfoEntities()});
        try rec.expectHashBytes(1, state.items);
    }
};

fn scramble(all: []const *mc.WorldRenderer, seed: i64) void {
    var r: java.Random = .init(seed);
    for (all) |o| {
        o.skip_render_pass[0] = r.nextIntBound(3) == 0;
        o.skip_render_pass[1] = r.nextIntBound(3) != 0;
        o.is_in_frustum = r.nextIntBound(4) != 0;
        o.is_visible = r.nextIntBound(5) != 0;
        o.needs_update = r.nextIntBound(4) == 0;
        o.is_initialized = r.nextBoolean();
        o.is_chunk_lit = r.nextBoolean();
        o.is_waiting_on_occlusion_query = r.nextIntBound(3) == 0;
    }
}

fn place(e: *Entity, x: f64, y: f64, z: f64) void {
    e.pos_x = x;
    e.pos_y = y;
    e.pos_z = z;
    e.last_tick_pos_x = x - 0.3;
    e.last_tick_pos_y = y - 0.2;
    e.last_tick_pos_z = z + 0.7;
    e.prev_pos_x = x - 0.6;
    e.prev_pos_y = y + 0.1;
    e.prev_pos_z = z + 0.4;
}

fn run(s: *Script) !void {
    var manager: mc.SoundManager = .init(gpa);
    defer manager.deinit();
    var settings: mc.GameSettings = .initEmpty();
    settings.render_distance = 3;
    settings.fancy_graphics = false;
    var player: mc.EntityPlayer = .{};
    const me = &player.base.base;
    place(me, 3.5, 5.25, -2.5);

    var game: mc.Minecraft = .{ .gpa = gpa, .io = std.testing.io, .snd_manager = &manager };
    game.game_settings = &settings;
    game.render_engine.hooks = &engine_hooks;
    game.effect_renderer = .init(gpa, null, null);
    game.effect_renderer.hooks = &effect_hooks;
    defer game.effect_renderer.deinit();
    game.ingame_gui.mc = &game;
    defer gpa.free(game.ingame_gui.record_playing);
    game.render_view_entity = &player;

    mc.GLAllocation.display_lists.clearRetainingCapacity();
    defer mc.GLAllocation.display_lists.clearAndFree(gpa);

    var global: RenderGlobal = try .init(&game, &game.render_engine);
    defer global.deinit();
    s.global = &global;
    try s.expect("new");

    var surface: mc.WorldProvider = .{ .gpa = gpa };
    for (&surface.light_brightness_table, 0..) |*v, i| v.* = @as(f32, @floatFromInt(i)) / 16.0;
    var climate: mc.WorldChunkManagerHell = .init(gpa, mc.BiomeGenBase.plains, 0.8, 0.4);
    defer climate.base.deinit();
    surface.world_chunk_mgr = &climate.base;

    var land: Land = .{ .world = .{ .rand = .init(9), .gpa = gpa }, .info = .{ .gpa = gpa } };
    defer land.deinit();
    land.vtable.getChunkFromChunkCoords = Land.getChunk;
    const world = &land.world;
    world.light_hooks = .{ .ptr = &land, .vtable = &land.vtable };
    world.chunk_provider = .from(Land, &land);
    world.world_info = &land.info;
    world.provider = &surface;
    game.the_world = world;

    global.changeWorld(world);
    try s.expect("changeWorld");
    world.addWorldAccess(.from(Recorder, &land.recorder));

    global.markBlockAndNeighborsNeedsUpdate(5, 3, 5);
    try s.expect("markBlockAndNeighborsNeedsUpdate");

    var camera: Camera = .{};
    const view = mc.ICamera.from(Camera, &camera);
    const viewer = &player.base;
    global.clipRenderersByFrustrum(view, 0.5);
    try s.expect("clip");

    for (0..4) |_| {
        _ = global.updateRenderers(viewer, false);
        try s.expect("updateRenderers");
    }
    _ = global.updateRenderers(viewer, true);
    try s.expect("updateRenderers");
    for (0..2) |pass| {
        _ = global.sortAndRender(viewer, @intCast(pass), 0.25);
        try s.expect("sortAndRender");
    }

    const moves = [_][3]f64{ .{ 3.5, 5.25, -2.5 }, .{ 7.6, 5.25, -2.5 }, .{ -170.2, 70.0, 333.9 }, .{ -170.2, 70.0, 337.0 }, .{ 12.0, -3.0, 9.0 } };
    for (moves, 0..) |move, m| {
        place(me, move[0], move[1], move[2]);
        scramble(global.world_renderers, @intCast(100 + m));
        settings.advanced_opengl = m % 2 == 0 or m == 3;
        for (0..3) |k| {
            global.updateClouds();
            _ = global.sortAndRender(viewer, @intCast(k % 2), 0.625);
            try s.expect("move");
        }
        settings.anaglyph = m == 2;
        mc.EntityRenderer.anaglyph_field = @intCast(m % 2);
        _ = global.sortAndRender(viewer, 0, 0.5);
        try s.expect("anaglyphSort");
        settings.anaglyph = false;
    }
    settings.advanced_opengl = false;

    place(me, 3.5, 5.25, -2.5);
    for (0..3) |i| {
        scramble(global.world_renderers, @intCast(200 + i));
        for (global.world_renderers, 0..) |r, j| r.is_chunk_lit = (j + i) % 7 == 0;
        global.updateAllRenderers();
        try s.expect("updateAll");
        camera.edge = -10.0 + @as(f32, @floatFromInt(i)) * 25.0;
        global.clipRenderersByFrustrum(view, 0.5);
        try s.expect("clip");
        _ = global.updateRenderers(viewer, i == 2);
        try s.expect("updateRenderers");
    }
    const ranges = [_][6]i32{ .{ -40, -20, -40, -38, 2, -33 }, .{ 0, 0, 0, 0, 0, 0 }, .{ 70, 120, 70, 90, 140, 90 }, .{ -1, 15, -1, 16, 16, 16 } };
    for (ranges) |g| {
        for (global.world_renderers) |r| r.needs_update = false;
        global.markBlockRangeNeedsUpdate(g[0], g[1], g[2], g[3], g[4], g[5]);
        try s.expect("markRange");
    }

    var things: [12]Entity = undefined;
    for (&things, 0..) |*t, i| {
        t.* = .{};
        t.entity_id = @intCast(i);
        t.pos_x = @as(f64, @floatFromInt(i)) * 6.0 - 20.0;
        t.pos_y = switch (i) {
            3 => -50.0,
            4 => 200.0,
            9 => 900.0,
            else => 4.0,
        };
        t.pos_z = if (i == 9) 900.0 else 2.0;
        t.ignore_frustum_check = i % 3 == 0;
        _ = t.bounding_box.setBounds(t.pos_x, t.pos_y, t.pos_z, t.pos_x + 1.0, t.pos_y + 1.0, t.pos_z + 1.0);
        try world.loaded_entity_list.append(gpa, t);
    }
    try world.loaded_entity_list.append(gpa, me);
    me.entity_id = 77;
    _ = me.bounding_box.setBounds(3.0, 4.0, -3.0, 4.0, 6.0, -2.0);
    try world.weather_effects.append(gpa, &things[1]);
    try world.weather_effects.append(gpa, &things[9]);
    for (0..5) |i| {
        settings.third_person_view = i == 4;
        camera.edge = 20.0;
        global.renderEntities(mc.Vec3D.createVectorHelper(1.0, 4.0, 2.0), view, 0.75);
        print("pos", .{});
        const M = RenderGlobal.RenderManager;
        const T = mc.TileEntityRenderer;
        doubles(&.{ M.render_pos_x, M.render_pos_y, M.render_pos_z, T.static_player_x, T.static_player_y, T.static_player_z });
        print("\n", .{});
        try s.expect("renderEntities");
    }

    const particles = [_][3]f64{ .{ 4.0, 5.0, -2.0 }, .{ 19.5, 5.25, -2.5 }, .{ 19.6, 5.25, -2.5 }, .{ 3.5, -20.0, -2.5 } };
    const names = [_][]const u8{ "bubble", "smoke", "note", "portal", "explode", "flame", "lava", "footstep", "splash", "largesmoke", "reddust", "snowballpoof", "snowshovel", "slime", "heart", "nothing" };
    for (names, 0..) |name, n| {
        for (particles, 0..) |p, i| {
            if (i > 0 and n != 1) continue;
            global.spawnParticle(name, p[0], p[1], p[2], 0.1, -0.2, 0.3);
            const rec = try s.next("spawnParticle");
            try rec.expectHashBytes(0, log.items);
            log.clearRetainingCapacity();
        }
    }

    const sounds = [_][4]f64{ .{ 4.0, 5.0, -2.0, 1.0 }, .{ 19.5, 5.25, -2.5, 1.0 }, .{ 19.6, 5.25, -2.5, 0.5 }, .{ 30.0, 5.25, -2.5, 2.0 } };
    for (sounds) |p| {
        global.playSound("step.stone", p[0], p[1], p[2], @floatCast(p[3]), 0.9);
        try s.expect("playSound");
    }
    global.playRecord("cat", 1, -2, 3);
    print("message {s}\n", .{game.ingame_gui.record_playing});
    try s.expect("playRecord");
    global.playRecord(null, 4, 5, 6);
    try s.expect("playRecord");

    const events = [_][2]i32{ .{ 1000, 0 }, .{ 1001, 0 }, .{ 1002, 0 }, .{ 1003, 0 }, .{ 1003, 1 }, .{ 1003, 2 }, .{ 1003, 3 }, .{ 1004, 0 }, .{ 1005, 2256 }, .{ 1005, 2257 }, .{ 1005, 1 }, .{ 1005, 0 }, .{ 2000, 0 }, .{ 2000, 1 }, .{ 2000, 5 }, .{ 2000, 7 }, .{ 2000, -1 }, .{ 2001, 0 }, .{ 2001, 1 }, .{ 2001, 18 + (2 << 8) }, .{ 2001, 20 + (255 << 8) }, .{ 1234, 0 } };
    for (events) |e| {
        global.playAuxSFX(null, e[0], 2, 6, -3, e[1]);
        try s.expect("auxSFX");
    }

    var hit: mc.MovingObjectPosition = .{ .type_of_hit = .tile, .hit_vec = .createVector(0, 0, 0) };
    const targets = [_][3]i32{ .{ 2, 2, 3 }, .{ 5, 100, 5 }, .{ 0, 3, 0 } };
    for (targets) |t| {
        hit.type_of_hit = .tile;
        hit.block_x = t[0];
        hit.block_y = t[1];
        hit.block_z = t[2];
        hit.side_hit = 1;
        global.drawSelectionBox(&player, hit, 0, null, 0.5);
        try s.expect("selectionBox");
        for (0..2) |pass| {
            for ([_]f32{ 0.0, 0.55 }) |damage| {
                global.damage_partial_time = damage;
                var stack: mc.ItemStack = .init(1, 1, 0);
                global.drawBlockBreaking(&player, hit, @intCast(pass), if (pass == 1 and damage > 0.0) &stack else null, 0.5);
                try s.expect("blockBreaking");
            }
        }
    }
    hit.type_of_hit = .entity;
    global.drawSelectionBox(&player, hit, 0, null, 0.5);
    try s.expect("selectionBox");
    hit.type_of_hit = .tile;
    global.drawSelectionBox(&player, hit, 1, null, 0.5);
    try s.expect("selectionBox");

    const times = [_]i64{ 0, 6000, 12000, 12800, 13500, 18000, 23000 };
    const sky = try mc.WorldProviderSky.init(gpa);
    defer gpa.destroy(sky);
    sky.base.world_chunk_mgr = &climate.base;
    const hell = try mc.WorldProviderHell.init(gpa);
    defer gpa.destroy(hell);
    hell.base.world_chunk_mgr = &climate.base;
    hell.base.is_nether = true;
    const providers = [_]*mc.WorldProvider{ &surface, &sky.base, &hell.base };
    for (providers, 0..) |provider, p| {
        world.provider = provider;
        for (times, 0..) |time, t| {
            if (p > 0 and t != 2) continue;
            land.info.setWorldTime(time);
            for (0..2) |anaglyph| {
                settings.anaglyph = anaglyph == 1;
                world.raining_strength = if (t % 3 == 0) 0.0 else 0.4;
                global.renderSky(0.25);
                try s.expect("sky");
                for (0..2) |fancy| {
                    settings.fancy_graphics = fancy == 1;
                    const tf: f64 = @floatFromInt(t);
                    place(me, tf * 30000.7 - 61000.0, 60.0 + tf * 12.0, -tf * 7777.3 + 2.5);
                    for (0..t * 500) |_| global.updateClouds();
                    global.renderClouds(0.25);
                    try s.expect("clouds");
                }
            }
        }
    }
    world.provider = &surface;
    settings.anaglyph = false;
    settings.fancy_graphics = true;
    place(me, 3.5, 5.25, -2.5);

    settings.render_distance = 2;
    global.loadRenderers();
    try s.expect("loadRenderers");
    _ = global.updateRenderers(viewer, false);
    try s.expect("updateRenderers");

    try global.func_28137_f();
    print("lists [", .{});
    for (mc.GLAllocation.display_lists.items, 0..) |v, i| print("{s}{d}", .{ if (i == 0) "" else ", ", v });
    print("]\n", .{});
    try s.expect("deleteLists");

    print("cloud fog {}\n", .{global.func_27307_a(1.0, -2.0, std.math.nan(f64), 0.5)});
    try s.expect("func_27307_a");

    global.changeWorld(null);
    print("accesses {d}\n", .{world.world_accesses.items.len});
    try s.expect("changeWorldNull");

    // The same world again: entities at the edge of the chunks there are, every side of a block, and nobody to see.
    global.changeWorld(world);
    try s.expect("changeWorldAgain");

    world.loaded_entity_list.clearRetainingCapacity();
    world.weather_effects.clearRetainingCapacity();
    var late: [3]Entity = undefined;
    for (&late, [_]f64{ 31.9, 32.0, 40.0 }, 20..) |*t, x, id| {
        t.* = .{};
        t.entity_id = @intCast(id);
        t.pos_x = x;
        t.pos_y = 4.0;
        t.pos_z = 2.0;
        t.ignore_frustum_check = true;
        _ = t.bounding_box.setBounds(x, 4.0, 2.0, x + 1.0, 5.0, 3.0);
        try world.loaded_entity_list.append(gpa, t);
    }
    for (0..3) |_| {
        global.renderEntities(mc.Vec3D.createVectorHelper(1.0, 4.0, 2.0), view, 0.75);
        try s.expect("missingChunk");
    }

    hit.block_x = 2;
    hit.block_y = 2;
    hit.block_z = 3;
    var side: i32 = -1;
    while (side < 7) : (side += 1) {
        hit.side_hit = side;
        var stack: mc.ItemStack = .init(1, 1, 0);
        global.drawBlockBreaking(&player, hit, 1, &stack, 0.5);
        try s.expect("breakingSide");
    }

    for (0..2) |i| {
        game.render_view_entity = if (i == 0) null else &player;
        global.spawnParticle("smoke", 4.0, 5.0, -2.0, 0.1, -0.2, 0.3);
        try s.expect("viewerParticle");
    }

    global.changeWorld(null);
    try s.expect("changeWorldNull");
}

test "the world is drawn around the viewer as b1.7.3 does" {
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.opaqueCubeLookup = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightOpacity = @splat(0);
    Block.canBlockGrass = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();
    mc.BiomeGenBase.clinit();

    const saved_items = mc.Item.itemsList;
    defer mc.Item.itemsList = saved_items;
    mc.Item.itemsList = @splat(null);
    var record13: mc.ItemRecord = undefined;
    record13.init(2000, "13");
    var record_cat: mc.ItemRecord = undefined;
    record_cat.init(2001, "cat");
    var snowball: mc.Item = undefined;
    snowball.init(.snowball, 76);
    var slime: mc.Item = undefined;
    slime.init(.snowball, 85);

    const old_minecraft = mc.Minecraft.the_minecraft;
    mc.Minecraft.the_minecraft = null;
    defer mc.Minecraft.the_minecraft = old_minecraft;
    const old_random = java.Math.random_source;
    defer java.Math.random_source = old_random;
    java.Math.random_source = .init(12);
    const old_updates = mc.WorldRenderer.chunks_updated;
    defer mc.WorldRenderer.chunks_updated = old_updates;
    const old_anaglyph = mc.EntityRenderer.anaglyph_field;
    defer mc.EntityRenderer.anaglyph_field = old_anaglyph;

    const T = mc.TileEntityRenderer;
    const saved_tiles = .{ T.instance, T.static_player_x, T.static_player_y, T.static_player_z };
    defer T.instance, T.static_player_x, T.static_player_y, T.static_player_z = saved_tiles;
    T.instance, T.static_player_x, T.static_player_y, T.static_player_z = .{ .{}, 0, 0, 0 };
    const M = RenderGlobal.RenderManager;
    M.render_pos_x, M.render_pos_y, M.render_pos_z = .{ 0, 0, 0 };

    RenderGlobal.GL11.sink = globalSink;
    defer RenderGlobal.GL11.sink = null;
    defer RenderGlobal.GL11.arb_occlusion = false;
    Tessellator.GL11.sink = tessellatorSink;
    defer Tessellator.GL11.sink = null;
    mc.WorldRenderer.GL11.sink = worldSink;
    defer mc.WorldRenderer.GL11.sink = null;
    mc.RenderList.GL11.sink = listSink;
    defer mc.RenderList.GL11.sink = null;
    mc.GLAllocation.GL11.gen_lists = genLists;
    defer mc.GLAllocation.GL11.gen_lists = null;
    mc.GLAllocation.GL11.delete_lists = deleteLists;
    defer mc.GLAllocation.GL11.delete_lists = null;
    mc.RenderHelper.hook = lighting;
    defer mc.RenderHelper.hook = null;
    mc.EntityRenderer.clock = &clock;
    defer mc.EntityRenderer.clock = null;
    RenderGlobal.RenderManager.sink = managerSink;
    defer RenderGlobal.RenderManager.sink = null;
    RenderGlobal.new_particle = newParticle;
    defer RenderGlobal.new_particle = null;
    mc.SoundManager.stand_in = sound;
    defer mc.SoundManager.stand_in = null;
    defer log.clearAndFree(gpa);

    var s: Script = .{ .it = fixture.iter(@embedFile("fixtures/RenderGlobal.tsv")) };
    defer s.cov.deinit(gpa);

    for (0..2) |occlusion| {
        RenderGlobal.GL11.arb_occlusion = occlusion == 1;
        lists = 0;
        queries = .init(5);
        now = 1000000;
        try run(&s);
    }
    try std.testing.expect(s.it.next() == null);
    try s.cov.finish();
}
