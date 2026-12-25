const std = @import("std");

const java = @import("java");

const Block = @import("../block/Block.zig");
const Entity = @import("../entity/Entity.zig");
const EntityDiggingFX = @import("../entity/EntityDiggingFX.zig");
const EntityFX = @import("../entity/EntityFX.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const RenderEngine = @import("RenderEngine.zig");
const Tessellator = @import("Tessellator.zig");

const EffectRenderer = @This();

// A particle of a layer: an EntityFX, or what a test stands in for one.
pub const Fx = struct {
    ptr: *anyopaque,
    vtable: *const VTable,

    pub const VTable = struct {
        getFXLayer: *const fn (*anyopaque) i32,
        onUpdate: *const fn (*anyopaque) void,
        isDead: *const fn (*anyopaque) bool,
        renderParticle: *const fn (*anyopaque, *Tessellator, f32, f32, f32, f32, f32, f32) void,
        // Stands in for the garbage collector.
        destroy: *const fn (*anyopaque) void,
    };
};

// What `new EntityDiggingFX(...)` and the calls chained on it take.
pub const DiggingFX = struct {
    world: ?*World,
    x: f64,
    y: f64,
    z: f64,
    motion_x: f64,
    motion_y: f64,
    motion_z: f64,
    block: *Block,
    side: i32,
    meta: i32,
    block_x: i32,
    block_y: i32,
    block_z: i32,
    motion_scale: ?f32 = null,
    size_scale: ?f32 = null,
};

// Lets a test stand in for EntityDiggingFX.
pub var new_digging_fx: ?*const fn (DiggingFX) Fx = null;

fn newDiggingFX(a: DiggingFX) Fx {
    if (new_digging_fx) |make| return make(a);
    const fx = EntityDiggingFX.init(a.world.?, a.x, a.y, a.z, a.motion_x, a.motion_y, a.motion_z, a.block, a.side, a.meta).func_4041_a(a.block_x, a.block_y, a.block_z);
    if (a.motion_scale) |v| _ = fx.base.func_407_b(v);
    if (a.size_scale) |v| _ = fx.base.func_405_d(v);
    return fx.base.handle();
}

// Lets a test stand in for the renderer, as a Java subclass would.
pub const Hooks = struct {
    addBlockHitEffects: ?*const fn (*EffectRenderer, i32, i32, i32, i32) void = null,
    renderParticles: ?*const fn (*EffectRenderer, *Entity, f32) void = null,
    func_1187_b: ?*const fn (*EffectRenderer, *Entity, f32) void = null,
    addBlockDestroyEffects: ?*const fn (*EffectRenderer, i32, i32, i32, i32, i32) void = null,
};

gpa: std.mem.Allocator = std.heap.smp_allocator,
world_obj: ?*World = null,
fx_layers: [4]std.ArrayList(Fx) = @splat(.empty),
renderer: ?*RenderEngine = null,
rand: java.Random = .init(0),
hooks: ?*const Hooks = null,
// Particles dropped while updateEffects may still be looking at them.
updating: bool = false,
retired: std.ArrayList(Fx) = .empty,
statistics_buf: [16]u8 = undefined,

/// java: EffectRenderer.<init>(LWorld;LRenderEngine;)V
pub fn init(gpa: std.mem.Allocator, world: ?*World, renderer: ?*RenderEngine) EffectRenderer {
    var self: EffectRenderer = .{ .gpa = gpa, .rand = .initUnseeded() };
    if (world != null) {
        self.world_obj = world;
    }

    self.renderer = renderer;
    return self;
}

pub fn deinit(self: *EffectRenderer) void {
    for (&self.fx_layers) |*layer| {
        for (layer.items) |fx| fx.vtable.destroy(fx.ptr);
        layer.deinit(self.gpa);
    }
    self.retired.deinit(self.gpa);
}

fn release(self: *EffectRenderer, fx: Fx) void {
    if (self.updating) {
        self.retired.append(self.gpa, fx) catch @panic("OOM");
    } else {
        fx.vtable.destroy(fx.ptr);
    }
}

/// java: EffectRenderer.addEffect(LEntityFX;)V
pub fn addEffect(self: *EffectRenderer, fx: Fx) void {
    const var2: usize = @intCast(fx.vtable.getFXLayer(fx.ptr));
    if (self.fx_layers[var2].items.len >= 4000) {
        self.release(self.fx_layers[var2].orderedRemove(0));
    }

    self.fx_layers[var2].append(self.gpa, fx) catch @panic("OOM");
}

/// java: EffectRenderer.updateEffects()V
pub fn updateEffects(self: *EffectRenderer) void {
    self.updating = true;
    for (0..4) |var1| {
        var var2: usize = 0;
        while (var2 < self.fx_layers[var1].items.len) {
            const var3 = self.fx_layers[var1].items[var2];
            var3.vtable.onUpdate(var3.ptr);
            if (var3.vtable.isDead(var3.ptr)) {
                self.release(self.fx_layers[var1].orderedRemove(var2));
            } else {
                var2 += 1;
            }
        }
    }

    self.updating = false;
    for (self.retired.items) |fx| fx.vtable.destroy(fx.ptr);
    self.retired.clearRetainingCapacity();
}

/// java: EffectRenderer.renderParticles(LEntity;F)V
pub fn renderParticles(self: *EffectRenderer, var1: *Entity, var2: f32) void {
    if (self.hooks) |h| if (h.renderParticles) |f| return f(self, var1, var2);
    const pi: f32 = @floatCast(std.math.pi);
    const var3 = MathHelper.cos(var1.rotation_yaw * pi / 180.0);
    const var4 = MathHelper.sin(var1.rotation_yaw * pi / 180.0);
    const var5 = -var4 * MathHelper.sin(var1.rotation_pitch * pi / 180.0);
    const var6 = var3 * MathHelper.sin(var1.rotation_pitch * pi / 180.0);
    const var7 = MathHelper.cos(var1.rotation_pitch * pi / 180.0);
    EntityFX.interp_pos_x = var1.last_tick_pos_x + (var1.pos_x - var1.last_tick_pos_x) * @as(f64, var2);
    EntityFX.interp_pos_y = var1.last_tick_pos_y + (var1.pos_y - var1.last_tick_pos_y) * @as(f64, var2);
    EntityFX.interp_pos_z = var1.last_tick_pos_z + (var1.pos_z - var1.last_tick_pos_z) * @as(f64, var2);

    for (0..3) |var8| {
        if (self.fx_layers[var8].items.len != 0) {
            var var9: i32 = 0;
            if (var8 == 0) {
                var9 = self.renderer.?.getTexture("/particles.png");
            }

            if (var8 == 1) {
                var9 = self.renderer.?.getTexture("/terrain.png");
            }

            if (var8 == 2) {
                var9 = self.renderer.?.getTexture("/gui/items.png");
            }

            RenderEngine.GL11.glBindTexture(RenderEngine.GL11.GL_TEXTURE_2D, var9);
            const var10 = &Tessellator.instance;
            var10.startDrawingQuads();

            var var11: usize = 0;
            while (var11 < self.fx_layers[var8].items.len) : (var11 += 1) {
                const var12 = self.fx_layers[var8].items[var11];
                var12.vtable.renderParticle(var12.ptr, var10, var2, var3, var7, var4, var5, var6);
            }

            var10.draw();
        }
    }
}

/// java: EffectRenderer.func_1187_b(LEntity;F)V
pub fn func_1187_b(self: *EffectRenderer, var1: *Entity, var2: f32) void {
    if (self.hooks) |h| if (h.func_1187_b) |f| return f(self, var1, var2);
    const var3 = 3;
    if (self.fx_layers[var3].items.len != 0) {
        const var4 = &Tessellator.instance;

        var var5: usize = 0;
        while (var5 < self.fx_layers[var3].items.len) : (var5 += 1) {
            const var6 = self.fx_layers[var3].items[var5];
            var6.vtable.renderParticle(var6.ptr, var4, var2, 0.0, 0.0, 0.0, 0.0, 0.0);
        }
    }
}

/// java: EffectRenderer.clearEffects(LWorld;)V
pub fn clearEffects(self: *EffectRenderer, var1: ?*World) void {
    self.world_obj = var1;

    for (&self.fx_layers) |*layer| {
        for (layer.items) |fx| self.release(fx);
        layer.clearRetainingCapacity();
    }
}

/// java: EffectRenderer.addBlockDestroyEffects(IIIII)V
pub fn addBlockDestroyEffects(self: *EffectRenderer, var1: i32, var2: i32, var3: i32, var4: i32, var5: i32) void {
    if (self.hooks) |h| if (h.addBlockDestroyEffects) |f| return f(self, var1, var2, var3, var4, var5);
    if (var4 != 0) {
        const var6 = Block.blocksList[@intCast(var4)].?;
        const var7 = 4;

        var var8: i32 = 0;
        while (var8 < var7) : (var8 += 1) {
            var var9: i32 = 0;
            while (var9 < var7) : (var9 += 1) {
                var var10: i32 = 0;
                while (var10 < var7) : (var10 += 1) {
                    const var11 = @as(f64, @floatFromInt(var1)) + (@as(f64, @floatFromInt(var8)) + 0.5) / @as(f64, var7);
                    const var13 = @as(f64, @floatFromInt(var2)) + (@as(f64, @floatFromInt(var9)) + 0.5) / @as(f64, var7);
                    const var15 = @as(f64, @floatFromInt(var3)) + (@as(f64, @floatFromInt(var10)) + 0.5) / @as(f64, var7);
                    const var17 = self.rand.nextIntBound(6);
                    self.addEffect(newDiggingFX(.{
                        .world = self.world_obj,
                        .x = var11,
                        .y = var13,
                        .z = var15,
                        .motion_x = var11 - @as(f64, @floatFromInt(var1)) - 0.5,
                        .motion_y = var13 - @as(f64, @floatFromInt(var2)) - 0.5,
                        .motion_z = var15 - @as(f64, @floatFromInt(var3)) - 0.5,
                        .block = var6,
                        .side = var17,
                        .meta = var5,
                        .block_x = var1,
                        .block_y = var2,
                        .block_z = var3,
                    }));
                }
            }
        }
    }
}

/// java: EffectRenderer.addBlockHitEffects(IIII)V
pub fn addBlockHitEffects(self: *EffectRenderer, var1: i32, var2: i32, var3: i32, var4: i32) void {
    if (self.hooks) |h| if (h.addBlockHitEffects) |f| return f(self, var1, var2, var3, var4);
    const var5 = self.world_obj.?.getBlockId(var1, var2, var3);
    if (var5 != 0) {
        const var6 = Block.blocksList[@intCast(var5)].?;
        const var7: f32 = 0.1;
        var var8 = @as(f64, @floatFromInt(var1)) + self.rand.nextDouble() * (var6.max_x - var6.min_x - @as(f64, var7 * 2.0)) + @as(f64, var7) + var6.min_x;
        var var10 = @as(f64, @floatFromInt(var2)) + self.rand.nextDouble() * (var6.max_y - var6.min_y - @as(f64, var7 * 2.0)) + @as(f64, var7) + var6.min_y;
        var var12 = @as(f64, @floatFromInt(var3)) + self.rand.nextDouble() * (var6.max_z - var6.min_z - @as(f64, var7 * 2.0)) + @as(f64, var7) + var6.min_z;
        if (var4 == 0) {
            var10 = @as(f64, @floatFromInt(var2)) + var6.min_y - @as(f64, var7);
        }

        if (var4 == 1) {
            var10 = @as(f64, @floatFromInt(var2)) + var6.max_y + @as(f64, var7);
        }

        if (var4 == 2) {
            var12 = @as(f64, @floatFromInt(var3)) + var6.min_z - @as(f64, var7);
        }

        if (var4 == 3) {
            var12 = @as(f64, @floatFromInt(var3)) + var6.max_z + @as(f64, var7);
        }

        if (var4 == 4) {
            var8 = @as(f64, @floatFromInt(var1)) + var6.min_x - @as(f64, var7);
        }

        if (var4 == 5) {
            var8 = @as(f64, @floatFromInt(var1)) + var6.max_x + @as(f64, var7);
        }

        const meta = self.world_obj.?.getBlockMetadata(var1, var2, var3);
        self.addEffect(newDiggingFX(.{
            .world = self.world_obj,
            .x = var8,
            .y = var10,
            .z = var12,
            .motion_x = 0.0,
            .motion_y = 0.0,
            .motion_z = 0.0,
            .block = var6,
            .side = var4,
            .meta = meta,
            .block_x = var1,
            .block_y = var2,
            .block_z = var3,
            .motion_scale = 0.2,
            .size_scale = 0.6,
        }));
    }
}

/// java: EffectRenderer.getStatistics()Ljava/lang/String;
pub fn getStatistics(self: *EffectRenderer) []const u8 {
    const count = self.fx_layers[0].items.len + self.fx_layers[1].items.len + self.fx_layers[2].items.len;
    return std.fmt.bufPrint(&self.statistics_buf, "{d}", .{count}) catch unreachable;
}
