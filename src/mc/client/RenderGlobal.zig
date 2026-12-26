const std = @import("std");

const java = @import("java");

const int = java.int;
const nio = java.nio;
const oop = java.oop;

const Block = @import("../block/Block.zig");
const BlockLeaves = @import("../block/BlockLeaves.zig");
const Blocks = @import("../block/Blocks.zig");
const StepSound = @import("../block/StepSound.zig");
const TileEntity = @import("../block/TileEntity.zig");
const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const EntityBubbleFX = @import("../entity/EntityBubbleFX.zig");
const EntityExplodeFX = @import("../entity/EntityExplodeFX.zig");
const EntityFX = @import("../entity/EntityFX.zig");
const EntityFlameFX = @import("../entity/EntityFlameFX.zig");
const EntityFootStepFX = @import("../entity/EntityFootStepFX.zig");
const EntityHeartFX = @import("../entity/EntityHeartFX.zig");
const EntityLavaFX = @import("../entity/EntityLavaFX.zig");
const EntityNoteFX = @import("../entity/EntityNoteFX.zig");
const EntityPortalFX = @import("../entity/EntityPortalFX.zig");
const EntityReddustFX = @import("../entity/EntityReddustFX.zig");
const EntitySlimeFX = @import("../entity/EntitySlimeFX.zig");
const EntitySmokeFX = @import("../entity/EntitySmokeFX.zig");
const EntitySnowShovelFX = @import("../entity/EntitySnowShovelFX.zig");
const EntitySplashFX = @import("../entity/EntitySplashFX.zig");
const Item = @import("../item/Item.zig");
const ItemRecord = @import("../item/ItemRecord.zig");
const ItemStack = @import("../item/ItemStack.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const MathHelper = @import("../util/MathHelper.zig");
const MovingObjectPosition = @import("../util/MovingObjectPosition.zig");
const Vec3D = @import("../util/Vec3D.zig");
const World = @import("../world/World.zig");
const WorldProvider = @import("../world/WorldProvider.zig");
const EffectRenderer = @import("EffectRenderer.zig");
const EntityRenderer = @import("EntityRenderer.zig");
const EntitySorter = @import("EntitySorter.zig");
const FontRenderer = @import("Gui.zig").FontRenderer;
const GameSettings = @import("GameSettings.zig");
const GLAllocation = @import("GLAllocation.zig");
const ICamera = @import("ICamera.zig");
const Minecraft = @import("Minecraft.zig");
const RenderBlocks = @import("RenderBlocks.zig");
const RenderEngine = @import("RenderEngine.zig");
const RenderHelper = @import("RenderHelper.zig");
const RenderList = @import("RenderList.zig");
const RenderSorter = @import("RenderSorter.zig");
const Tessellator = @import("Tessellator.zig");
const TileEntityRenderer = @import("TileEntityRenderer.zig");
const WorldRenderer = @import("WorldRenderer.zig");

const RenderGlobal = @This();

const pi_f: f32 = @floatCast(std.math.pi);
const tessellator = &Tessellator.instance;

const gl11 = @import("GL11.zig");

pub const GL11 = struct {
    const GL_ONE: i32 = 1;
    const GL_SRC_COLOR: i32 = 768;
    const GL_SRC_ALPHA: i32 = 770;
    const GL_ONE_MINUS_SRC_ALPHA: i32 = 771;
    const GL_DST_COLOR: i32 = 774;
    const GL_CULL_FACE: i32 = 2884;
    const GL_LIGHTING: i32 = 2896;
    const GL_FOG: i32 = 2912;
    const GL_ALPHA_TEST: i32 = 3008;
    const GL_BLEND: i32 = 3042;
    const GL_TEXTURE_2D: i32 = 3553;
    const GL_COMPILE: i32 = 4864;
    const GL_FLAT: i32 = 7424;
    const GL_SMOOTH: i32 = 7425;
    const GL_POLYGON_OFFSET_FILL: i32 = 32823;
    const GL_QUERY_RESULT: i32 = 34918;
    const GL_QUERY_RESULT_AVAILABLE: i32 = 34919;
    const GL_SAMPLES_PASSED: i32 = 35092;

    pub const GlCall = union(enum) {
        push_matrix,
        pop_matrix,
        new_list: [2]i32,
        end_list,
        call_list: i32,
        enable: i32,
        disable: i32,
        color_mask: [4]bool,
        depth_mask: bool,
        translatef: [3]f32,
        rotatef: [4]f32,
        scalef: [3]f32,
        color3f: [3]f32,
        color4f: [4]f32,
        blend_func: [2]i32,
        shade_model: i32,
        bind_texture: [2]i32,
        polygon_offset: [2]f32,
        line_width: f32,
        // ARBOcclusionQuery
        gen_queries: *nio.IntBuffer,
        get_query_object: [2]i32,
        begin_query: [2]i32,
        end_query: i32,
    };

    // Receives the calls in place of the GL context; get_query_object is answered by it.
    pub var sink: ?*const fn (GlCall) i32 = null;
    // OpenGlCapsChecker.checkARBOcclusion
    pub var arb_occlusion: bool = false;

    fn emit(call: GlCall) i32 {
        const target = GL11.sink orelse return gl11.dispatch(call);
        return target(call);
    }
    fn send(call: GlCall) void {
        _ = emit(call);
    }
    fn glPushMatrix() void {
        send(.push_matrix);
    }
    fn glPopMatrix() void {
        send(.pop_matrix);
    }
    fn glNewList(list: i32, mode: i32) void {
        send(.{ .new_list = .{ list, mode } });
    }
    fn glEndList() void {
        send(.end_list);
    }
    fn glCallList(list: i32) void {
        send(.{ .call_list = list });
    }
    fn glEnable(cap: i32) void {
        send(.{ .enable = cap });
    }
    fn glDisable(cap: i32) void {
        send(.{ .disable = cap });
    }
    fn glColorMask(r: bool, g: bool, b: bool, a: bool) void {
        send(.{ .color_mask = .{ r, g, b, a } });
    }
    fn glDepthMask(flag: bool) void {
        send(.{ .depth_mask = flag });
    }
    fn glTranslatef(x: f32, y: f32, z: f32) void {
        send(.{ .translatef = .{ x, y, z } });
    }
    fn glRotatef(a: f32, x: f32, y: f32, z: f32) void {
        send(.{ .rotatef = .{ a, x, y, z } });
    }
    fn glScalef(x: f32, y: f32, z: f32) void {
        send(.{ .scalef = .{ x, y, z } });
    }
    fn glColor3f(r: f32, g: f32, b: f32) void {
        send(.{ .color3f = .{ r, g, b } });
    }
    fn glColor4f(r: f32, g: f32, b: f32, a: f32) void {
        send(.{ .color4f = .{ r, g, b, a } });
    }
    fn glBlendFunc(src: i32, dst: i32) void {
        send(.{ .blend_func = .{ src, dst } });
    }
    fn glShadeModel(mode: i32) void {
        send(.{ .shade_model = mode });
    }
    fn glBindTexture(target: i32, texture: i32) void {
        send(.{ .bind_texture = .{ target, texture } });
    }
    fn glPolygonOffset(factor: f32, units: f32) void {
        send(.{ .polygon_offset = .{ factor, units } });
    }
    fn glLineWidth(width: f32) void {
        send(.{ .line_width = width });
    }
    fn glGenQueriesARB(names: *nio.IntBuffer) void {
        send(.{ .gen_queries = names });
    }
    fn glGetQueryObjectuARB(id: i32, pname: i32, out: *nio.IntBuffer) void {
        out.data[@intCast(out.position)] = emit(.{ .get_query_object = .{ id, pname } });
    }
    fn glBeginQueryARB(target: i32, id: i32) void {
        send(.{ .begin_query = .{ target, id } });
    }
    fn glEndQueryARB(target: i32) void {
        send(.{ .end_query = target });
    }
};

pub const RenderManager = @import("RenderManager.zig");

fn renderManager(call: RenderManager.ManagerCall) void {
    if (RenderManager.sink) |target| return target(call);
    const manager = &RenderManager.instance;
    switch (call) {
        .func_852_a => |world| manager.func_852_a(world),
        .cache_active_render_info => |c| manager.cacheActiveRenderInfo(c.world, c.engine, c.font, c.viewer, c.settings, c.partial),
        .render_entity => |c| manager.renderEntity(c.entity, c.partial),
        .render_entity_with_pos_yaw => unreachable,
    }
}

// What the `new Entity...FX(...)` of spawnParticle takes.
pub const Particle = struct {
    class: Class,
    engine: ?*RenderEngine = null,
    world: ?*World,
    x: f64,
    y: f64,
    z: f64,
    vx: f64 = 0,
    vy: f64 = 0,
    vz: f64 = 0,
    scale: ?f32 = null,
    item: ?*Item = null,

    pub const Class = enum { bubble, smoke, note, portal, explode, flame, lava, footstep, splash, reddust, slime, snow_shovel, heart };
};
// Lets a test stand in for the particle classes.
pub var new_particle: ?*const fn (Particle) EffectRenderer.Fx = null;

fn newParticle(p: Particle) EffectRenderer.Fx {
    if (new_particle) |make| return make(p);
    const w = p.world.?;
    const fx: *EntityFX = switch (p.class) {
        .bubble => &EntityBubbleFX.init(w, p.x, p.y, p.z, p.vx, p.vy, p.vz).base,
        .smoke => &EntitySmokeFX.initScaled(w, p.x, p.y, p.z, p.vx, p.vy, p.vz, p.scale orelse 1.0).base,
        .note => &EntityNoteFX.init(w, p.x, p.y, p.z, p.vx, p.vy, p.vz).base,
        .portal => &EntityPortalFX.init(w, p.x, p.y, p.z, p.vx, p.vy, p.vz).base,
        .explode => &EntityExplodeFX.init(w, p.x, p.y, p.z, p.vx, p.vy, p.vz).base,
        .flame => &EntityFlameFX.init(w, p.x, p.y, p.z, p.vx, p.vy, p.vz).base,
        .lava => &EntityLavaFX.init(w, p.x, p.y, p.z).base,
        .footstep => &EntityFootStepFX.init(p.engine.?, w, p.x, p.y, p.z).base,
        .splash => &EntitySplashFX.init(w, p.x, p.y, p.z, p.vx, p.vy, p.vz).base.base,
        .reddust => &EntityReddustFX.init(w, p.x, p.y, p.z, @floatCast(p.vx), @floatCast(p.vy), @floatCast(p.vz)).base,
        .slime => &EntitySlimeFX.init(w, p.x, p.y, p.z, p.item.?).base,
        .snow_shovel => &EntitySnowShovelFX.init(w, p.x, p.y, p.z, p.vx, p.vy, p.vz).base,
        .heart => &EntityHeartFX.init(w, p.x, p.y, p.z, p.vx, p.vy, p.vz).base,
    };
    return fx.handle();
}

// Lets a test stand in for the class, as a Java subclass would.
pub const Call = union(enum) {
    func_27307_a: struct { x: f64, y: f64, z: f64, partial: f32 },
    render_sky: f32,
    clip_renderers_by_frustrum: struct { camera: ICamera, partial: f32 },
    update_renderers: struct { viewer: *EntityLiving, all: bool },
    sort_and_render: struct { viewer: *EntityLiving, pass: i32, partial: f64 },
    render_entities: struct { from: Vec3D, camera: ICamera, partial: f32 },
    render_all_render_lists: struct { pass: i32, partial: f64 },
    draw_block_breaking: Highlight,
    draw_selection_box: Highlight,
    render_clouds: f32,
    load_renderers,
};
pub const Highlight = struct { player: *EntityPlayer, hit: MovingObjectPosition, pass: i32, stack: ?*ItemStack, partial: f32 };

// What it returns answers the three methods that return something.
pub var sink: ?*const fn (Call) i32 = null;

gpa: std.mem.Allocator = std.heap.smp_allocator,
tile_entities: std.ArrayList(*TileEntity) = .empty,
world_obj: ?*World = null,
render_engine: *RenderEngine = undefined,
world_renderers_to_update: std.ArrayList(?*WorldRenderer) = .empty,
sorted_world_renderers: []*WorldRenderer = &.{},
world_renderers: []*WorldRenderer = &.{},
// The objects behind the two arrays, which Java leaves to its collector.
renderer_storage: []WorldRenderer = &.{},
render_chunks_wide: i32 = 0,
render_chunks_tall: i32 = 0,
render_chunks_deep: i32 = 0,
gl_render_list_base: i32 = 0,
mc: *Minecraft = undefined,
global_render_blocks: RenderBlocks = .{},
gl_occlusion_query_base: nio.IntBuffer = .{ .data = &.{}, .limit = 0 },
occlusion_enabled: bool = false,
cloud_offset_x: i32 = 0,
star_gl_call_list: i32 = 0,
gl_sky_list: i32 = 0,
gl_sky_list2: i32 = 0,
min_block_x: i32 = 0,
min_block_y: i32 = 0,
min_block_z: i32 = 0,
max_block_x: i32 = 0,
max_block_y: i32 = 0,
max_block_z: i32 = 0,
render_distance: i32 = -1,
render_entities_startup_counter: i32 = 2,
count_entities_total: i32 = 0,
count_entities_rendered: i32 = 0,
count_entities_hidden: i32 = 0,
occlusion_result: nio.IntBuffer = .{ .data = &.{}, .limit = 0 },
renderers_loaded: i32 = 0,
renderers_being_clipped: i32 = 0,
renderers_being_occluded: i32 = 0,
renderers_being_rendered: i32 = 0,
renderers_skipping_render_pass: i32 = 0,
world_renderers_check_index: i32 = 0,
gl_render_lists: std.ArrayList(*WorldRenderer) = .empty,
all_render_lists: [4]RenderList = undefined,
gl_dummy_list: i32 = 0,
prev_sort_x: f64 = -9999.0,
prev_sort_y: f64 = -9999.0,
prev_sort_z: f64 = -9999.0,
damage_partial_time: f32 = 0,
frustrum_check_offset: i32 = 0,
debug_renders_buf: [96]u8 = undefined,
debug_entities_buf: [96]u8 = undefined,

/// java: RenderGlobal.<init>(LMinecraft;LRenderEngine;)V
pub fn init(mc: *Minecraft, render_engine: *RenderEngine) !RenderGlobal {
    const gpa = mc.gpa;
    var self: RenderGlobal = .{ .gpa = gpa };
    self.occlusion_result = try GLAllocation.createDirectIntBuffer(gpa, 64);
    for (&self.all_render_lists) |*list| list.* = try .init(gpa);
    self.gl_dummy_list = try GLAllocation.generateDisplayLists(gpa, 1);

    self.mc = mc;
    self.render_engine = render_engine;
    const var3: i32 = 64;
    self.gl_render_list_base = try GLAllocation.generateDisplayLists(gpa, var3 * var3 * var3 * 3);
    self.occlusion_enabled = GL11.arb_occlusion;
    if (self.occlusion_enabled) {
        self.occlusion_result.clear();
        self.gl_occlusion_query_base = try GLAllocation.createDirectIntBuffer(gpa, var3 * var3 * var3);
        self.gl_occlusion_query_base.clear();
        self.gl_occlusion_query_base.position = 0;
        self.gl_occlusion_query_base.limit = var3 * var3 * var3;
        GL11.glGenQueriesARB(&self.gl_occlusion_query_base);
    }

    self.star_gl_call_list = try GLAllocation.generateDisplayLists(gpa, 3);
    GL11.glPushMatrix();
    GL11.glNewList(self.star_gl_call_list, GL11.GL_COMPILE);
    renderStars();
    GL11.glEndList();
    GL11.glPopMatrix();
    self.gl_sky_list = self.star_gl_call_list +% 1;
    GL11.glNewList(self.gl_sky_list, GL11.GL_COMPILE);
    const var6: i32 = 64;
    const var7: i32 = 256 / var6 + 2;
    var var5: f32 = 16.0;

    var var8: i32 = -var6 * var7;
    while (var8 <= var6 * var7) : (var8 += var6) {
        var var9: i32 = -var6 * var7;
        while (var9 <= var6 * var7) : (var9 += var6) {
            tessellator.startDrawingQuads();
            tessellator.addVertex(d(var8 + 0), var5, d(var9 + 0));
            tessellator.addVertex(d(var8 + var6), var5, d(var9 + 0));
            tessellator.addVertex(d(var8 + var6), var5, d(var9 + var6));
            tessellator.addVertex(d(var8 + 0), var5, d(var9 + var6));
            tessellator.draw();
        }
    }

    GL11.glEndList();
    self.gl_sky_list2 = self.star_gl_call_list +% 2;
    GL11.glNewList(self.gl_sky_list2, GL11.GL_COMPILE);
    var5 = -16.0;
    tessellator.startDrawingQuads();

    var8 = -var6 * var7;
    while (var8 <= var6 * var7) : (var8 += var6) {
        var var9: i32 = -var6 * var7;
        while (var9 <= var6 * var7) : (var9 += var6) {
            tessellator.addVertex(d(var8 + var6), var5, d(var9 + 0));
            tessellator.addVertex(d(var8 + 0), var5, d(var9 + 0));
            tessellator.addVertex(d(var8 + 0), var5, d(var9 + var6));
            tessellator.addVertex(d(var8 + var6), var5, d(var9 + var6));
        }
    }

    tessellator.draw();
    GL11.glEndList();
    return self;
}

pub fn deinit(self: *RenderGlobal) void {
    const gpa = self.gpa;
    self.freeRenderers();
    self.tile_entities.deinit(gpa);
    self.world_renderers_to_update.deinit(gpa);
    self.gl_render_lists.deinit(gpa);
    for (&self.all_render_lists) |*list| list.deinit(gpa);
    self.occlusion_result.deinit(gpa);
    if (self.occlusion_enabled) self.gl_occlusion_query_base.deinit(gpa);
}

fn freeRenderers(self: *RenderGlobal) void {
    for (self.renderer_storage) |*r| r.deinit(self.gpa);
    self.gpa.free(self.renderer_storage);
    self.gpa.free(self.world_renderers);
    self.gpa.free(self.sorted_world_renderers);
    self.renderer_storage = &.{};
    self.world_renderers = &.{};
    self.sorted_world_renderers = &.{};
}

fn d(v: i32) f64 {
    return @floatFromInt(v);
}

fn f(v: i32) f32 {
    return @floatFromInt(v);
}

fn oom() noreturn {
    @panic("OutOfMemoryError");
}

/// java: RenderGlobal.renderStars()V
fn renderStars() void {
    var var1: java.Random = .init(10842);
    tessellator.startDrawingQuads();

    var var3: i32 = 0;
    while (var3 < 1500) : (var3 += 1) {
        var var4: f64 = var1.nextFloat() * 2.0 - 1.0;
        var var6: f64 = var1.nextFloat() * 2.0 - 1.0;
        var var8: f64 = var1.nextFloat() * 2.0 - 1.0;
        const var10: f64 = 0.25 + var1.nextFloat() * 0.25;
        var var12 = var4 * var4 + var6 * var6 + var8 * var8;
        if (var12 < 1.0 and var12 > 0.01) {
            var12 = 1.0 / java.Math.sqrt(var12);
            var4 *= var12;
            var6 *= var12;
            var8 *= var12;
            const var14 = var4 * 100.0;
            const var16 = var6 * 100.0;
            const var18 = var8 * 100.0;
            const var20 = java.StrictMath.atan2(var4, var8);
            const var22 = java.Math.sin(var20);
            const var24 = java.Math.cos(var20);
            const var26 = java.StrictMath.atan2(java.Math.sqrt(var4 * var4 + var8 * var8), var6);
            const var28 = java.Math.sin(var26);
            const var30 = java.Math.cos(var26);
            const var32 = var1.nextDouble() * @as(f64, std.math.pi) * 2.0;
            const var34 = java.Math.sin(var32);
            const var36 = java.Math.cos(var32);

            var var38: i32 = 0;
            while (var38 < 4) : (var38 += 1) {
                const var39: f64 = 0.0;
                const var41 = d((var38 & 2) - 1) * var10;
                const var43 = d(((var38 + 1) & 2) - 1) * var10;
                const var47 = var41 * var36 - var43 * var34;
                const var49 = var43 * var36 + var41 * var34;
                const var53 = var47 * var28 + var39 * var30;
                const var55 = var39 * var28 - var47 * var30;
                const var57 = var55 * var22 - var49 * var24;
                const var61 = var49 * var22 + var55 * var24;
                tessellator.addVertex(var14 + var57, var16 + var53, var18 + var61);
            }
        }
    }

    tessellator.draw();
}

/// java: RenderGlobal.changeWorld(LWorld;)V
pub fn changeWorld(self: *RenderGlobal, var1: ?*World) void {
    if (self.world_obj) |world| {
        world.removeWorldAccess(.from(RenderGlobal, self));
    }

    self.prev_sort_x = -9999.0;
    self.prev_sort_y = -9999.0;
    self.prev_sort_z = -9999.0;
    renderManager(.{ .func_852_a = var1 });
    self.world_obj = var1;
    self.global_render_blocks = if (var1) |world| .init(world.blockAccess()) else .initEmpty();
    if (var1) |world| {
        world.addWorldAccess(.from(RenderGlobal, self));
        self.loadRenderers();
    }
}

/// java: RenderGlobal.loadRenderers()V
pub fn loadRenderers(self: *RenderGlobal) void {
    if (sink) |s| {
        _ = s(.load_renderers);
        return;
    }
    const gpa = self.gpa;
    oop.cast(BlockLeaves, Block.blocksList[Blocks.id.leaves].?).setGraphicsLevel(self.mc.game_settings.fancy_graphics);
    self.render_distance = self.mc.game_settings.render_distance;
    for (self.world_renderers) |r| {
        r.func_1204_c();
    }

    var var1: i32 = int.ishl(64, 3 -% self.render_distance);
    if (var1 > 400) {
        var1 = 400;
    }

    self.render_chunks_wide = int.idiv(var1, 16) + 1;
    self.render_chunks_tall = 8;
    self.render_chunks_deep = int.idiv(var1, 16) + 1;
    const count: usize = @intCast(self.render_chunks_wide * self.render_chunks_tall * self.render_chunks_deep);
    const storage = gpa.alloc(WorldRenderer, count) catch oom();
    const renderers = gpa.alloc(*WorldRenderer, count) catch oom();
    const sorted = gpa.alloc(*WorldRenderer, count) catch oom();
    var var2: i32 = 0;
    var var3: i32 = 0;
    self.min_block_x = 0;
    self.min_block_y = 0;
    self.min_block_z = 0;
    self.max_block_x = self.render_chunks_wide;
    self.max_block_y = self.render_chunks_tall;
    self.max_block_z = self.render_chunks_deep;

    for (self.world_renderers_to_update.items) |r| {
        r.?.needs_update = false;
    }

    self.world_renderers_to_update.clearRetainingCapacity();
    self.tile_entities.clearRetainingCapacity();
    self.freeRenderers();
    self.renderer_storage = storage;
    self.world_renderers = renderers;
    self.sorted_world_renderers = sorted;

    var var4: i32 = 0;
    while (var4 < self.render_chunks_wide) : (var4 += 1) {
        var var5: i32 = 0;
        while (var5 < self.render_chunks_tall) : (var5 += 1) {
            var var6: i32 = 0;
            while (var6 < self.render_chunks_deep) : (var6 += 1) {
                const i: usize = @intCast((var6 * self.render_chunks_tall + var5) * self.render_chunks_wide + var4);
                const r = &storage[i];
                r.* = .init(self.world_obj, &self.tile_entities, var4 * 16, var5 * 16, var6 * 16, 16, self.gl_render_list_base +% var2);
                renderers[i] = r;
                if (self.occlusion_enabled) {
                    r.gl_occlusion_query = self.gl_occlusion_query_base.data[@intCast(var3)];
                }

                r.is_waiting_on_occlusion_query = false;
                r.is_visible = true;
                r.is_in_frustum = true;
                r.chunk_index = var3;
                var3 += 1;
                r.markDirty();
                sorted[i] = r;
                self.world_renderers_to_update.append(gpa, r) catch oom();
                var2 +%= 3;
            }
        }
    }

    if (self.world_obj != null) {
        if (self.mc.render_view_entity) |player| {
            const var7 = &player.base.base;
            self.markRenderersForNewPosition(MathHelper.floorDouble(var7.pos_x), MathHelper.floorDouble(var7.pos_y), MathHelper.floorDouble(var7.pos_z));
            self.sortByDistance(var7);
        }
    }

    self.render_entities_startup_counter = 2;
}

// `Arrays.sort(sortedWorldRenderers, new EntitySorter(entity))`, a stable sort.
fn sortByDistance(self: *RenderGlobal, entity: *const Entity) void {
    const sorter: EntitySorter = .init(entity);
    std.mem.sort(*WorldRenderer, self.sorted_world_renderers, &sorter, struct {
        fn lessThan(s: *const EntitySorter, a: *WorldRenderer, b: *WorldRenderer) bool {
            return s.compare(a, b) < 0;
        }
    }.lessThan);
}

/// java: RenderGlobal.renderEntities(LVec3D;LICamera;F)V
pub fn renderEntities(self: *RenderGlobal, var1: Vec3D, var2: ICamera, var3: f32) void {
    if (sink) |s| {
        _ = s(.{ .render_entities = .{ .from = var1, .camera = var2, .partial = var3 } });
        return;
    }
    if (self.render_entities_startup_counter > 0) {
        self.render_entities_startup_counter -= 1;
    } else {
        const mc = self.mc;
        const viewer = &mc.render_view_entity.?.base;
        TileEntityRenderer.instance.cacheActiveRenderInfo(self.world_obj, self.render_engine, &mc.font_renderer, viewer, var3);
        renderManager(.{ .cache_active_render_info = .{ .world = self.world_obj, .engine = self.render_engine, .font = &mc.font_renderer, .viewer = viewer, .settings = mc.game_settings, .partial = var3 } });
        self.count_entities_total = 0;
        self.count_entities_rendered = 0;
        self.count_entities_hidden = 0;
        const var4 = &viewer.base;
        const partial: f64 = var3;
        RenderManager.render_pos_x = var4.last_tick_pos_x + (var4.pos_x - var4.last_tick_pos_x) * partial;
        RenderManager.render_pos_y = var4.last_tick_pos_y + (var4.pos_y - var4.last_tick_pos_y) * partial;
        RenderManager.render_pos_z = var4.last_tick_pos_z + (var4.pos_z - var4.last_tick_pos_z) * partial;
        TileEntityRenderer.static_player_x = var4.last_tick_pos_x + (var4.pos_x - var4.last_tick_pos_x) * partial;
        TileEntityRenderer.static_player_y = var4.last_tick_pos_y + (var4.pos_y - var4.last_tick_pos_y) * partial;
        TileEntityRenderer.static_player_z = var4.last_tick_pos_z + (var4.pos_z - var4.last_tick_pos_z) * partial;
        const world = self.world_obj.?;
        const var5 = world.getLoadedEntityList();
        self.count_entities_total = @intCast(var5.len);

        var var6: usize = 0;
        while (var6 < world.weather_effects.items.len) : (var6 += 1) {
            const var7 = world.weather_effects.items[var6];
            self.count_entities_rendered +%= 1;
            if (oop.virtual(Entity, "isInRangeToRenderVec3D", var7, .{var1})) {
                renderManager(.{ .render_entity = .{ .entity = var7, .partial = var3 } });
            }
        }

        var6 = 0;
        while (var6 < world.getLoadedEntityList().len) : (var6 += 1) {
            const var7 = world.getLoadedEntityList()[var6];
            if (oop.virtual(Entity, "isInRangeToRenderVec3D", var7, .{var1}) and (var7.ignore_frustum_check or var2.isBoundingBoxInFrustum(&var7.bounding_box)) and (var7 != var4 or mc.game_settings.third_person_view or oop.virtual(EntityLiving, "isPlayerSleeping", viewer, .{}))) {
                var var8 = MathHelper.floorDouble(var7.pos_y);
                if (var8 < 0) {
                    var8 = 0;
                }

                if (var8 >= 128) {
                    var8 = 127;
                }

                if (world.blockExists(MathHelper.floorDouble(var7.pos_x), var8, MathHelper.floorDouble(var7.pos_z))) {
                    self.count_entities_rendered +%= 1;
                    renderManager(.{ .render_entity = .{ .entity = var7, .partial = var3 } });
                }
            }
        }

        var6 = 0;
        while (var6 < self.tile_entities.items.len) : (var6 += 1) {
            TileEntityRenderer.instance.renderTileEntity(self.tile_entities.items[var6], var3);
        }
    }
}

/// java: RenderGlobal.getDebugInfoRenders()Ljava/lang/String;
pub fn getDebugInfoRenders(self: *RenderGlobal) []const u8 {
    return std.fmt.bufPrint(&self.debug_renders_buf, "C: {d}/{d}. F: {d}, O: {d}, E: {d}", .{ self.renderers_being_rendered, self.renderers_loaded, self.renderers_being_clipped, self.renderers_being_occluded, self.renderers_skipping_render_pass }) catch unreachable;
}

/// java: RenderGlobal.getDebugInfoEntities()Ljava/lang/String;
pub fn getDebugInfoEntities(self: *RenderGlobal) []const u8 {
    return std.fmt.bufPrint(&self.debug_entities_buf, "E: {d}/{d}. B: {d}, I: {d}", .{ self.count_entities_rendered, self.count_entities_total, self.count_entities_hidden, self.count_entities_total -% self.count_entities_hidden -% self.count_entities_rendered }) catch unreachable;
}

/// java: RenderGlobal.markRenderersForNewPosition(III)V
fn markRenderersForNewPosition(self: *RenderGlobal, x: i32, y: i32, z: i32) void {
    const var1 = x -% 8;
    _ = y;
    const var3 = z -% 8;
    self.min_block_x = std.math.maxInt(i32);
    self.min_block_y = std.math.maxInt(i32);
    self.min_block_z = std.math.maxInt(i32);
    self.max_block_x = std.math.minInt(i32);
    self.max_block_y = std.math.minInt(i32);
    self.max_block_z = std.math.minInt(i32);
    const var4 = self.render_chunks_wide *% 16;
    const var5 = int.idiv(var4, 2);

    var var6: i32 = 0;
    while (var6 < self.render_chunks_wide) : (var6 += 1) {
        var var7 = var6 *% 16;
        var var8 = var7 +% var5 -% var1;
        if (var8 < 0) {
            var8 -%= var4 -% 1;
        }

        var8 = int.idiv(var8, var4);
        var7 -%= var8 *% var4;
        if (var7 < self.min_block_x) {
            self.min_block_x = var7;
        }

        if (var7 > self.max_block_x) {
            self.max_block_x = var7;
        }

        var var9: i32 = 0;
        while (var9 < self.render_chunks_deep) : (var9 += 1) {
            var var10 = var9 *% 16;
            var var11 = var10 +% var5 -% var3;
            if (var11 < 0) {
                var11 -%= var4 -% 1;
            }

            var11 = int.idiv(var11, var4);
            var10 -%= var11 *% var4;
            if (var10 < self.min_block_z) {
                self.min_block_z = var10;
            }

            if (var10 > self.max_block_z) {
                self.max_block_z = var10;
            }

            var var12: i32 = 0;
            while (var12 < self.render_chunks_tall) : (var12 += 1) {
                const var13 = var12 *% 16;
                if (var13 < self.min_block_y) {
                    self.min_block_y = var13;
                }

                if (var13 > self.max_block_y) {
                    self.max_block_y = var13;
                }

                const var14 = self.world_renderers[@intCast((var9 * self.render_chunks_tall + var12) * self.render_chunks_wide + var6)];
                const var15 = var14.needs_update;
                var14.setPosition(var7, var13, var10);
                if (!var15 and var14.needs_update) {
                    self.world_renderers_to_update.append(self.gpa, var14) catch oom();
                }
            }
        }
    }
}

/// java: RenderGlobal.sortAndRender(LEntityLiving;ID)I
pub fn sortAndRender(self: *RenderGlobal, var1: *EntityLiving, var2: i32, var3: f64) i32 {
    if (sink) |s| return s(.{ .sort_and_render = .{ .viewer = var1, .pass = var2, .partial = var3 } });
    var var5: i32 = 0;
    while (var5 < 10) : (var5 += 1) {
        self.world_renderers_check_index = int.irem(self.world_renderers_check_index +% 1, @intCast(self.world_renderers.len));
        const var6 = self.world_renderers[@intCast(self.world_renderers_check_index)];
        if (var6.needs_update and std.mem.findScalar(?*WorldRenderer, self.world_renderers_to_update.items, var6) == null) {
            self.world_renderers_to_update.append(self.gpa, var6) catch oom();
        }
    }

    if (self.mc.game_settings.render_distance != self.render_distance) {
        self.loadRenderers();
    }

    if (var2 == 0) {
        self.renderers_loaded = 0;
        self.renderers_being_clipped = 0;
        self.renderers_being_occluded = 0;
        self.renderers_being_rendered = 0;
        self.renderers_skipping_render_pass = 0;
    }

    const e = &var1.base;
    const var33 = e.last_tick_pos_x + (e.pos_x - e.last_tick_pos_x) * var3;
    const var7 = e.last_tick_pos_y + (e.pos_y - e.last_tick_pos_y) * var3;
    const var9 = e.last_tick_pos_z + (e.pos_z - e.last_tick_pos_z) * var3;
    const var11 = e.pos_x - self.prev_sort_x;
    const var13 = e.pos_y - self.prev_sort_y;
    const var15 = e.pos_z - self.prev_sort_z;
    if (var11 * var11 + var13 * var13 + var15 * var15 > 16.0) {
        self.prev_sort_x = e.pos_x;
        self.prev_sort_y = e.pos_y;
        self.prev_sort_z = e.pos_z;
        self.markRenderersForNewPosition(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y), MathHelper.floorDouble(e.pos_z));
        self.sortByDistance(e);
    }

    RenderHelper.disableStandardItemLighting();
    const var17: i32 = 0;
    var var34: i32 = undefined;
    if (self.occlusion_enabled and self.mc.game_settings.advanced_opengl and !self.mc.game_settings.anaglyph and var2 == 0) {
        const var18: i32 = 0;
        var var19: i32 = 16;
        self.checkOcclusionQueryResult(var18, var19);

        var var20: i32 = var18;
        while (var20 < var19) : (var20 += 1) {
            self.sorted_world_renderers[@intCast(var20)].is_visible = true;
        }

        var34 = var17 +% self.renderSortedRenderers(var18, var19, var2, var3);

        while (true) {
            const var35 = var19;
            var19 *%= 2;
            const length: i32 = @intCast(self.sorted_world_renderers.len);
            if (var19 > length) {
                var19 = length;
            }

            GL11.glDisable(GL11.GL_TEXTURE_2D);
            GL11.glDisable(GL11.GL_LIGHTING);
            GL11.glDisable(GL11.GL_ALPHA_TEST);
            GL11.glDisable(GL11.GL_FOG);
            GL11.glColorMask(false, false, false, false);
            GL11.glDepthMask(false);
            self.checkOcclusionQueryResult(var35, var19);
            GL11.glPushMatrix();
            var var36: f32 = 0.0;
            var var21: f32 = 0.0;
            var var22: f32 = 0.0;

            var var23: i32 = var35;
            while (var23 < var19) : (var23 += 1) {
                const var26 = self.sorted_world_renderers[@intCast(var23)];
                if (var26.skipAllRenderPasses()) {
                    var26.is_in_frustum = false;
                } else {
                    if (!var26.is_in_frustum) {
                        var26.is_visible = true;
                    }

                    if (var26.is_in_frustum and !var26.is_waiting_on_occlusion_query) {
                        const var24 = MathHelper.sqrtFloat(var26.distanceToEntitySquared(e));
                        const var25 = int.f2i(1.0 + var24 / 128.0);
                        if (int.irem(self.cloud_offset_x, var25) == int.irem(var23, var25)) {
                            const var27: f32 = @floatCast(d(var26.pos_x_minus) - var33);
                            const var28: f32 = @floatCast(d(var26.pos_y_minus) - var7);
                            const var29: f32 = @floatCast(d(var26.pos_z_minus) - var9);
                            const var30 = var27 - var36;
                            const var31 = var28 - var21;
                            const var32 = var29 - var22;
                            if (var30 != 0.0 or var31 != 0.0 or var32 != 0.0) {
                                GL11.glTranslatef(var30, var31, var32);
                                var36 += var30;
                                var21 += var31;
                                var22 += var32;
                            }

                            GL11.glBeginQueryARB(GL11.GL_SAMPLES_PASSED, var26.gl_occlusion_query);
                            var26.callOcclusionQueryList();
                            GL11.glEndQueryARB(GL11.GL_SAMPLES_PASSED);
                            var26.is_waiting_on_occlusion_query = true;
                        }
                    }
                }
            }

            GL11.glPopMatrix();
            if (self.mc.game_settings.anaglyph) {
                if (EntityRenderer.anaglyph_field == 0) {
                    GL11.glColorMask(false, true, true, true);
                } else {
                    GL11.glColorMask(true, false, false, true);
                }
            } else {
                GL11.glColorMask(true, true, true, true);
            }

            GL11.glDepthMask(true);
            GL11.glEnable(GL11.GL_TEXTURE_2D);
            GL11.glEnable(GL11.GL_ALPHA_TEST);
            GL11.glEnable(GL11.GL_FOG);
            var34 +%= self.renderSortedRenderers(var35, var19, var2, var3);
            if (!(var19 < self.sorted_world_renderers.len)) break;
        }
    } else {
        var34 = var17 +% self.renderSortedRenderers(0, @intCast(self.sorted_world_renderers.len), var2, var3);
    }

    return var34;
}

/// java: RenderGlobal.checkOcclusionQueryResult(II)V
fn checkOcclusionQueryResult(self: *RenderGlobal, var1: i32, var2: i32) void {
    var var3 = var1;
    while (var3 < var2) : (var3 += 1) {
        const r = self.sorted_world_renderers[@intCast(var3)];
        if (r.is_waiting_on_occlusion_query) {
            self.occlusion_result.clear();
            GL11.glGetQueryObjectuARB(r.gl_occlusion_query, GL11.GL_QUERY_RESULT_AVAILABLE, &self.occlusion_result);
            if (self.occlusion_result.data[0] != 0) {
                r.is_waiting_on_occlusion_query = false;
                self.occlusion_result.clear();
                GL11.glGetQueryObjectuARB(r.gl_occlusion_query, GL11.GL_QUERY_RESULT, &self.occlusion_result);
                r.is_visible = self.occlusion_result.data[0] != 0;
            }
        }
    }
}

/// java: RenderGlobal.renderSortedRenderers(IIID)I
fn renderSortedRenderers(self: *RenderGlobal, var1: i32, var2: i32, var3: i32, var4: f64) i32 {
    self.gl_render_lists.clearRetainingCapacity();
    var var6: i32 = 0;

    var var7 = var1;
    while (var7 < var2) : (var7 += 1) {
        const r = self.sorted_world_renderers[@intCast(var7)];
        const pass: usize = @intCast(var3);
        if (var3 == 0) {
            self.renderers_loaded +%= 1;
            if (r.skip_render_pass[pass]) {
                self.renderers_skipping_render_pass +%= 1;
            } else if (!r.is_in_frustum) {
                self.renderers_being_clipped +%= 1;
            } else if (self.occlusion_enabled and !r.is_visible) {
                self.renderers_being_occluded +%= 1;
            } else {
                self.renderers_being_rendered +%= 1;
            }
        }

        if (!r.skip_render_pass[pass] and r.is_in_frustum and (!self.occlusion_enabled or r.is_visible)) {
            const var8 = r.getGLCallListForPass(var3);
            if (var8 >= 0) {
                self.gl_render_lists.append(self.gpa, r) catch oom();
                var6 +%= 1;
            }
        }
    }

    const var19 = &self.mc.render_view_entity.?.base.base;
    const var20 = var19.last_tick_pos_x + (var19.pos_x - var19.last_tick_pos_x) * var4;
    const var10 = var19.last_tick_pos_y + (var19.pos_y - var19.last_tick_pos_y) * var4;
    const var12 = var19.last_tick_pos_z + (var19.pos_z - var19.last_tick_pos_z) * var4;
    var var14: usize = 0;

    for (&self.all_render_lists) |*list| {
        list.func_859_b();
    }

    for (self.gl_render_lists.items) |var16| {
        var var17: ?usize = null;

        for (0..var14) |var18| {
            if (self.all_render_lists[var18].func_862_a(var16.pos_x_minus, var16.pos_y_minus, var16.pos_z_minus)) {
                var17 = var18;
            }
        }

        const slot = var17 orelse blk: {
            const next = var14;
            var14 += 1;
            self.all_render_lists[next].func_861_a(var16.pos_x_minus, var16.pos_y_minus, var16.pos_z_minus, var20, var10, var12);
            break :blk next;
        };

        self.all_render_lists[slot].func_858_a(var16.getGLCallListForPass(var3)) catch @panic("BufferOverflowException");
    }

    self.renderAllRenderLists(var3, var4);
    return var6;
}

/// java: RenderGlobal.renderAllRenderLists(ID)V
pub fn renderAllRenderLists(self: *RenderGlobal, var1: i32, var2: f64) void {
    if (sink) |s| {
        _ = s(.{ .render_all_render_lists = .{ .pass = var1, .partial = var2 } });
        return;
    }
    for (&self.all_render_lists) |*list| {
        list.func_860_a();
    }
}

/// java: RenderGlobal.updateClouds()V
pub fn updateClouds(self: *RenderGlobal) void {
    self.cloud_offset_x +%= 1;
}

/// java: RenderGlobal.renderSky(F)V
pub fn renderSky(self: *RenderGlobal, var1: f32) void {
    if (sink) |s| {
        _ = s(.{ .render_sky = var1 });
        return;
    }
    const mc = self.mc;
    if (!mc.the_world.?.provider.?.is_nether) {
        const world = self.world_obj.?;
        GL11.glDisable(GL11.GL_TEXTURE_2D);
        const var2 = world.func_4079_a(&mc.render_view_entity.?.base.base, var1);
        var var3: f32 = @floatCast(var2.x_coord);
        var var4: f32 = @floatCast(var2.y_coord);
        var var5: f32 = @floatCast(var2.z_coord);
        if (mc.game_settings.anaglyph) {
            const var6 = (var3 * 30.0 + var4 * 59.0 + var5 * 11.0) / 100.0;
            const g = (var3 * 30.0 + var4 * 70.0) / 100.0;
            const b = (var3 * 30.0 + var5 * 70.0) / 100.0;
            var3 = var6;
            var4 = g;
            var5 = b;
        }

        GL11.glColor3f(var3, var4, var5);
        GL11.glDepthMask(false);
        GL11.glEnable(GL11.GL_FOG);
        GL11.glColor3f(var3, var4, var5);
        GL11.glCallList(self.gl_sky_list);
        GL11.glDisable(GL11.GL_FOG);
        GL11.glDisable(GL11.GL_ALPHA_TEST);
        GL11.glEnable(GL11.GL_BLEND);
        GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
        RenderHelper.disableStandardItemLighting();
        const provider = world.provider.?;
        const colors = oop.virtual(WorldProvider, "calcSunriseSunsetColors", provider, .{ world.getCelestialAngle(var1), var1 });
        if (colors) |var18| {
            GL11.glDisable(GL11.GL_TEXTURE_2D);
            GL11.glShadeModel(GL11.GL_SMOOTH);
            GL11.glPushMatrix();
            GL11.glRotatef(90.0, 1.0, 0.0, 0.0);
            const var8 = world.getCelestialAngle(var1);
            GL11.glRotatef(if (var8 > 0.5) 180.0 else 0.0, 0.0, 0.0, 1.0);
            var var9 = var18[0];
            var var10 = var18[1];
            var var11 = var18[2];
            if (mc.game_settings.anaglyph) {
                const var12 = (var9 * 30.0 + var10 * 59.0 + var11 * 11.0) / 100.0;
                const var13 = (var9 * 30.0 + var10 * 70.0) / 100.0;
                const var14 = (var9 * 30.0 + var11 * 70.0) / 100.0;
                var9 = var12;
                var10 = var13;
                var11 = var14;
            }

            tessellator.startDrawing(6);
            tessellator.setColorRGBA_F(var9, var10, var11, var18[3]);
            tessellator.addVertex(0.0, 100.0, 0.0);
            const var19: i32 = 16;
            tessellator.setColorRGBA_F(var18[0], var18[1], var18[2], 0.0);

            var var20: i32 = 0;
            while (var20 <= var19) : (var20 += 1) {
                const var14 = f(var20) * pi_f * 2.0 / f(var19);
                const var15 = MathHelper.sin(var14);
                const var16 = MathHelper.cos(var14);
                tessellator.addVertex(var15 * 120.0, var16 * 120.0, -var16 * 40.0 * var18[3]);
            }

            tessellator.draw();
            GL11.glPopMatrix();
            GL11.glShadeModel(GL11.GL_FLAT);
        }

        GL11.glEnable(GL11.GL_TEXTURE_2D);
        GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE);
        GL11.glPushMatrix();
        const var7 = 1.0 - world.func_27162_g(var1);
        GL11.glColor4f(1.0, 1.0, 1.0, var7);
        GL11.glTranslatef(0.0, 0.0, 0.0);
        GL11.glRotatef(0.0, 0.0, 0.0, 1.0);
        GL11.glRotatef(world.getCelestialAngle(var1) * 360.0, 1.0, 0.0, 0.0);
        var var11: f64 = 30.0;
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, self.render_engine.getTexture("/terrain/sun.png"));
        tessellator.startDrawingQuads();
        tessellator.addVertexWithUV(-var11, 100.0, -var11, 0.0, 0.0);
        tessellator.addVertexWithUV(var11, 100.0, -var11, 1.0, 0.0);
        tessellator.addVertexWithUV(var11, 100.0, var11, 1.0, 1.0);
        tessellator.addVertexWithUV(-var11, 100.0, var11, 0.0, 1.0);
        tessellator.draw();
        var11 = 20.0;
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, self.render_engine.getTexture("/terrain/moon.png"));
        tessellator.startDrawingQuads();
        tessellator.addVertexWithUV(-var11, -100.0, var11, 1.0, 1.0);
        tessellator.addVertexWithUV(var11, -100.0, var11, 0.0, 1.0);
        tessellator.addVertexWithUV(var11, -100.0, -var11, 0.0, 0.0);
        tessellator.addVertexWithUV(-var11, -100.0, -var11, 1.0, 0.0);
        tessellator.draw();
        GL11.glDisable(GL11.GL_TEXTURE_2D);
        const var12 = world.getStarBrightness(var1) * var7;
        if (var12 > 0.0) {
            GL11.glColor4f(var12, var12, var12, var12);
            GL11.glCallList(self.star_gl_call_list);
        }

        GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
        GL11.glDisable(GL11.GL_BLEND);
        GL11.glEnable(GL11.GL_ALPHA_TEST);
        GL11.glEnable(GL11.GL_FOG);
        GL11.glPopMatrix();
        if (oop.virtual(WorldProvider, "func_28112_c", provider, .{})) {
            GL11.glColor3f(var3 * 0.2 + 0.04, var4 * 0.2 + 0.04, var5 * 0.6 + 0.1);
        } else {
            GL11.glColor3f(var3, var4, var5);
        }

        GL11.glDisable(GL11.GL_TEXTURE_2D);
        GL11.glCallList(self.gl_sky_list2);
        GL11.glEnable(GL11.GL_TEXTURE_2D);
        GL11.glDepthMask(true);
    }
}

/// java: RenderGlobal.renderClouds(F)V
pub fn renderClouds(self: *RenderGlobal, var1: f32) void {
    if (sink) |s| {
        _ = s(.{ .render_clouds = var1 });
        return;
    }
    const mc = self.mc;
    if (!mc.the_world.?.provider.?.is_nether) {
        if (mc.game_settings.fancy_graphics) {
            self.renderCloudsFancy(var1);
        } else {
            const world = self.world_obj.?;
            const e = &mc.render_view_entity.?.base.base;
            const partial: f64 = var1;
            GL11.glDisable(GL11.GL_CULL_FACE);
            const var2: f32 = @floatCast(e.last_tick_pos_y + (e.pos_y - e.last_tick_pos_y) * partial);
            const var3: i32 = 32;
            const var4: i32 = 256 / var3;
            GL11.glBindTexture(GL11.GL_TEXTURE_2D, self.render_engine.getTexture("/environment/clouds.png"));
            GL11.glEnable(GL11.GL_BLEND);
            GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
            const var6 = world.func_628_d(var1);
            var var7: f32 = @floatCast(var6.x_coord);
            var var8: f32 = @floatCast(var6.y_coord);
            var var9: f32 = @floatCast(var6.z_coord);
            if (mc.game_settings.anaglyph) {
                const r = (var7 * 30.0 + var8 * 59.0 + var9 * 11.0) / 100.0;
                const g = (var7 * 30.0 + var8 * 70.0) / 100.0;
                const b = (var7 * 30.0 + var9 * 70.0) / 100.0;
                var7 = r;
                var8 = g;
                var9 = b;
            }

            const var10: f32 = 0.5 / 1024.0;
            var var22 = e.prev_pos_x + (e.pos_x - e.prev_pos_x) * partial + @as(f64, (f(self.cloud_offset_x) + var1) * 0.03);
            var var13 = e.prev_pos_z + (e.pos_z - e.prev_pos_z) * partial;
            const var15 = MathHelper.floorDouble(var22 / 2048.0);
            const var16 = MathHelper.floorDouble(var13 / 2048.0);
            var22 -= d(var15 *% 2048);
            var13 -= d(var16 *% 2048);
            const var17 = oop.virtual(WorldProvider, "getCloudHeight", world.provider.?, .{}) - var2 + 0.33;
            const var18: f32 = @floatCast(var22 * @as(f64, var10));
            const var19: f32 = @floatCast(var13 * @as(f64, var10));
            tessellator.startDrawingQuads();
            tessellator.setColorRGBA_F(var7, var8, var9, 0.8);

            var var20: i32 = -var3 * var4;
            while (var20 < var3 * var4) : (var20 += var3) {
                var var21: i32 = -var3 * var4;
                while (var21 < var3 * var4) : (var21 += var3) {
                    tessellator.addVertexWithUV(d(var20 + 0), var17, d(var21 + var3), f(var20 + 0) * var10 + var18, f(var21 + var3) * var10 + var19);
                    tessellator.addVertexWithUV(d(var20 + var3), var17, d(var21 + var3), f(var20 + var3) * var10 + var18, f(var21 + var3) * var10 + var19);
                    tessellator.addVertexWithUV(d(var20 + var3), var17, d(var21 + 0), f(var20 + var3) * var10 + var18, f(var21 + 0) * var10 + var19);
                    tessellator.addVertexWithUV(d(var20 + 0), var17, d(var21 + 0), f(var20 + 0) * var10 + var18, f(var21 + 0) * var10 + var19);
                }
            }

            tessellator.draw();
            GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
            GL11.glDisable(GL11.GL_BLEND);
            GL11.glEnable(GL11.GL_CULL_FACE);
        }
    }
}

/// java: RenderGlobal.func_27307_a(DDDF)Z
pub fn func_27307_a(_: *RenderGlobal, x: f64, y: f64, z: f64, partial: f32) bool {
    if (sink) |s| return s(.{ .func_27307_a = .{ .x = x, .y = y, .z = z, .partial = partial } }) != 0;
    return false;
}

/// java: RenderGlobal.renderCloudsFancy(F)V
pub fn renderCloudsFancy(self: *RenderGlobal, var1: f32) void {
    const mc = self.mc;
    const world = self.world_obj.?;
    const e = &mc.render_view_entity.?.base.base;
    const partial: f64 = var1;
    GL11.glDisable(GL11.GL_CULL_FACE);
    const var2: f32 = @floatCast(e.last_tick_pos_y + (e.pos_y - e.last_tick_pos_y) * partial);
    const var4: f32 = 12.0;
    const var5: f32 = 4.0;
    var var6 = (e.prev_pos_x + (e.pos_x - e.prev_pos_x) * partial + @as(f64, (f(self.cloud_offset_x) + var1) * 0.03)) / @as(f64, var4);
    var var8 = (e.prev_pos_z + (e.pos_z - e.prev_pos_z) * partial) / @as(f64, var4) + @as(f64, @as(f32, 0.33));
    const var10 = oop.virtual(WorldProvider, "getCloudHeight", world.provider.?, .{}) - var2 + 0.33;
    const var11 = MathHelper.floorDouble(var6 / 2048.0);
    const var12 = MathHelper.floorDouble(var8 / 2048.0);
    var6 -= d(var11 *% 2048);
    var8 -= d(var12 *% 2048);
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, self.render_engine.getTexture("/environment/clouds.png"));
    GL11.glEnable(GL11.GL_BLEND);
    GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
    const var13 = world.func_628_d(var1);
    var var14: f32 = @floatCast(var13.x_coord);
    var var15: f32 = @floatCast(var13.y_coord);
    var var16: f32 = @floatCast(var13.z_coord);
    if (mc.game_settings.anaglyph) {
        const r = (var14 * 30.0 + var15 * 59.0 + var16 * 11.0) / 100.0;
        const g = (var14 * 30.0 + var15 * 70.0) / 100.0;
        const b = (var14 * 30.0 + var16 * 70.0) / 100.0;
        var14 = r;
        var15 = g;
        var16 = b;
    }

    const var19: f32 = 0.00390625;
    const var17 = f(MathHelper.floorDouble(var6)) * var19;
    const var18 = f(MathHelper.floorDouble(var8)) * var19;
    const var20: f32 = @floatCast(var6 - d(MathHelper.floorDouble(var6)));
    const var21: f32 = @floatCast(var8 - d(MathHelper.floorDouble(var8)));
    const var22: i32 = 8;
    const var23: i32 = 3;
    const var24: f32 = 1.0 / 1024.0;
    const size = f(var22);
    GL11.glScalef(var4, 1.0, var4);

    var var25: i32 = 0;
    while (var25 < 2) : (var25 += 1) {
        if (var25 == 0) {
            GL11.glColorMask(false, false, false, false);
        } else if (mc.game_settings.anaglyph) {
            if (EntityRenderer.anaglyph_field == 0) {
                GL11.glColorMask(false, true, true, true);
            } else {
                GL11.glColorMask(true, false, false, true);
            }
        } else {
            GL11.glColorMask(true, true, true, true);
        }

        var var26: i32 = -var23 + 1;
        while (var26 <= var23) : (var26 += 1) {
            var var27: i32 = -var23 + 1;
            while (var27 <= var23) : (var27 += 1) {
                tessellator.startDrawingQuads();
                const var28 = f(var26 * var22);
                const var29 = f(var27 * var22);
                const var30 = var28 - var20;
                const var31 = var29 - var21;
                if (var10 > -var5 - 1.0) {
                    tessellator.setColorRGBA_F(var14 * 0.7, var15 * 0.7, var16 * 0.7, 0.8);
                    tessellator.setNormal(0.0, -1.0, 0.0);
                    tessellator.addVertexWithUV(var30 + 0.0, var10 + 0.0, var31 + size, (var28 + 0.0) * var19 + var17, (var29 + size) * var19 + var18);
                    tessellator.addVertexWithUV(var30 + size, var10 + 0.0, var31 + size, (var28 + size) * var19 + var17, (var29 + size) * var19 + var18);
                    tessellator.addVertexWithUV(var30 + size, var10 + 0.0, var31 + 0.0, (var28 + size) * var19 + var17, (var29 + 0.0) * var19 + var18);
                    tessellator.addVertexWithUV(var30 + 0.0, var10 + 0.0, var31 + 0.0, (var28 + 0.0) * var19 + var17, (var29 + 0.0) * var19 + var18);
                }

                if (var10 <= var5 + 1.0) {
                    tessellator.setColorRGBA_F(var14, var15, var16, 0.8);
                    tessellator.setNormal(0.0, 1.0, 0.0);
                    tessellator.addVertexWithUV(var30 + 0.0, var10 + var5 - var24, var31 + size, (var28 + 0.0) * var19 + var17, (var29 + size) * var19 + var18);
                    tessellator.addVertexWithUV(var30 + size, var10 + var5 - var24, var31 + size, (var28 + size) * var19 + var17, (var29 + size) * var19 + var18);
                    tessellator.addVertexWithUV(var30 + size, var10 + var5 - var24, var31 + 0.0, (var28 + size) * var19 + var17, (var29 + 0.0) * var19 + var18);
                    tessellator.addVertexWithUV(var30 + 0.0, var10 + var5 - var24, var31 + 0.0, (var28 + 0.0) * var19 + var17, (var29 + 0.0) * var19 + var18);
                }

                tessellator.setColorRGBA_F(var14 * 0.9, var15 * 0.9, var16 * 0.9, 0.8);
                if (var26 > -1) {
                    tessellator.setNormal(-1.0, 0.0, 0.0);

                    var var32: i32 = 0;
                    while (var32 < var22) : (var32 += 1) {
                        const s = f(var32);
                        tessellator.addVertexWithUV(var30 + s + 0.0, var10 + 0.0, var31 + size, (var28 + s + 0.5) * var19 + var17, (var29 + size) * var19 + var18);
                        tessellator.addVertexWithUV(var30 + s + 0.0, var10 + var5, var31 + size, (var28 + s + 0.5) * var19 + var17, (var29 + size) * var19 + var18);
                        tessellator.addVertexWithUV(var30 + s + 0.0, var10 + var5, var31 + 0.0, (var28 + s + 0.5) * var19 + var17, (var29 + 0.0) * var19 + var18);
                        tessellator.addVertexWithUV(var30 + s + 0.0, var10 + 0.0, var31 + 0.0, (var28 + s + 0.5) * var19 + var17, (var29 + 0.0) * var19 + var18);
                    }
                }

                if (var26 <= 1) {
                    tessellator.setNormal(1.0, 0.0, 0.0);

                    var var32: i32 = 0;
                    while (var32 < var22) : (var32 += 1) {
                        const s = f(var32);
                        tessellator.addVertexWithUV(var30 + s + 1.0 - var24, var10 + 0.0, var31 + size, (var28 + s + 0.5) * var19 + var17, (var29 + size) * var19 + var18);
                        tessellator.addVertexWithUV(var30 + s + 1.0 - var24, var10 + var5, var31 + size, (var28 + s + 0.5) * var19 + var17, (var29 + size) * var19 + var18);
                        tessellator.addVertexWithUV(var30 + s + 1.0 - var24, var10 + var5, var31 + 0.0, (var28 + s + 0.5) * var19 + var17, (var29 + 0.0) * var19 + var18);
                        tessellator.addVertexWithUV(var30 + s + 1.0 - var24, var10 + 0.0, var31 + 0.0, (var28 + s + 0.5) * var19 + var17, (var29 + 0.0) * var19 + var18);
                    }
                }

                tessellator.setColorRGBA_F(var14 * 0.8, var15 * 0.8, var16 * 0.8, 0.8);
                if (var27 > -1) {
                    tessellator.setNormal(0.0, 0.0, -1.0);

                    var var32: i32 = 0;
                    while (var32 < var22) : (var32 += 1) {
                        const s = f(var32);
                        tessellator.addVertexWithUV(var30 + 0.0, var10 + var5, var31 + s + 0.0, (var28 + 0.0) * var19 + var17, (var29 + s + 0.5) * var19 + var18);
                        tessellator.addVertexWithUV(var30 + size, var10 + var5, var31 + s + 0.0, (var28 + size) * var19 + var17, (var29 + s + 0.5) * var19 + var18);
                        tessellator.addVertexWithUV(var30 + size, var10 + 0.0, var31 + s + 0.0, (var28 + size) * var19 + var17, (var29 + s + 0.5) * var19 + var18);
                        tessellator.addVertexWithUV(var30 + 0.0, var10 + 0.0, var31 + s + 0.0, (var28 + 0.0) * var19 + var17, (var29 + s + 0.5) * var19 + var18);
                    }
                }

                if (var27 <= 1) {
                    tessellator.setNormal(0.0, 0.0, 1.0);

                    var var32: i32 = 0;
                    while (var32 < var22) : (var32 += 1) {
                        const s = f(var32);
                        tessellator.addVertexWithUV(var30 + 0.0, var10 + var5, var31 + s + 1.0 - var24, (var28 + 0.0) * var19 + var17, (var29 + s + 0.5) * var19 + var18);
                        tessellator.addVertexWithUV(var30 + size, var10 + var5, var31 + s + 1.0 - var24, (var28 + size) * var19 + var17, (var29 + s + 0.5) * var19 + var18);
                        tessellator.addVertexWithUV(var30 + size, var10 + 0.0, var31 + s + 1.0 - var24, (var28 + size) * var19 + var17, (var29 + s + 0.5) * var19 + var18);
                        tessellator.addVertexWithUV(var30 + 0.0, var10 + 0.0, var31 + s + 1.0 - var24, (var28 + 0.0) * var19 + var17, (var29 + s + 0.5) * var19 + var18);
                    }
                }

                tessellator.draw();
            }
        }
    }

    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    GL11.glDisable(GL11.GL_BLEND);
    GL11.glEnable(GL11.GL_CULL_FACE);
}

/// java: RenderGlobal.updateRenderers(LEntityLiving;Z)Z
pub fn updateRenderers(self: *RenderGlobal, var1: *EntityLiving, var2: bool) bool {
    if (sink) |s| return s(.{ .update_renderers = .{ .viewer = var1, .all = var2 } }) != 0;
    // Java also has a branch behind a local that is always false.
    const gpa = self.gpa;
    const list = &self.world_renderers_to_update;
    const e = &var1.base;
    const var4 = 2;
    const var5: RenderSorter = .init(var1);
    var var6: [var4]?*WorldRenderer = @splat(null);
    var var7: std.ArrayList(*WorldRenderer) = .empty;
    defer var7.deinit(gpa);
    const var8: i32 = @intCast(list.items.len);
    var var9: i32 = 0;

    var i: usize = 0;
    outer: while (i < var8) : (i += 1) {
        const var11 = list.items[i].?;
        if (!var2) {
            if (var11.distanceToEntitySquared(e) > 256.0) {
                var var12: i32 = 0;
                while (var12 < var4 and (var6[@intCast(var12)] == null or var5.doCompare(var6[@intCast(var12)].?, var11) <= 0)) {
                    var12 += 1;
                }

                var12 -= 1;
                if (var12 <= 0) {
                    continue;
                }

                var var13 = var12;

                while (true) {
                    var13 -= 1;
                    if (var13 == 0) {
                        var6[@intCast(var12)] = var11;
                        continue :outer;
                    }

                    var6[@intCast(var13 - 1)] = var6[@intCast(var13)];
                }
            }
        } else if (!var11.is_in_frustum) {
            continue;
        }

        var9 += 1;
        var7.append(gpa, var11) catch oom();
        list.items[i] = null;
    }

    if (var7.items.len > 1) {
        std.mem.sort(*WorldRenderer, var7.items, &var5, struct {
            fn lessThan(s: *const RenderSorter, a: *WorldRenderer, b: *WorldRenderer) bool {
                // A renderer can be queued twice, and compare(a, a) is -1.
                return a != b and s.compare(a, b) < 0;
            }
        }.lessThan);
    }

    var j = var7.items.len;
    while (j > 0) {
        j -= 1;
        const var11 = var7.items[j];
        var11.updateRenderer(gpa) catch oom();
        var11.needs_update = false;
    }

    var var10: i32 = 0;

    var k: usize = var4;
    while (k > 0) {
        k -= 1;
        if (var6[k]) |var22| {
            if (!var22.is_in_frustum and k != var4 - 1) {
                var6[k] = null;
                var6[0] = null;
                break;
            }

            var22.updateRenderer(gpa) catch oom();
            var22.needs_update = false;
            var10 += 1;
        }
    }

    var var21: usize = 0;
    var var12: usize = 0;

    const var13 = list.items.len;
    while (var21 != var13) : (var21 += 1) {
        if (list.items[var21]) |var14| {
            var var15 = false;

            var var16: usize = 0;
            while (var16 < var4 and !var15) : (var16 += 1) {
                if (var14 == var6[var16]) {
                    var15 = true;
                }
            }

            if (!var15) {
                if (var12 != var21) {
                    list.items[var12] = var14;
                }

                var12 += 1;
            }
        }
    }

    while (var21 > var12) {
        var21 -= 1;
        _ = list.orderedRemove(var21);
    }

    return var8 == var9 + var10;
}

/// java: RenderGlobal.drawBlockBreaking(LEntityPlayer;LMovingObjectPosition;ILItemStack;F)V
pub fn drawBlockBreaking(self: *RenderGlobal, var1: *EntityPlayer, var2: MovingObjectPosition, var3: i32, var4: ?*ItemStack, var5: f32) void {
    if (sink) |s| {
        _ = s(.{ .draw_block_breaking = .{ .player = var1, .hit = var2, .pass = var3, .stack = var4, .partial = var5 } });
        return;
    }
    GL11.glEnable(GL11.GL_BLEND);
    GL11.glEnable(GL11.GL_ALPHA_TEST);
    GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE);
    GL11.glColor4f(1.0, 1.0, 1.0, (MathHelper.sin(self.millisFloat() / 100.0) * 0.2 + 0.4) * 0.5);
    if (var3 == 0) {
        if (self.damage_partial_time > 0.0) {
            const world = self.world_obj.?;
            GL11.glBlendFunc(GL11.GL_DST_COLOR, GL11.GL_SRC_COLOR);
            const var7 = self.render_engine.getTexture("/terrain.png");
            GL11.glBindTexture(GL11.GL_TEXTURE_2D, var7);
            GL11.glColor4f(1.0, 1.0, 1.0, 0.5);
            GL11.glPushMatrix();
            const var8 = world.getBlockId(var2.block_x, var2.block_y, var2.block_z);
            var var9: ?*Block = if (var8 > 0) Block.blocksList[@intCast(var8)] else null;
            GL11.glDisable(GL11.GL_ALPHA_TEST);
            GL11.glPolygonOffset(-3.0, -3.0);
            GL11.glEnable(GL11.GL_POLYGON_OFFSET_FILL);
            const e = &var1.base.base;
            const partial: f64 = var5;
            const var10 = e.last_tick_pos_x + (e.pos_x - e.last_tick_pos_x) * partial;
            const var12 = e.last_tick_pos_y + (e.pos_y - e.last_tick_pos_y) * partial;
            const var14 = e.last_tick_pos_z + (e.pos_z - e.last_tick_pos_z) * partial;
            if (var9 == null) {
                var9 = Block.blocksList[Blocks.id.stone];
            }

            GL11.glEnable(GL11.GL_ALPHA_TEST);
            tessellator.startDrawingQuads();
            tessellator.setTranslationD(-var10, -var12, -var14);
            tessellator.disableColor();
            self.global_render_blocks.renderBlockUsingTexture(var9.?, var2.block_x, var2.block_y, var2.block_z, 240 +% int.f2i(self.damage_partial_time * 10.0));
            tessellator.draw();
            tessellator.setTranslationD(0.0, 0.0, 0.0);
            GL11.glDisable(GL11.GL_ALPHA_TEST);
            GL11.glPolygonOffset(0.0, 0.0);
            GL11.glDisable(GL11.GL_POLYGON_OFFSET_FILL);
            GL11.glEnable(GL11.GL_ALPHA_TEST);
            GL11.glDepthMask(true);
            GL11.glPopMatrix();
        }
    } else if (var4 != null) {
        GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
        const var16 = MathHelper.sin(self.millisFloat() / 100.0) * 0.2 + 0.8;
        GL11.glColor4f(var16, var16, var16, MathHelper.sin(self.millisFloat() / 200.0) * 0.2 + 0.5);
        const var8 = self.render_engine.getTexture("/terrain.png");
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, var8);
        // Java then works out the block next to the hit side and does nothing with it.
    }

    GL11.glDisable(GL11.GL_BLEND);
    GL11.glDisable(GL11.GL_ALPHA_TEST);
}

// `(float)System.currentTimeMillis()`
fn millisFloat(self: *RenderGlobal) f32 {
    if (EntityRenderer.clock) |c| return @floatFromInt(c.millis());
    const millis: i64 = @intCast(@divFloor(std.Io.Clock.now(.real, self.mc.io).nanoseconds, std.time.ns_per_ms));
    return @floatFromInt(millis);
}

/// java: RenderGlobal.drawSelectionBox(LEntityPlayer;LMovingObjectPosition;ILItemStack;F)V
pub fn drawSelectionBox(self: *RenderGlobal, var1: *EntityPlayer, var2: MovingObjectPosition, var3: i32, var4: ?*ItemStack, var5: f32) void {
    if (sink) |s| {
        _ = s(.{ .draw_selection_box = .{ .player = var1, .hit = var2, .pass = var3, .stack = var4, .partial = var5 } });
        return;
    }
    if (var3 == 0 and var2.type_of_hit == .tile) {
        GL11.glEnable(GL11.GL_BLEND);
        GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
        GL11.glColor4f(0.0, 0.0, 0.0, 0.4);
        GL11.glLineWidth(2.0);
        GL11.glDisable(GL11.GL_TEXTURE_2D);
        GL11.glDepthMask(false);
        const var6: f32 = 0.002;
        const world = self.world_obj.?;
        const var7 = world.getBlockId(var2.block_x, var2.block_y, var2.block_z);
        if (var7 > 0) {
            const block = Block.blocksList[@intCast(var7)].?;
            oop.virtual(Block, "setBlockBoundsBasedOnState", block, .{ world.blockAccess(), var2.block_x, var2.block_y, var2.block_z });
            const e = &var1.base.base;
            const partial: f64 = var5;
            const var8 = e.last_tick_pos_x + (e.pos_x - e.last_tick_pos_x) * partial;
            const var10 = e.last_tick_pos_y + (e.pos_y - e.last_tick_pos_y) * partial;
            const var12 = e.last_tick_pos_z + (e.pos_z - e.last_tick_pos_z) * partial;
            const selected = oop.virtual(Block, "getSelectedBoundingBoxFromPool", block, .{ world, var2.block_x, var2.block_y, var2.block_z });
            drawOutlinedBoundingBox(selected.expand(var6, var6, var6).getOffsetBoundingBox(-var8, -var10, -var12));
        }

        GL11.glDepthMask(true);
        GL11.glEnable(GL11.GL_TEXTURE_2D);
        GL11.glDisable(GL11.GL_BLEND);
    }
}

/// java: RenderGlobal.drawOutlinedBoundingBox(LAxisAlignedBB;)V
fn drawOutlinedBoundingBox(var1: *const AxisAlignedBB) void {
    tessellator.startDrawing(3);
    tessellator.addVertex(var1.min_x, var1.min_y, var1.min_z);
    tessellator.addVertex(var1.max_x, var1.min_y, var1.min_z);
    tessellator.addVertex(var1.max_x, var1.min_y, var1.max_z);
    tessellator.addVertex(var1.min_x, var1.min_y, var1.max_z);
    tessellator.addVertex(var1.min_x, var1.min_y, var1.min_z);
    tessellator.draw();
    tessellator.startDrawing(3);
    tessellator.addVertex(var1.min_x, var1.max_y, var1.min_z);
    tessellator.addVertex(var1.max_x, var1.max_y, var1.min_z);
    tessellator.addVertex(var1.max_x, var1.max_y, var1.max_z);
    tessellator.addVertex(var1.min_x, var1.max_y, var1.max_z);
    tessellator.addVertex(var1.min_x, var1.max_y, var1.min_z);
    tessellator.draw();
    tessellator.startDrawing(1);
    tessellator.addVertex(var1.min_x, var1.min_y, var1.min_z);
    tessellator.addVertex(var1.min_x, var1.max_y, var1.min_z);
    tessellator.addVertex(var1.max_x, var1.min_y, var1.min_z);
    tessellator.addVertex(var1.max_x, var1.max_y, var1.min_z);
    tessellator.addVertex(var1.max_x, var1.min_y, var1.max_z);
    tessellator.addVertex(var1.max_x, var1.max_y, var1.max_z);
    tessellator.addVertex(var1.min_x, var1.min_y, var1.max_z);
    tessellator.addVertex(var1.min_x, var1.max_y, var1.max_z);
    tessellator.draw();
}

/// java: RenderGlobal.func_949_a(IIIIII)V
pub fn func_949_a(self: *RenderGlobal, var1: i32, var2: i32, var3: i32, var4: i32, var5: i32, var6: i32) void {
    const var7 = MathHelper.bucketInt(var1, 16);
    const var8 = MathHelper.bucketInt(var2, 16);
    const var9 = MathHelper.bucketInt(var3, 16);
    const var10 = MathHelper.bucketInt(var4, 16);
    const var11 = MathHelper.bucketInt(var5, 16);
    const var12 = MathHelper.bucketInt(var6, 16);

    var var13 = var7;
    while (var13 <= var10) : (var13 += 1) {
        var var14 = int.irem(var13, self.render_chunks_wide);
        if (var14 < 0) {
            var14 += self.render_chunks_wide;
        }

        var var15 = var8;
        while (var15 <= var11) : (var15 += 1) {
            var var16 = int.irem(var15, self.render_chunks_tall);
            if (var16 < 0) {
                var16 += self.render_chunks_tall;
            }

            var var17 = var9;
            while (var17 <= var12) : (var17 += 1) {
                var var18 = int.irem(var17, self.render_chunks_deep);
                if (var18 < 0) {
                    var18 += self.render_chunks_deep;
                }

                const var19 = (var18 * self.render_chunks_tall + var16) * self.render_chunks_wide + var14;
                const var20 = self.world_renderers[@intCast(var19)];
                if (!var20.needs_update) {
                    self.world_renderers_to_update.append(self.gpa, var20) catch oom();
                    var20.markDirty();
                }
            }
        }
    }
}

/// java: RenderGlobal.markBlockAndNeighborsNeedsUpdate(III)V
pub fn markBlockAndNeighborsNeedsUpdate(self: *RenderGlobal, var1: i32, var2: i32, var3: i32) void {
    self.func_949_a(var1 -% 1, var2 -% 1, var3 -% 1, var1 +% 1, var2 +% 1, var3 +% 1);
}

/// java: RenderGlobal.markBlockRangeNeedsUpdate(IIIIII)V
pub fn markBlockRangeNeedsUpdate(self: *RenderGlobal, var1: i32, var2: i32, var3: i32, var4: i32, var5: i32, var6: i32) void {
    self.func_949_a(var1 -% 1, var2 -% 1, var3 -% 1, var4 +% 1, var5 +% 1, var6 +% 1);
}

/// java: RenderGlobal.clipRenderersByFrustrum(LICamera;F)V
pub fn clipRenderersByFrustrum(self: *RenderGlobal, var1: ICamera, var2: f32) void {
    if (sink) |s| {
        _ = s(.{ .clip_renderers_by_frustrum = .{ .camera = var1, .partial = var2 } });
        return;
    }
    for (self.world_renderers, 0..) |r, i| {
        const var3: i32 = @intCast(i);
        if (!r.skipAllRenderPasses() and (!r.is_in_frustum or ((var3 +% self.frustrum_check_offset) & 15) == 0)) {
            r.updateInFrustrum(var1);
        }
    }

    self.frustrum_check_offset +%= 1;
}

/// java: RenderGlobal.playRecord(Ljava/lang/String;III)V
pub fn playRecord(self: *RenderGlobal, var1: ?[]const u8, var2: i32, var3: i32, var4: i32) void {
    if (var1) |name| {
        const message = std.mem.concat(self.gpa, u8, &.{ "C418 - ", name }) catch oom();
        defer self.gpa.free(message);
        self.mc.ingame_gui.setRecordPlayingMessage(message);
    }

    self.mc.snd_manager.playStreaming(var1, f(var2), f(var3), f(var4), 1.0, 1.0);
}

/// java: RenderGlobal.playSound(Ljava/lang/String;DDDFF)V
pub fn playSound(self: *RenderGlobal, var1: []const u8, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    var var10: f32 = 16.0;
    if (var8 > 1.0) {
        var10 *= var8;
    }

    if (self.mc.render_view_entity.?.base.base.getDistanceSq(var2, var4, var6) < @as(f64, var10 * var10)) {
        self.mc.snd_manager.playSound(var1, @floatCast(var2), @floatCast(var4), @floatCast(var6), var8, var9);
    }
}

/// java: RenderGlobal.spawnParticle(Ljava/lang/String;DDDDDD)V
pub fn spawnParticle(self: *RenderGlobal, var1: []const u8, var2: f64, var4: f64, var6: f64, var8: f64, var10: f64, var12: f64) void {
    const player = self.mc.render_view_entity orelse return;
    const e = &player.base.base;
    const var14 = e.pos_x - var2;
    const var16 = e.pos_y - var4;
    const var18 = e.pos_z - var6;
    const var20: f64 = 16.0;
    if (var14 * var14 + var16 * var16 + var18 * var18 > var20 * var20) return;

    const world = self.world_obj;
    const moving: Particle = .{ .class = undefined, .world = world, .x = var2, .y = var4, .z = var6, .vx = var8, .vy = var10, .vz = var12 };
    const still: Particle = .{ .class = undefined, .world = world, .x = var2, .y = var4, .z = var6 };
    const eql = std.mem.eql;
    if (eql(u8, var1, "bubble")) {
        self.addParticle(moving, .bubble);
    } else if (eql(u8, var1, "smoke")) {
        self.addParticle(moving, .smoke);
    } else if (eql(u8, var1, "note")) {
        self.addParticle(moving, .note);
    } else if (eql(u8, var1, "portal")) {
        self.addParticle(moving, .portal);
    } else if (eql(u8, var1, "explode")) {
        self.addParticle(moving, .explode);
    } else if (eql(u8, var1, "flame")) {
        self.addParticle(moving, .flame);
    } else if (eql(u8, var1, "lava")) {
        self.addParticle(still, .lava);
    } else if (eql(u8, var1, "footstep")) {
        var p = still;
        p.engine = self.render_engine;
        self.addParticle(p, .footstep);
    } else if (eql(u8, var1, "splash")) {
        self.addParticle(moving, .splash);
    } else if (eql(u8, var1, "largesmoke")) {
        var p = moving;
        p.scale = 2.5;
        self.addParticle(p, .smoke);
    } else if (eql(u8, var1, "reddust")) {
        var p = still;
        p.vx = @as(f32, @floatCast(var8));
        p.vy = @as(f32, @floatCast(var10));
        p.vz = @as(f32, @floatCast(var12));
        self.addParticle(p, .reddust);
    } else if (eql(u8, var1, "snowballpoof")) {
        var p = still;
        // Item.snowball, shifted index 256 + 76.
        p.item = Item.itemsList[332];
        self.addParticle(p, .slime);
    } else if (eql(u8, var1, "snowshovel")) {
        self.addParticle(moving, .snow_shovel);
    } else if (eql(u8, var1, "slime")) {
        var p = still;
        // Item.slimeBall, shifted index 256 + 85.
        p.item = Item.itemsList[341];
        self.addParticle(p, .slime);
    } else if (eql(u8, var1, "heart")) {
        self.addParticle(moving, .heart);
    }
}

fn addParticle(self: *RenderGlobal, particle: Particle, class: Particle.Class) void {
    var p = particle;
    p.class = class;
    self.mc.effect_renderer.addEffect(newParticle(p));
}

/// java: RenderGlobal.obtainEntitySkin(LEntity;)V
pub fn obtainEntitySkin(self: *RenderGlobal, var1: *Entity) void {
    oop.virtual(Entity, "updateCloak", var1, .{});
    // ImageBufferDownload is na: the engine takes no buffer.
    if (var1.skin_url) |url| {
        _ = self.render_engine.obtainImageData(url, null);
    }

    if (var1.cloak_url) |url| {
        _ = self.render_engine.obtainImageData(url, null);
    }
}

/// java: RenderGlobal.releaseEntitySkin(LEntity;)V
pub fn releaseEntitySkin(self: *RenderGlobal, var1: *Entity) void {
    if (var1.skin_url) |url| {
        self.render_engine.releaseImageData(url);
    }

    if (var1.cloak_url) |url| {
        self.render_engine.releaseImageData(url);
    }
}

/// java: RenderGlobal.updateAllRenderers()V
pub fn updateAllRenderers(self: *RenderGlobal) void {
    for (self.world_renderers) |r| {
        if (r.is_chunk_lit and !r.needs_update) {
            self.world_renderers_to_update.append(self.gpa, r) catch oom();
            r.markDirty();
        }
    }
}

/// java: RenderGlobal.doNothingWithTileEntity(IIILTileEntity;)V
pub fn doNothingWithTileEntity(_: *RenderGlobal, _: i32, _: i32, _: i32, _: *TileEntity) void {}

/// java: RenderGlobal.func_28137_f()V
pub fn func_28137_f(self: *RenderGlobal) !void {
    try GLAllocation.func_28194_b(self.gl_render_list_base);
}

/// java: RenderGlobal.func_28136_a(LEntityPlayer;IIIII)V
pub fn playAuxSFX(self: *RenderGlobal, _: ?*EntityPlayer, var2: i32, var3: i32, var4: i32, var5: i32, var6: i32) void {
    const world = self.world_obj.?;
    const var7 = &world.rand;
    switch (var2) {
        1000 => world.playSoundEffect(d(var3), d(var4), d(var5), "random.click", 1.0, 1.0),
        1001 => world.playSoundEffect(d(var3), d(var4), d(var5), "random.click", 1.0, 1.2),
        1002 => world.playSoundEffect(d(var3), d(var4), d(var5), "random.bow", 1.0, 1.2),
        1003 => {
            const name = if (java.Math.random() < 0.5) "random.door_open" else "random.door_close";
            world.playSoundEffect(d(var3) + 0.5, d(var4) + 0.5, d(var5) + 0.5, name, 1.0, world.rand.nextFloat() * 0.1 + 0.9);
        },
        1004 => {
            const first = var7.nextFloat();
            world.playSoundEffect(f(var3) + 0.5, f(var4) + 0.5, f(var5) + 0.5, "random.fizz", 0.5, 2.6 + (first - var7.nextFloat()) * 0.8);
        },
        1005 => {
            const item = Item.itemsList[@intCast(var6)];
            if (item != null and oop.instanceOf(ItemRecord, item.?)) {
                world.playRecord(oop.cast(ItemRecord, item.?).record_name, var3, var4, var5);
            } else {
                world.playRecord(null, var3, var4, var5);
            }
        },
        2000 => {
            const var8 = int.irem(var6, 3) - 1;
            const var9 = int.irem(int.idiv(var6, 3), 3) - 1;
            const var10 = d(var3) + d(var8) * 0.6 + 0.5;
            const var12 = d(var4) + 0.5;
            const var14 = d(var5) + d(var9) * 0.6 + 0.5;

            var var16: i32 = 0;
            while (var16 < 10) : (var16 += 1) {
                const var31 = var7.nextDouble() * 0.2 + 0.01;
                const var19 = var10 + d(var8) * 0.01 + (var7.nextDouble() - 0.5) * d(var9) * 0.5;
                const var21 = var12 + (var7.nextDouble() - 0.5) * 0.5;
                const var23 = var14 + d(var9) * 0.01 + (var7.nextDouble() - 0.5) * d(var8) * 0.5;
                const var25 = d(var8) * var31 + var7.nextGaussian() * 0.01;
                const var27 = -0.03 + var7.nextGaussian() * 0.01;
                const var29 = d(var9) * var31 + var7.nextGaussian() * 0.01;
                self.spawnParticle("smoke", var19, var21, var23, var25, var27, var29);
            }
        },
        2001 => {
            const var16 = var6 & 255;
            if (var16 > 0) {
                const var17 = Block.blocksList[@intCast(var16)].?;
                var buf: [StepSound.dir_buf_len]u8 = undefined;
                const sound = var17.step_sound;
                self.mc.snd_manager.playSound(oop.virtual(StepSound, "stepSoundDir", sound, .{&buf}), f(var3) + 0.5, f(var4) + 0.5, f(var5) + 0.5, (sound.getVolume() + 1.0) / 2.0, sound.getPitch() * 0.8);
            }

            self.mc.effect_renderer.addBlockDestroyEffects(var3, var4, var5, var6 & 255, int.ishr(var6, 8) & 255);
        },
        else => {},
    }
}
