const std = @import("std");

const java = @import("java");

const nio = java.nio;
const int = java.int;
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Material = @import("../block/Material.zig");
const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Blocks = @import("../block/Blocks.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const MathHelper = @import("../util/MathHelper.zig");
const MovingObjectPosition = @import("../util/MovingObjectPosition.zig");
const Vec3D = @import("../util/Vec3D.zig");
const ChunkProviderLoadOrGenerate = @import("../world/ChunkProviderLoadOrGenerate.zig");
const IChunkProvider = @import("../world/IChunkProvider.zig");
const World = @import("../world/World.zig");
const WorldChunkManager = @import("../worldgen/WorldChunkManager.zig");
const ClippingHelperImpl = @import("ClippingHelperImpl.zig");
const EffectRenderer = @import("EffectRenderer.zig");
const Frustrum = @import("Frustrum.zig");
const GuiScreen = @import("GuiScreen.zig");
const Minecraft = @import("Minecraft.zig");
const MouseFilter = @import("MouseFilter.zig");
const PlayerController = @import("PlayerController.zig");
const PlayerControllerTest = @import("PlayerControllerTest.zig");
const RenderHelper = @import("RenderHelper.zig");
const ScaledResolution = @import("ScaledResolution.zig");
const Tessellator = @import("Tessellator.zig");

const EntityRenderer = @This();

const pi_f: f32 = @floatCast(std.math.pi);

// TODO(port: GL11)
pub const GL11 = struct {
    pub const GL_EXP: i32 = 2048;
    pub const GL_CULL_FACE: i32 = 2884;
    pub const GL_FOG: i32 = 2912;
    pub const GL_FOG_DENSITY: i32 = 2914;
    pub const GL_FOG_START: i32 = 2915;
    pub const GL_FOG_END: i32 = 2916;
    pub const GL_FOG_MODE: i32 = 2917;
    pub const GL_FOG_COLOR: i32 = 2918;
    pub const GL_DEPTH_TEST: i32 = 2929;
    pub const GL_COLOR_MATERIAL: i32 = 2903;
    pub const GL_ALPHA_TEST: i32 = 3008;
    pub const GL_BLEND: i32 = 3042;
    pub const GL_TEXTURE_2D: i32 = 3553;
    pub const GL_AMBIENT: i32 = 4608;
    pub const GL_MODELVIEW: i32 = 5888;
    pub const GL_PROJECTION: i32 = 5889;
    pub const GL_FLAT: i32 = 7424;
    pub const GL_SMOOTH: i32 = 7425;
    pub const GL_LINEAR: i32 = 9729;
    pub const GL_DEPTH_BUFFER_BIT: i32 = 256;
    pub const GL_COLOR_BUFFER_BIT: i32 = 16384;
    pub const GL_GREATER: i32 = 516;
    pub const GL_SRC_ALPHA: i32 = 770;
    pub const GL_ONE_MINUS_SRC_ALPHA: i32 = 771;
    pub const GL_FRONT: i32 = 1028;
    pub const GL_FOG_DISTANCE_MODE_NV: i32 = 34138;
    pub const GL_EYE_RADIAL_NV: i32 = 34139;

    pub const Call = union(enum) {
        rotatef: [4]f32,
        translatef: [3]f32,
        scaled: [3]f64,
        scalef: [3]f32,
        matrix_mode: i32,
        load_identity,
        push_matrix,
        pop_matrix,
        viewport: [4]i32,
        clear: i32,
        clear_color: [4]f32,
        enable: i32,
        disable: i32,
        color_mask: [4]bool,
        shade_model: i32,
        bind_texture: [2]i32,
        blend_func: [2]i32,
        depth_mask: bool,
        normal3f: [3]f32,
        color4f: [4]f32,
        alpha_func: struct { func: i32, ref: f32 },
        ortho: [6]f64,
        fog: struct { pname: i32, values: []const f32 },
        fogi: [2]i32,
        fogf: struct { pname: i32, value: f32 },
        color_material: [2]i32,
        // GLU.gluPerspective
        perspective: [4]f32,
    };

    // Receives the calls until there is a GL context to send them to.
    pub var sink: ?*const fn (Call) void = null;
    // GLContext.getCapabilities().GL_NV_fog_distance
    pub var nv_fog_distance: bool = false;

    fn emit(call: Call) void {
        const f = sink orelse @panic("TODO(port: GL11)");
        f(call);
    }

    fn glRotatef(a: f32, x: f32, y: f32, z: f32) void {
        emit(.{ .rotatef = .{ a, x, y, z } });
    }
    fn glTranslatef(x: f32, y: f32, z: f32) void {
        emit(.{ .translatef = .{ x, y, z } });
    }
    fn glScaled(x: f64, y: f64, z: f64) void {
        emit(.{ .scaled = .{ x, y, z } });
    }
    fn glScalef(x: f32, y: f32, z: f32) void {
        emit(.{ .scalef = .{ x, y, z } });
    }
    fn glMatrixMode(mode: i32) void {
        emit(.{ .matrix_mode = mode });
    }
    fn glLoadIdentity() void {
        emit(.load_identity);
    }
    fn glPushMatrix() void {
        emit(.push_matrix);
    }
    fn glPopMatrix() void {
        emit(.pop_matrix);
    }
    fn glViewport(x: i32, y: i32, w: i32, h: i32) void {
        emit(.{ .viewport = .{ x, y, w, h } });
    }
    fn glClear(mask: i32) void {
        emit(.{ .clear = mask });
    }
    fn glClearColor(r: f32, g: f32, b: f32, a: f32) void {
        emit(.{ .clear_color = .{ r, g, b, a } });
    }
    fn glEnable(cap: i32) void {
        emit(.{ .enable = cap });
    }
    fn glDisable(cap: i32) void {
        emit(.{ .disable = cap });
    }
    fn glColorMask(r: bool, g: bool, b: bool, a: bool) void {
        emit(.{ .color_mask = .{ r, g, b, a } });
    }
    fn glShadeModel(mode: i32) void {
        emit(.{ .shade_model = mode });
    }
    fn glBindTexture(target: i32, texture: i32) void {
        emit(.{ .bind_texture = .{ target, texture } });
    }
    fn glBlendFunc(src: i32, dst: i32) void {
        emit(.{ .blend_func = .{ src, dst } });
    }
    fn glDepthMask(flag: bool) void {
        emit(.{ .depth_mask = flag });
    }
    fn glNormal3f(x: f32, y: f32, z: f32) void {
        emit(.{ .normal3f = .{ x, y, z } });
    }
    fn glColor4f(r: f32, g: f32, b: f32, a: f32) void {
        emit(.{ .color4f = .{ r, g, b, a } });
    }
    fn glAlphaFunc(func: i32, ref: f32) void {
        emit(.{ .alpha_func = .{ .func = func, .ref = ref } });
    }
    fn glOrtho(l: f64, r: f64, b: f64, t: f64, n: f64, f: f64) void {
        emit(.{ .ortho = .{ l, r, b, t, n, f } });
    }
    fn glFog(pname: i32, buffer: *const nio.FloatBuffer) void {
        emit(.{ .fog = .{ .pname = pname, .values = buffer.data[@intCast(buffer.position)..@intCast(buffer.limit)] } });
    }
    fn glFogi(pname: i32, value: i32) void {
        emit(.{ .fogi = .{ pname, value } });
    }
    fn glFogf(pname: i32, value: f32) void {
        emit(.{ .fogf = .{ .pname = pname, .value = value } });
    }
    fn glColorMaterial(face: i32, mode: i32) void {
        emit(.{ .color_material = .{ face, mode } });
    }
    fn gluPerspective(fovy: f32, aspect: f32, near: f32, far: f32) void {
        emit(.{ .perspective = .{ fovy, aspect, near, far } });
    }
};

// TODO(port: ItemRenderer) only what the ported classes use
pub const ItemRenderer = struct {
    pub const Call = union(enum) {
        update_equipped_item,
        render_item_in_first_person: f32,
        render_overlays: f32,
    };

    pub var sink: ?*const fn (Call) void = null;

    pub fn updateEquippedItem(_: *ItemRenderer) void {
        if (sink) |f| f(.update_equipped_item);
    }
    pub fn renderItemInFirstPerson(_: *ItemRenderer, partial: f32) void {
        if (sink) |f| f(.{ .render_item_in_first_person = partial });
    }
    pub fn renderOverlays(_: *ItemRenderer, partial: f32) void {
        if (sink) |f| f(.{ .render_overlays = partial });
    }
    pub fn func_9449_b(_: *ItemRenderer) void {}
    pub fn func_9450_c(_: *ItemRenderer) void {}
};

// TODO(port: particles) `new EntitySmokeFX(...)` and `new EntityRainFX(...)`; none is made until these are set.
pub const FxArgs = struct { world: *World, x: f64, y: f64, z: f64 };
pub var new_smoke_fx: ?*const fn (FxArgs) EffectRenderer.EntityFX = null;
pub var new_rain_fx: ?*const fn (FxArgs) EffectRenderer.EntityFX = null;

// System.currentTimeMillis, System.nanoTime and Thread.sleep; a test scripts them.
pub const Clock = struct {
    millis: *const fn () i64,
    nanos: *const fn () i64,
    sleep: *const fn (i64) void,
};
pub var clock: ?*const Clock = null;

pub var field_28135_a: bool = false;
pub var anaglyph_field: i32 = 0;

mc: *Minecraft = undefined,
far_plane_distance: f32 = 0.0,
item_renderer: ItemRenderer = .{},
renderer_update_count: i32 = 0,
pointed_entity: ?*Entity = null,
mouse_filter_x_axis: MouseFilter = .{},
mouse_filter_y_axis: MouseFilter = .{},
mouse_filter_dummy1: MouseFilter = .{},
mouse_filter_dummy2: MouseFilter = .{},
mouse_filter_dummy3: MouseFilter = .{},
mouse_filter_dummy4: MouseFilter = .{},
field_22228_r: f32 = 4.0,
field_22227_s: f32 = 4.0,
field_22226_t: f32 = 0.0,
field_22225_u: f32 = 0.0,
field_22224_v: f32 = 0.0,
field_22223_w: f32 = 0.0,
field_22222_x: f32 = 0.0,
field_22221_y: f32 = 0.0,
field_22220_z: f32 = 0.0,
field_22230_a: f32 = 0.0,
cloud_fog: bool = false,
camera_zoom: f64 = 1.0,
camera_yaw: f64 = 0.0,
camera_pitch: f64 = 0.0,
prev_frame_time: i64 = 0,
field_28133_i: i64 = 0,
random: java.Random = .init(0),
rain_sound_counter: i32 = 0,
field_1394_b: i32 = 0,
field_1393_c: i32 = 0,
fog_color_storage: [16]f32 = @splat(0),
fog_color_buffer: nio.FloatBuffer = .{ .data = &.{}, .limit = 0 },
fog_color_red: f32 = 0,
fog_color_green: f32 = 0,
fog_color_blue: f32 = 0,
fog_color2: f32 = 0,
fog_color1: f32 = 0,

/// java: EntityRenderer.<clinit>()V
pub fn clinit() void {
    field_28135_a = false;
    anaglyph_field = 0;
}

/// java: EntityRenderer.<init>(LMinecraft;)V
pub fn init(mc: *Minecraft) EntityRenderer {
    var self: EntityRenderer = .{ .mc = mc, .random = .initUnseeded() };
    self.prev_frame_time = currentTimeMillis(mc);
    return self;
}

fn currentTimeMillis(mc: *Minecraft) i64 {
    if (clock) |c| return c.millis();
    return @intCast(@divFloor(std.Io.Clock.now(.real, mc.io).nanoseconds, std.time.ns_per_ms));
}

fn nanoTime(mc: *Minecraft) i64 {
    if (clock) |c| return c.nanos();
    return @truncate(std.Io.Clock.now(.awake, mc.io).nanoseconds);
}

fn sleep(mc: *Minecraft, millis: i64) void {
    if (clock) |c| return c.sleep(millis);
    mc.io.sleep(.fromMilliseconds(millis), .awake) catch |err| std.log.warn("{s}", .{@errorName(err)});
}

fn viewEntity(self: *EntityRenderer) *EntityLiving {
    return oop.cast(EntityLiving, self.mc.render_view_entity.?);
}

fn asEntity(living: *EntityLiving) *Entity {
    return oop.cast(Entity, living);
}

fn insideOf(living: *EntityLiving, material: *Material) bool {
    return oop.virtual(Entity, "isInsideOfMaterial", asEntity(living), .{material});
}

fn isControllerTest(controller: *PlayerController) bool {
    return oop.instanceOf(PlayerControllerTest, controller);
}

/// java: EntityRenderer.updateRenderer()V
pub fn updateRenderer(self: *EntityRenderer) void {
    self.fog_color2 = self.fog_color1;
    self.field_22227_s = self.field_22228_r;
    self.field_22225_u = self.field_22226_t;
    self.field_22223_w = self.field_22224_v;
    self.field_22221_y = self.field_22222_x;
    self.field_22230_a = self.field_22220_z;
    if (self.mc.render_view_entity == null) {
        self.mc.render_view_entity = self.mc.the_player;
    }

    const view = asEntity(self.viewEntity());
    const var1 = self.mc.the_world.?.getLightBrightness(MathHelper.floorDouble(view.pos_x), MathHelper.floorDouble(view.pos_y), MathHelper.floorDouble(view.pos_z));
    const var2 = @as(f32, @floatFromInt(3 -% self.mc.game_settings.render_distance)) / 3.0;
    const var3 = var1 * (1.0 - var2) + var2;
    self.fog_color1 += (var3 - self.fog_color1) * 0.1;
    self.renderer_update_count +%= 1;
    self.item_renderer.updateEquippedItem();
    self.addRainParticles();
}

/// java: EntityRenderer.getMouseOver(F)V
pub fn getMouseOver(self: *EntityRenderer, var1: f32) void {
    const mc = self.mc;
    if (mc.render_view_entity == null) return;
    const world = mc.the_world orelse return;
    var var2: f64 = @as(f64, oop.virtual(PlayerController, "getBlockReachDistance", mc.player_controller.?, .{}));
    const view = self.viewEntity();
    const view_entity = asEntity(view);
    mc.object_mouse_over = view.rayTrace(var2, var1);
    var var4 = var2;
    const var6 = oop.virtual(EntityLiving, "getPosition", view, .{var1});
    if (mc.object_mouse_over) |hit| {
        var4 = hit.hit_vec.distanceTo(var6);
    }

    if (isControllerTest(mc.player_controller.?)) {
        var2 = 32.0;
    } else {
        if (var4 > 3.0) {
            var4 = 3.0;
        }

        var2 = var4;
    }

    const var7 = oop.virtual(EntityLiving, "getLook", view, .{var1});
    const var8 = var6.addVector(var7.x_coord * var2, var7.y_coord * var2, var7.z_coord * var2);
    self.pointed_entity = null;
    const var9: f32 = 1.0;
    const box: *AxisAlignedBB = view_entity.bounding_box.addCoord(var7.x_coord * var2, var7.y_coord * var2, var7.z_coord * var2).expand(var9, var9, var9);
    const var10 = world.getEntitiesWithinAABBExcludingEntity(view_entity, box);
    var var11: f64 = 0.0;

    var var13: usize = 0;
    while (var13 < var10.len) : (var13 += 1) {
        const var14 = var10[var13];
        if (oop.virtual(Entity, "canBeCollidedWith", var14, .{})) {
            const var15 = oop.virtual(Entity, "getCollisionBorderSize", var14, .{});
            const var16 = var14.bounding_box.expand(var15, var15, var15);
            const var17 = var16.calculateIntercept(var6, var8);
            if (var16.isVecInside(var6)) {
                if (0.0 < var11 or var11 == 0.0) {
                    self.pointed_entity = var14;
                    var11 = 0.0;
                }
            } else if (var17) |found| {
                const var18 = var6.distanceTo(found.hit_vec);
                if (var18 < var11 or var11 == 0.0) {
                    self.pointed_entity = var14;
                    var11 = var18;
                }
            }
        }
    }

    if (self.pointed_entity != null and !isControllerTest(mc.player_controller.?)) {
        mc.object_mouse_over = .initEntity(self.pointed_entity.?);
    }
}

/// java: EntityRenderer.getFOVModifier(F)F
pub fn getFOVModifier(self: *EntityRenderer, var1: f32) f32 {
    const var2 = self.viewEntity();
    var var3: f32 = 70.0;
    if (insideOf(var2, Material.water)) {
        var3 = 60.0;
    }

    if (var2.health <= 0) {
        const var4 = @as(f32, @floatFromInt(var2.death_time)) + var1;
        var3 /= (1.0 - 500.0 / (var4 + 500.0)) * 2.0 + 1.0;
    }

    return var3 + self.field_22221_y + (self.field_22222_x - self.field_22221_y) * var1;
}

/// java: EntityRenderer.hurtCameraEffect(F)V
pub fn hurtCameraEffect(self: *EntityRenderer, var1: f32) void {
    const var2 = self.viewEntity();
    var var3 = @as(f32, @floatFromInt(var2.hurt_time)) - var1;
    var var4: f32 = undefined;
    if (var2.health <= 0) {
        var4 = @as(f32, @floatFromInt(var2.death_time)) + var1;
        GL11.glRotatef(40.0 - 8000.0 / (var4 + 200.0), 0.0, 0.0, 1.0);
    }

    if (!(var3 < 0.0)) {
        var3 /= @as(f32, @floatFromInt(var2.max_hurt_time));
        var3 = MathHelper.sin(var3 * var3 * var3 * var3 * pi_f);
        var4 = var2.attacked_at_yaw;
        GL11.glRotatef(-var4, 0.0, 1.0, 0.0);
        GL11.glRotatef(-var3 * 14.0, 0.0, 0.0, 1.0);
        GL11.glRotatef(var4, 0.0, 1.0, 0.0);
    }
}

/// java: EntityRenderer.setupViewBobbing(F)V
pub fn setupViewBobbing(self: *EntityRenderer, var1: f32) void {
    const living = self.viewEntity();
    if (oop.instanceOf(EntityPlayer, living)) {
        const var2 = oop.cast(EntityPlayer, living);
        const e = asEntity(living);
        const var3 = e.distance_walked_modified - e.prev_distance_walked_modified;
        const var4 = -(e.distance_walked_modified + var3 * var1);
        const var5 = var2.field_775_e + (var2.field_774_f - var2.field_775_e) * var1;
        const var6 = living.camera_pitch + (living.field_9328_r - living.camera_pitch) * var1;
        GL11.glTranslatef(MathHelper.sin(var4 * pi_f) * var5 * 0.5, -@abs(MathHelper.cos(var4 * pi_f) * var5), 0.0);
        GL11.glRotatef(MathHelper.sin(var4 * pi_f) * var5 * 3.0, 0.0, 0.0, 1.0);
        GL11.glRotatef(@abs(MathHelper.cos(var4 * pi_f - 0.2) * var5) * 5.0, 1.0, 0.0, 0.0);
        GL11.glRotatef(var6, 1.0, 0.0, 0.0);
    }
}

/// java: EntityRenderer.orientCamera(F)V
pub fn orientCamera(self: *EntityRenderer, var1: f32) void {
    const living = self.viewEntity();
    const var2 = asEntity(living);
    const settings = self.mc.game_settings;
    const partial: f64 = var1;
    var var3 = var2.y_offset - @as(f32, 1.62);
    var var4 = var2.prev_pos_x + (var2.pos_x - var2.prev_pos_x) * partial;
    var var6 = var2.prev_pos_y + (var2.pos_y - var2.prev_pos_y) * partial - @as(f64, var3);
    var var8 = var2.prev_pos_z + (var2.pos_z - var2.prev_pos_z) * partial;
    GL11.glRotatef(self.field_22230_a + (self.field_22220_z - self.field_22230_a) * var1, 0.0, 0.0, 1.0);
    if (oop.virtual(EntityLiving, "isPlayerSleeping", living, .{})) {
        var3 = @floatCast(@as(f64, var3) + 1.0);
        GL11.glTranslatef(0.0, 0.3, 0.0);
        if (!settings.field_22273_e) {
            const world = self.mc.the_world.?;
            const var10 = world.getBlockId(MathHelper.floorDouble(var2.pos_x), MathHelper.floorDouble(var2.pos_y), MathHelper.floorDouble(var2.pos_z));
            if (var10 == Blocks.id.blockBed) {
                const var11 = world.getBlockMetadata(MathHelper.floorDouble(var2.pos_x), MathHelper.floorDouble(var2.pos_y), MathHelper.floorDouble(var2.pos_z));
                const var12 = var11 & 3;
                GL11.glRotatef(@floatFromInt(var12 *% 90), 0.0, 1.0, 0.0);
            }

            GL11.glRotatef(var2.prev_rotation_yaw + (var2.rotation_yaw - var2.prev_rotation_yaw) * var1 + 180.0, 0.0, -1.0, 0.0);
            GL11.glRotatef(var2.prev_rotation_pitch + (var2.rotation_pitch - var2.prev_rotation_pitch) * var1, -1.0, 0.0, 0.0);
        }
    } else if (settings.third_person_view) {
        var var27: f64 = self.field_22227_s + (self.field_22228_r - self.field_22227_s) * var1;
        var var13: f32 = undefined;
        var var28: f32 = undefined;
        if (settings.field_22273_e) {
            var28 = self.field_22225_u + (self.field_22226_t - self.field_22225_u) * var1;
            var13 = self.field_22223_w + (self.field_22224_v - self.field_22223_w) * var1;
            GL11.glTranslatef(0.0, 0.0, @floatCast(-var27));
            GL11.glRotatef(var13, 1.0, 0.0, 0.0);
            GL11.glRotatef(var28, 0.0, 1.0, 0.0);
        } else {
            var28 = var2.rotation_yaw;
            var13 = var2.rotation_pitch;
            const var14 = @as(f64, -MathHelper.sin(var28 / 180.0 * pi_f) * MathHelper.cos(var13 / 180.0 * pi_f)) * var27;
            const var16 = @as(f64, MathHelper.cos(var28 / 180.0 * pi_f) * MathHelper.cos(var13 / 180.0 * pi_f)) * var27;
            const var18 = @as(f64, -MathHelper.sin(var13 / 180.0 * pi_f)) * var27;

            var var20: i32 = 0;
            while (var20 < 8) : (var20 += 1) {
                var var21: f32 = @floatFromInt((var20 & 1) * 2 - 1);
                var var22: f32 = @floatFromInt(((var20 >> 1) & 1) * 2 - 1);
                var var23: f32 = @floatFromInt(((var20 >> 2) & 1) * 2 - 1);
                var21 *= 0.1;
                var22 *= 0.1;
                var23 *= 0.1;
                const from = Vec3D.createVector(var4 + @as(f64, var21), var6 + @as(f64, var22), var8 + @as(f64, var23));
                const to = Vec3D.createVector(var4 - var14 + @as(f64, var21) + @as(f64, var23), var6 - var18 + @as(f64, var22), var8 - var16 + @as(f64, var23));
                if (self.mc.the_world.?.rayTraceBlocks(from, to)) |var24| {
                    const var25 = var24.hit_vec.distanceTo(Vec3D.createVector(var4, var6, var8));
                    if (var25 < var27) {
                        var27 = var25;
                    }
                }
            }

            GL11.glRotatef(var2.rotation_pitch - var13, 1.0, 0.0, 0.0);
            GL11.glRotatef(var2.rotation_yaw - var28, 0.0, 1.0, 0.0);
            GL11.glTranslatef(0.0, 0.0, @floatCast(-var27));
            GL11.glRotatef(var28 - var2.rotation_yaw, 0.0, 1.0, 0.0);
            GL11.glRotatef(var13 - var2.rotation_pitch, 1.0, 0.0, 0.0);
        }
    } else {
        GL11.glTranslatef(0.0, 0.0, -0.1);
    }

    if (!settings.field_22273_e) {
        GL11.glRotatef(var2.prev_rotation_pitch + (var2.rotation_pitch - var2.prev_rotation_pitch) * var1, 1.0, 0.0, 0.0);
        GL11.glRotatef(var2.prev_rotation_yaw + (var2.rotation_yaw - var2.prev_rotation_yaw) * var1 + 180.0, 0.0, 1.0, 0.0);
    }

    GL11.glTranslatef(0.0, var3, 0.0);
    var4 = var2.prev_pos_x + (var2.pos_x - var2.prev_pos_x) * partial;
    var6 = var2.prev_pos_y + (var2.pos_y - var2.prev_pos_y) * partial - @as(f64, var3);
    var8 = var2.prev_pos_z + (var2.pos_z - var2.prev_pos_z) * partial;
    self.cloud_fog = self.mc.render_global.func_27307_a(var4, var6, var8, var1);
}

/// java: EntityRenderer.setupCameraTransform(FI)V
pub fn setupCameraTransform(self: *EntityRenderer, var1: f32, var2: i32) void {
    const mc = self.mc;
    self.far_plane_distance = @floatFromInt(int.ishr(256, mc.game_settings.render_distance));
    GL11.glMatrixMode(GL11.GL_PROJECTION);
    GL11.glLoadIdentity();
    const var3: f32 = 0.07;
    if (mc.game_settings.anaglyph) {
        GL11.glTranslatef(@as(f32, @floatFromInt(-%(var2 *% 2 -% 1))) * var3, 0.0, 0.0);
    }

    if (self.camera_zoom != 1.0) {
        GL11.glTranslatef(@floatCast(self.camera_yaw), @floatCast(-self.camera_pitch), 0.0);
        GL11.glScaled(self.camera_zoom, self.camera_zoom, 1.0);
        self.perspective(var1);
    } else {
        self.perspective(var1);
    }

    GL11.glMatrixMode(GL11.GL_MODELVIEW);
    GL11.glLoadIdentity();
    if (mc.game_settings.anaglyph) {
        GL11.glTranslatef(@as(f32, @floatFromInt(var2 *% 2 -% 1)) * 0.1, 0.0, 0.0);
    }

    self.hurtCameraEffect(var1);
    if (mc.game_settings.view_bobbing) {
        self.setupViewBobbing(var1);
    }

    const player = mc.the_player.?;
    const var4 = player.prev_time_in_portal + (player.time_in_portal - player.prev_time_in_portal) * var1;
    if (var4 > 0.0) {
        var var5 = 5.0 / (var4 * var4 + 5.0) - var4 * 0.04;
        var5 *= var5;
        const count: f32 = @floatFromInt(self.renderer_update_count);
        GL11.glRotatef((count + var1) * 20.0, 0.0, 1.0, 1.0);
        GL11.glScalef(1.0 / var5, 1.0, 1.0);
        GL11.glRotatef(-(count + var1) * 20.0, 0.0, 1.0, 1.0);
    }

    self.orientCamera(var1);
}

fn perspective(self: *EntityRenderer, partial: f32) void {
    const fov = self.getFOVModifier(partial);
    GL11.gluPerspective(fov, @as(f32, @floatFromInt(self.mc.display_width)) / @as(f32, @floatFromInt(self.mc.display_height)), 0.05, self.far_plane_distance * 2.0);
}

/// java: EntityRenderer.func_4135_b(FI)V
pub fn func_4135_b(self: *EntityRenderer, var1: f32, var2: i32) void {
    const settings = self.mc.game_settings;
    GL11.glLoadIdentity();
    if (settings.anaglyph) {
        GL11.glTranslatef(@as(f32, @floatFromInt(var2 *% 2 -% 1)) * 0.1, 0.0, 0.0);
    }

    GL11.glPushMatrix();
    self.hurtCameraEffect(var1);
    if (settings.view_bobbing) {
        self.setupViewBobbing(var1);
    }

    if (!settings.third_person_view and !oop.virtual(EntityLiving, "isPlayerSleeping", self.viewEntity(), .{}) and !settings.hide_gui) {
        self.item_renderer.renderItemInFirstPerson(var1);
    }

    GL11.glPopMatrix();
    if (!settings.third_person_view and !oop.virtual(EntityLiving, "isPlayerSleeping", self.viewEntity(), .{})) {
        self.item_renderer.renderOverlays(var1);
        self.hurtCameraEffect(var1);
    }

    if (settings.view_bobbing) {
        self.setupViewBobbing(var1);
    }
}

/// java: EntityRenderer.updateCameraAndRender(F)V
pub fn updateCameraAndRender(self: *EntityRenderer, var1: f32) anyerror!void {
    const mc = self.mc;
    if (!Minecraft.lwjgl.isActive()) {
        if (currentTimeMillis(mc) -% self.prev_frame_time > 500) {
            try mc.displayInGameMenu();
        }
    } else {
        self.prev_frame_time = currentTimeMillis(mc);
    }

    if (mc.in_game_has_focus) {
        mc.mouse_helper.mouseXYChange();
        const var2 = mc.game_settings.mouse_sensitivity * 0.6 + 0.2;
        const var3 = var2 * var2 * var2 * 8.0;
        var var4 = @as(f32, @floatFromInt(mc.mouse_helper.delta_x)) * var3;
        var var5 = @as(f32, @floatFromInt(mc.mouse_helper.delta_y)) * var3;
        var var6: i8 = 1;
        if (mc.game_settings.invert_mouse) {
            var6 = -1;
        }

        if (mc.game_settings.smooth_camera) {
            var4 = self.mouse_filter_x_axis.func_22386_a(var4, 0.05 * var3);
            var5 = self.mouse_filter_y_axis.func_22386_a(var5, 0.05 * var3);
        }

        oop.virtual(Entity, "func_346_d", oop.cast(Entity, mc.the_player.?), .{ var4, var5 * @as(f32, @floatFromInt(var6)) });
    }

    if (!mc.skip_render_world) {
        field_28135_a = mc.game_settings.anaglyph;
        const var13: ScaledResolution = .init(mc.game_settings, mc.display_width, mc.display_height);
        const var14 = var13.getScaledWidth();
        const var15 = var13.getScaledHeight();
        const var16 = int.idiv(Minecraft.lwjgl.getMouseX() *% var14, mc.display_width);
        const var17 = var15 -% int.idiv(Minecraft.lwjgl.getMouseY() *% var15, mc.display_height) -% 1;
        var var7: i16 = 200;
        if (mc.game_settings.limit_framerate == 1) {
            var7 = 120;
        }

        if (mc.game_settings.limit_framerate == 2) {
            var7 = 40;
        }

        const frame: i64 = @divTrunc(@as(i32, 1000000000), @as(i32, var7));
        if (mc.the_world != null) {
            if (mc.game_settings.limit_framerate == 0) {
                self.renderWorld(var1, 0);
            } else {
                self.renderWorld(var1, self.field_28133_i +% frame);
            }

            if (mc.game_settings.limit_framerate == 2) {
                const var8 = int.ldiv(self.field_28133_i +% frame -% nanoTime(mc), 1000000);
                if (var8 > 0 and var8 < 500) {
                    sleep(mc, var8);
                }
            }

            self.field_28133_i = nanoTime(mc);
            if (!mc.game_settings.hide_gui or mc.current_screen != null) {
                try mc.ingame_gui.renderGameOverlay(var1, mc.current_screen != null, var16, var17);
            }
        } else {
            GL11.glViewport(0, 0, mc.display_width, mc.display_height);
            GL11.glMatrixMode(GL11.GL_PROJECTION);
            GL11.glLoadIdentity();
            GL11.glMatrixMode(GL11.GL_MODELVIEW);
            GL11.glLoadIdentity();
            self.func_905_b();
            if (mc.game_settings.limit_framerate == 2) {
                var var8 = int.ldiv(self.field_28133_i +% frame -% nanoTime(mc), 1000000);
                if (var8 < 0) {
                    var8 +%= 10;
                }

                if (var8 > 0 and var8 < 500) {
                    sleep(mc, var8);
                }
            }

            self.field_28133_i = nanoTime(mc);
        }

        if (mc.current_screen) |screen| {
            GL11.glClear(GL11.GL_DEPTH_BUFFER_BIT);
            try oop.virtual(GuiScreen, "drawScreen", screen, .{ var16, var17, var1 });
            if (mc.current_screen) |after| {
                if (after.field_25091_h) |*particles| {
                    particles.func_25087_a(var1);
                }
            }
        }
    }
}

/// java: EntityRenderer.renderWorld(FJ)V
pub fn renderWorld(self: *EntityRenderer, var1: f32, var2: i64) void {
    const mc = self.mc;
    const partial: f64 = var1;
    GL11.glEnable(GL11.GL_CULL_FACE);
    GL11.glEnable(GL11.GL_DEPTH_TEST);
    if (mc.render_view_entity == null) {
        mc.render_view_entity = mc.the_player;
    }

    self.getMouseOver(var1);
    const var4 = self.viewEntity();
    const entity = asEntity(var4);
    const var5 = &mc.render_global;
    const var6 = &mc.effect_renderer;
    const var7 = entity.last_tick_pos_x + (entity.pos_x - entity.last_tick_pos_x) * partial;
    const var9 = entity.last_tick_pos_y + (entity.pos_y - entity.last_tick_pos_y) * partial;
    const var11 = entity.last_tick_pos_z + (entity.pos_z - entity.last_tick_pos_z) * partial;
    if (mc.the_world.?.getIChunkProvider()) |var13| {
        const probe: *ChunkProviderLoadOrGenerate = @ptrCast(@alignCast(var13.ptr));
        if (var13.vtable == IChunkProvider.from(ChunkProviderLoadOrGenerate, probe).vtable) {
            const var15 = MathHelper.floorFloat(@floatFromInt(int.d2i(var7))) >> 4;
            const z = MathHelper.floorFloat(@floatFromInt(int.d2i(var11))) >> 4;
            probe.setCurrentChunkOver(var15, z);
        }
    }

    var var18: i32 = 0;
    while (var18 < 2) : (var18 += 1) {
        if (mc.game_settings.anaglyph) {
            anaglyph_field = var18;
            if (anaglyph_field == 0) {
                GL11.glColorMask(false, true, true, false);
            } else {
                GL11.glColorMask(true, false, false, false);
            }
        }

        GL11.glViewport(0, 0, mc.display_width, mc.display_height);
        self.updateFogColor(var1);
        GL11.glClear(GL11.GL_DEPTH_BUFFER_BIT | GL11.GL_COLOR_BUFFER_BIT);
        GL11.glEnable(GL11.GL_CULL_FACE);
        self.setupCameraTransform(var1, var18);
        _ = ClippingHelperImpl.getInstance();
        if (mc.game_settings.render_distance < 2) {
            self.setupFog(-1, var1);
            var5.renderSky(var1);
        }

        GL11.glEnable(GL11.GL_FOG);
        self.setupFog(1, var1);
        if (mc.game_settings.ambient_occlusion) {
            GL11.glShadeModel(GL11.GL_SMOOTH);
        }

        var var19: Frustrum = .init();
        var19.setPosition(var7, var9, var11);
        mc.render_global.clipRenderersByFrustrum(var19.interface(), var1);
        if (var18 == 0) {
            while (!mc.render_global.updateRenderers(var4, false) and var2 != 0) {
                const var20 = var2 -% nanoTime(mc);
                if (var20 < 0 or var20 > 1000000000) {
                    break;
                }
            }
        }

        self.setupFog(0, var1);
        GL11.glEnable(GL11.GL_FOG);
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, mc.render_engine.getTexture("/terrain.png"));
        RenderHelper.disableStandardItemLighting();
        _ = var5.sortAndRender(var4, 0, partial);
        GL11.glShadeModel(GL11.GL_FLAT);
        RenderHelper.enableStandardItemLighting();
        var5.renderEntities(oop.virtual(EntityLiving, "getPosition", var4, .{var1}), var19.interface(), var1);
        var6.func_1187_b(entity, var1);
        RenderHelper.disableStandardItemLighting();
        self.setupFog(0, var1);
        var6.renderParticles(entity, var1);
        if (mc.object_mouse_over != null and insideOf(var4, Material.water) and oop.instanceOf(EntityPlayer, var4)) {
            const var21 = oop.cast(EntityPlayer, var4);
            GL11.glDisable(GL11.GL_ALPHA_TEST);
            var5.drawBlockBreaking(var21, mc.object_mouse_over.?, 0, var21.inventory.getCurrentItem(), var1);
            var5.drawSelectionBox(var21, mc.object_mouse_over.?, 0, var21.inventory.getCurrentItem(), var1);
            GL11.glEnable(GL11.GL_ALPHA_TEST);
        }

        GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
        self.setupFog(0, var1);
        GL11.glEnable(GL11.GL_BLEND);
        GL11.glDisable(GL11.GL_CULL_FACE);
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, mc.render_engine.getTexture("/terrain.png"));
        if (mc.game_settings.fancy_graphics) {
            if (mc.game_settings.ambient_occlusion) {
                GL11.glShadeModel(GL11.GL_SMOOTH);
            }

            GL11.glColorMask(false, false, false, false);
            const var16 = var5.sortAndRender(var4, 1, partial);
            if (mc.game_settings.anaglyph) {
                if (anaglyph_field == 0) {
                    GL11.glColorMask(false, true, true, true);
                } else {
                    GL11.glColorMask(true, false, false, true);
                }
            } else {
                GL11.glColorMask(true, true, true, true);
            }

            if (var16 > 0) {
                var5.renderAllRenderLists(1, partial);
            }

            GL11.glShadeModel(GL11.GL_FLAT);
        } else {
            _ = var5.sortAndRender(var4, 1, partial);
        }

        GL11.glDepthMask(true);
        GL11.glEnable(GL11.GL_CULL_FACE);
        GL11.glDisable(GL11.GL_BLEND);
        if (self.camera_zoom == 1.0 and oop.instanceOf(EntityPlayer, var4) and mc.object_mouse_over != null and !insideOf(var4, Material.water)) {
            const var21 = oop.cast(EntityPlayer, var4);
            GL11.glDisable(GL11.GL_ALPHA_TEST);
            var5.drawBlockBreaking(var21, mc.object_mouse_over.?, 0, var21.inventory.getCurrentItem(), var1);
            var5.drawSelectionBox(var21, mc.object_mouse_over.?, 0, var21.inventory.getCurrentItem(), var1);
            GL11.glEnable(GL11.GL_ALPHA_TEST);
        }

        self.renderRainSnow(var1);
        GL11.glDisable(GL11.GL_FOG);
        self.setupFog(0, var1);
        GL11.glEnable(GL11.GL_FOG);
        var5.renderClouds(var1);
        GL11.glDisable(GL11.GL_FOG);
        self.setupFog(1, var1);
        if (self.camera_zoom == 1.0) {
            GL11.glClear(GL11.GL_DEPTH_BUFFER_BIT);
            self.func_4135_b(var1, var18);
        }

        if (!mc.game_settings.anaglyph) {
            return;
        }
    }

    GL11.glColorMask(true, true, true, false);
}

/// java: EntityRenderer.addRainParticles()V
pub fn addRainParticles(self: *EntityRenderer) void {
    var var1 = self.mc.the_world.?.func_27162_g(1.0);
    if (!self.mc.game_settings.fancy_graphics) {
        var1 /= 2.0;
    }

    if (var1 != 0.0) {
        self.random.setSeed(@as(i64, self.renderer_update_count) *% 312987231);
        const var2 = asEntity(self.viewEntity());
        const var3 = self.mc.the_world.?;
        const var4 = MathHelper.floorDouble(var2.pos_x);
        const var5 = MathHelper.floorDouble(var2.pos_y);
        const var6 = MathHelper.floorDouble(var2.pos_z);
        const var7: i32 = 10;
        var var8: f64 = 0.0;
        var var10: f64 = 0.0;
        var var12: f64 = 0.0;
        var var14: i32 = 0;

        var var15: i32 = 0;
        while (var15 < int.f2i(100.0 * var1 * var1)) : (var15 += 1) {
            const var16 = var4 +% self.random.nextIntBound(var7) -% self.random.nextIntBound(var7);
            const var17 = var6 +% self.random.nextIntBound(var7) -% self.random.nextIntBound(var7);
            const var18 = var3.findTopSolidBlock(var16, var17);
            const var19 = var3.getBlockId(var16, var18 -% 1, var17);
            if (var18 <= var5 +% var7 and var18 >= var5 -% var7 and oop.virtual(WorldChunkManager, "getBiomeGenAt", var3.getWorldChunkManager(), .{ var16, var17 }).canSpawnLightningBolt()) {
                const var20 = self.random.nextFloat();
                const var21 = self.random.nextFloat();
                if (var19 > 0) {
                    const block = Block.blocksList[@intCast(var19)].?;
                    const x: f64 = @as(f32, @floatFromInt(var16)) + var20;
                    const z: f64 = @as(f32, @floatFromInt(var17)) + var21;
                    const top: f64 = @as(f32, @floatFromInt(var18)) + @as(f32, 0.1);
                    if (block.block_material == Material.lava) {
                        if (new_smoke_fx) |make| self.mc.effect_renderer.addEffect(make(.{ .world = var3, .x = x, .y = top - block.min_y, .z = z }));
                    } else {
                        var14 +%= 1;
                        if (self.random.nextIntBound(var14) == 0) {
                            var8 = x;
                            var10 = top - block.min_y;
                            var12 = z;
                        }

                        if (new_rain_fx) |make| self.mc.effect_renderer.addEffect(make(.{ .world = var3, .x = x, .y = top - block.min_y, .z = z }));
                    }
                }
            }
        }

        if (var14 > 0) {
            const bound = self.random.nextIntBound(3);
            const counter = self.rain_sound_counter;
            self.rain_sound_counter +%= 1;
            if (bound < counter) {
                self.rain_sound_counter = 0;
                if (var10 > var2.pos_y + 1.0 and var3.findTopSolidBlock(MathHelper.floorDouble(var2.pos_x), MathHelper.floorDouble(var2.pos_z)) > MathHelper.floorDouble(var2.pos_y)) {
                    self.mc.the_world.?.playSoundEffect(var8, var10, var12, "ambient.weather.rain", 0.1, 0.5);
                } else {
                    self.mc.the_world.?.playSoundEffect(var8, var10, var12, "ambient.weather.rain", 0.2, 1.0);
                }
            }
        }
    }
}

fn rainSeed(x: i32, z: i32) i32 {
    return x *% x *% 3121 +% x *% 45238971 +% z *% z *% 418711 +% z *% 13761;
}

/// java: EntityRenderer.renderRainSnow(F)V
pub fn renderRainSnow(self: *EntityRenderer, var1: f32) void {
    const mc = self.mc;
    const var2 = mc.the_world.?.func_27162_g(var1);
    if (var2 <= 0.0) return;

    const var3 = asEntity(self.viewEntity());
    const var4 = mc.the_world.?;
    const var5 = MathHelper.floorDouble(var3.pos_x);
    const var6 = MathHelper.floorDouble(var3.pos_y);
    const var7 = MathHelper.floorDouble(var3.pos_z);
    const var8 = &Tessellator.instance;
    GL11.glDisable(GL11.GL_CULL_FACE);
    GL11.glNormal3f(0.0, 1.0, 0.0);
    GL11.glEnable(GL11.GL_BLEND);
    GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
    GL11.glAlphaFunc(GL11.GL_GREATER, 0.01);
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, mc.render_engine.getTexture("/environment/snow.png"));
    const partial: f64 = var1;
    const var9 = var3.last_tick_pos_x + (var3.pos_x - var3.last_tick_pos_x) * partial;
    const var11 = var3.last_tick_pos_y + (var3.pos_y - var3.last_tick_pos_y) * partial;
    const var13 = var3.last_tick_pos_z + (var3.pos_z - var3.last_tick_pos_z) * partial;
    const var15 = MathHelper.floorDouble(var11);
    var var16: i32 = 5;
    if (mc.game_settings.fancy_graphics) {
        var16 = 10;
    }

    const var17 = oop.virtual(WorldChunkManager, "getBiomes", var4.getWorldChunkManager(), .{ var5 -% var16, var7 -% var16, var16 * 2 + 1, var16 * 2 + 1 });
    var var18: usize = 0;

    var var19 = var5 -% var16;
    while (var19 <= var5 +% var16) : (var19 +%= 1) {
        var var20 = var7 -% var16;
        while (var20 <= var7 +% var16) : (var20 +%= 1) {
            const var21 = var17[var18];
            var18 += 1;
            if (var21.getEnableSnow()) {
                var var22 = var4.findTopSolidBlock(var19, var20);
                if (var22 < 0) {
                    var22 = 0;
                }

                var var23 = var22;
                if (var22 < var15) {
                    var23 = var15;
                }

                var var24 = var6 -% var16;
                var var25 = var6 +% var16;
                if (var24 < var22) {
                    var24 = var22;
                }

                if (var25 < var22) {
                    var25 = var22;
                }

                const var26: f32 = 1.0;
                if (var24 != var25) {
                    self.random.setSeed(rainSeed(var19, var20));
                    const var27 = @as(f32, @floatFromInt(self.renderer_update_count)) + var1;
                    const var28 = (@as(f32, @floatFromInt(self.renderer_update_count & 511)) + var1) / 512.0;
                    const first = self.random.nextFloat();
                    const var29 = first + var27 * 0.01 * @as(f32, @floatCast(self.random.nextGaussian()));
                    const second = self.random.nextFloat();
                    const var30 = second + var27 * @as(f32, @floatCast(self.random.nextGaussian())) * 0.001;
                    const var31 = @as(f64, @as(f32, @floatFromInt(var19)) + 0.5) - var3.pos_x;
                    const var33 = @as(f64, @as(f32, @floatFromInt(var20)) + 0.5) - var3.pos_z;
                    const var35 = MathHelper.sqrtDouble(var31 * var31 + var33 * var33) / @as(f32, @floatFromInt(var16));
                    var8.startDrawingQuads();
                    const var36 = var4.getLightBrightness(var19, var23, var20);
                    GL11.glColor4f(var36, var36, var36, ((1.0 - var35 * var35) * 0.3 + 0.5) * var2);
                    var8.setTranslationD(-var9 * 1.0, -var11 * 1.0, -var13 * 1.0);
                    const low: f64 = @floatFromInt(var24);
                    const high: f64 = @floatFromInt(var25);
                    const x0: f64 = @floatFromInt(var19 +% 0);
                    const x1: f64 = @floatFromInt(var19 +% 1);
                    const z0: f64 = @floatFromInt(var20 +% 0);
                    const z1: f64 = @floatFromInt(var20 +% 1);
                    const xm = @as(f64, @floatFromInt(var19)) + 0.5;
                    const zm = @as(f64, @floatFromInt(var20)) + 0.5;
                    const tex_u0: f64 = @as(f32, 0.0) * var26 + var29;
                    const tex_u1: f64 = @as(f32, 1.0) * var26 + var29;
                    const tex_v0: f64 = @as(f32, @floatFromInt(var24)) * var26 / 4.0 + var28 * var26 + var30;
                    const tex_v1: f64 = @as(f32, @floatFromInt(var25)) * var26 / 4.0 + var28 * var26 + var30;
                    var8.addVertexWithUV(x0, low, zm, tex_u0, tex_v0);
                    var8.addVertexWithUV(x1, low, zm, tex_u1, tex_v0);
                    var8.addVertexWithUV(x1, high, zm, tex_u1, tex_v1);
                    var8.addVertexWithUV(x0, high, zm, tex_u0, tex_v1);
                    var8.addVertexWithUV(xm, low, z0, tex_u0, tex_v0);
                    var8.addVertexWithUV(xm, low, z1, tex_u1, tex_v0);
                    var8.addVertexWithUV(xm, high, z1, tex_u1, tex_v1);
                    var8.addVertexWithUV(xm, high, z0, tex_u0, tex_v1);
                    var8.setTranslationD(0.0, 0.0, 0.0);
                    var8.draw();
                }
            }
        }
    }

    GL11.glBindTexture(GL11.GL_TEXTURE_2D, mc.render_engine.getTexture("/environment/rain.png"));
    if (mc.game_settings.fancy_graphics) {
        var16 = 10;
    }

    var18 = 0;

    var19 = var5 -% var16;
    while (var19 <= var5 +% var16) : (var19 +%= 1) {
        var var20 = var7 -% var16;
        while (var20 <= var7 +% var16) : (var20 +%= 1) {
            const var21 = var17[var18];
            var18 += 1;
            if (var21.canSpawnLightningBolt()) {
                const var22 = var4.findTopSolidBlock(var19, var20);
                var var23 = var6 -% var16;
                var var24 = var6 +% var16;
                if (var23 < var22) {
                    var23 = var22;
                }

                if (var24 < var22) {
                    var24 = var22;
                }

                const var37: f32 = 1.0;
                if (var23 != var24) {
                    self.random.setSeed(rainSeed(var19, var20));
                    const bits = (self.renderer_update_count +% rainSeed(var19, var20)) & 31;
                    const var26 = (@as(f32, @floatFromInt(bits)) + var1) / 32.0 * (3.0 + self.random.nextFloat());
                    const var38 = @as(f64, @as(f32, @floatFromInt(var19)) + 0.5) - var3.pos_x;
                    const var39 = @as(f64, @as(f32, @floatFromInt(var20)) + 0.5) - var3.pos_z;
                    const var40 = MathHelper.sqrtDouble(var38 * var38 + var39 * var39) / @as(f32, @floatFromInt(var16));
                    var8.startDrawingQuads();
                    const var32 = var4.getLightBrightness(var19, 128, var20) * 0.85 + 0.15;
                    GL11.glColor4f(var32, var32, var32, ((1.0 - var40 * var40) * 0.5 + 0.5) * var2);
                    var8.setTranslationD(-var9 * 1.0, -var11 * 1.0, -var13 * 1.0);
                    const low: f64 = @floatFromInt(var23);
                    const high: f64 = @floatFromInt(var24);
                    const x0: f64 = @floatFromInt(var19 +% 0);
                    const x1: f64 = @floatFromInt(var19 +% 1);
                    const z0: f64 = @floatFromInt(var20 +% 0);
                    const z1: f64 = @floatFromInt(var20 +% 1);
                    const xm = @as(f64, @floatFromInt(var19)) + 0.5;
                    const zm = @as(f64, @floatFromInt(var20)) + 0.5;
                    const tex_u0: f64 = @as(f32, 0.0) * var37;
                    const tex_u1: f64 = @as(f32, 1.0) * var37;
                    const tex_v0: f64 = @as(f32, @floatFromInt(var23)) * var37 / 4.0 + var26 * var37;
                    const tex_v1: f64 = @as(f32, @floatFromInt(var24)) * var37 / 4.0 + var26 * var37;
                    var8.addVertexWithUV(x0, low, zm, tex_u0, tex_v0);
                    var8.addVertexWithUV(x1, low, zm, tex_u1, tex_v0);
                    var8.addVertexWithUV(x1, high, zm, tex_u1, tex_v1);
                    var8.addVertexWithUV(x0, high, zm, tex_u0, tex_v1);
                    var8.addVertexWithUV(xm, low, z0, tex_u0, tex_v0);
                    var8.addVertexWithUV(xm, low, z1, tex_u1, tex_v0);
                    var8.addVertexWithUV(xm, high, z1, tex_u1, tex_v1);
                    var8.addVertexWithUV(xm, high, z0, tex_u0, tex_v1);
                    var8.setTranslationD(0.0, 0.0, 0.0);
                    var8.draw();
                }
            }
        }
    }

    GL11.glEnable(GL11.GL_CULL_FACE);
    GL11.glDisable(GL11.GL_BLEND);
    GL11.glAlphaFunc(GL11.GL_GREATER, 0.1);
}

/// java: EntityRenderer.func_905_b()V
pub fn func_905_b(self: *EntityRenderer) void {
    const var1: ScaledResolution = .init(self.mc.game_settings, self.mc.display_width, self.mc.display_height);
    GL11.glClear(GL11.GL_DEPTH_BUFFER_BIT);
    GL11.glMatrixMode(GL11.GL_PROJECTION);
    GL11.glLoadIdentity();
    GL11.glOrtho(0.0, var1.field_25121_a, var1.field_25120_b, 0.0, 1000.0, 3000.0);
    GL11.glMatrixMode(GL11.GL_MODELVIEW);
    GL11.glLoadIdentity();
    GL11.glTranslatef(0.0, 0.0, -2000.0);
}

/// java: EntityRenderer.updateFogColor(F)V
pub fn updateFogColor(self: *EntityRenderer, var1: f32) void {
    const var2 = self.mc.the_world.?;
    const var3 = self.viewEntity();
    var var4 = 1.0 / @as(f32, @floatFromInt(4 -% self.mc.game_settings.render_distance));
    var4 = 1.0 - @as(f32, @floatCast(java.Math.pow(var4, 0.25)));
    const var5 = var2.func_4079_a(asEntity(self.viewEntity()), var1);
    const var6: f32 = @floatCast(var5.x_coord);
    const var7: f32 = @floatCast(var5.y_coord);
    const var8: f32 = @floatCast(var5.z_coord);
    const var9 = var2.getFogColor(var1);
    self.fog_color_red = @floatCast(var9.x_coord);
    self.fog_color_green = @floatCast(var9.y_coord);
    self.fog_color_blue = @floatCast(var9.z_coord);
    self.fog_color_red += (var6 - self.fog_color_red) * var4;
    self.fog_color_green += (var7 - self.fog_color_green) * var4;
    self.fog_color_blue += (var8 - self.fog_color_blue) * var4;
    const var10 = var2.func_27162_g(var1);
    var var11: f32 = undefined;
    var var12: f32 = undefined;
    if (var10 > 0.0) {
        var11 = 1.0 - var10 * 0.5;
        var12 = 1.0 - var10 * 0.4;
        self.fog_color_red *= var11;
        self.fog_color_green *= var11;
        self.fog_color_blue *= var12;
    }

    var11 = var2.func_27166_f(var1);
    if (var11 > 0.0) {
        var12 = 1.0 - var11 * 0.5;
        self.fog_color_red *= var12;
        self.fog_color_green *= var12;
        self.fog_color_blue *= var12;
    }

    if (self.cloud_fog) {
        const var16 = var2.func_628_d(var1);
        self.fog_color_red = @floatCast(var16.x_coord);
        self.fog_color_green = @floatCast(var16.y_coord);
        self.fog_color_blue = @floatCast(var16.z_coord);
    } else if (insideOf(var3, Material.water)) {
        self.fog_color_red = 0.02;
        self.fog_color_green = 0.02;
        self.fog_color_blue = 0.2;
    } else if (insideOf(var3, Material.lava)) {
        self.fog_color_red = 0.6;
        self.fog_color_green = 0.1;
        self.fog_color_blue = 0.0;
    }

    var12 = self.fog_color2 + (self.fog_color1 - self.fog_color2) * var1;
    self.fog_color_red *= var12;
    self.fog_color_green *= var12;
    self.fog_color_blue *= var12;
    if (self.mc.game_settings.anaglyph) {
        const var13 = (self.fog_color_red * 30.0 + self.fog_color_green * 59.0 + self.fog_color_blue * 11.0) / 100.0;
        const var14 = (self.fog_color_red * 30.0 + self.fog_color_green * 70.0) / 100.0;
        const var15 = (self.fog_color_red * 30.0 + self.fog_color_blue * 70.0) / 100.0;
        self.fog_color_red = var13;
        self.fog_color_green = var14;
        self.fog_color_blue = var15;
    }

    GL11.glClearColor(self.fog_color_red, self.fog_color_green, self.fog_color_blue, 0.0);
}

/// java: EntityRenderer.setupFog(IF)V
pub fn setupFog(self: *EntityRenderer, var1: i32, _: f32) void {
    const var3 = self.viewEntity();
    GL11.glFog(GL11.GL_FOG_COLOR, self.func_908_a(self.fog_color_red, self.fog_color_green, self.fog_color_blue, 1.0));
    GL11.glNormal3f(0.0, -1.0, 0.0);
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    // The anaglyph greys that Java works out here are never used.
    if (self.cloud_fog) {
        GL11.glFogi(GL11.GL_FOG_MODE, GL11.GL_EXP);
        GL11.glFogf(GL11.GL_FOG_DENSITY, 0.1);
    } else if (insideOf(var3, Material.water)) {
        GL11.glFogi(GL11.GL_FOG_MODE, GL11.GL_EXP);
        GL11.glFogf(GL11.GL_FOG_DENSITY, 0.1);
    } else if (insideOf(var3, Material.lava)) {
        GL11.glFogi(GL11.GL_FOG_MODE, GL11.GL_EXP);
        GL11.glFogf(GL11.GL_FOG_DENSITY, 2.0);
    } else {
        GL11.glFogi(GL11.GL_FOG_MODE, GL11.GL_LINEAR);
        GL11.glFogf(GL11.GL_FOG_START, self.far_plane_distance * 0.25);
        GL11.glFogf(GL11.GL_FOG_END, self.far_plane_distance);
        if (var1 < 0) {
            GL11.glFogf(GL11.GL_FOG_START, 0.0);
            GL11.glFogf(GL11.GL_FOG_END, self.far_plane_distance * 0.8);
        }

        if (GL11.nv_fog_distance) {
            GL11.glFogi(GL11.GL_FOG_DISTANCE_MODE_NV, GL11.GL_EYE_RADIAL_NV);
        }

        if (self.mc.the_world.?.worldProvider().is_nether) {
            GL11.glFogf(GL11.GL_FOG_START, 0.0);
        }
    }

    GL11.glEnable(GL11.GL_COLOR_MATERIAL);
    GL11.glColorMaterial(GL11.GL_FRONT, GL11.GL_AMBIENT);
}

/// java: EntityRenderer.func_908_a(FFFF)Ljava/nio/FloatBuffer;
pub fn func_908_a(self: *EntityRenderer, var1: f32, var2: f32, var3: f32, var4: f32) *nio.FloatBuffer {
    // The renderer is held by value, so the buffer is pointed at its storage on every use.
    self.fog_color_buffer = .wrap(&self.fog_color_storage);
    self.fog_color_buffer.clear();
    for ([_]f32{ var1, var2, var3, var4 }) |value| self.fog_color_buffer.put(value) catch unreachable;
    self.fog_color_buffer.flip();
    return &self.fog_color_buffer;
}
