const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const EffectRenderer = mc.EffectRenderer;
const EntityFX = EffectRenderer.EntityFX;
const Block = mc.Block;

const gpa = std.testing.allocator;

var log: std.ArrayList(u8) = .empty;
var effects: EffectRenderer = .{};
var ids: i32 = 0;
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

const Particle = struct {
    id: i32,
    layer: i32,
    life: i32,
    spawn_layer: i32,
    dead: bool = false,
    digging: bool = false,

    fn create(layer: i32, life: i32, spawn_layer: i32) EntityFX {
        const p = gpa.create(Particle) catch @panic("OOM");
        p.* = .{ .id = ids, .layer = layer, .life = life, .spawn_layer = spawn_layer };
        ids += 1;
        return .{ .ptr = p, .vtable = &vtable };
    }

    const vtable: EntityFX.VTable = .{
        .getFXLayer = getFXLayer,
        .onUpdate = onUpdate,
        .isDead = isDead,
        .renderParticle = renderParticle,
        .destroy = destroy,
    };

    fn of(ptr: *anyopaque) *Particle {
        return @ptrCast(@alignCast(ptr));
    }

    fn getFXLayer(ptr: *anyopaque) i32 {
        return of(ptr).layer;
    }

    fn onUpdate(ptr: *anyopaque) void {
        const p = of(ptr);
        print("u{d};", .{p.id});
        if (p.digging) return;
        if (p.spawn_layer >= 0) effects.addEffect(create(p.spawn_layer, 2, -1));
        p.life -= 1;
        if (p.life <= 0) p.dead = true;
    }

    fn isDead(ptr: *anyopaque) bool {
        return of(ptr).dead;
    }

    fn renderParticle(ptr: *anyopaque, _: *mc.Tessellator, a: f32, b: f32, c: f32, e: f32, g: f32, h: f32) void {
        print("r{d} {x} {x} {x} {x} {x} {x};", .{ of(ptr).id, f(a), f(b), f(c), f(e), f(g), f(h) });
    }

    fn destroy(ptr: *anyopaque) void {
        gpa.destroy(of(ptr));
    }
};

fn newDiggingFX(a: EffectRenderer.DiggingFX) EntityFX {
    const fx = Particle.create(1, 0, -1);
    Particle.of(fx.ptr).digging = true;
    print("d{x} {x} {x} {x} {x} {x} {d} {d} {d};", .{ d(a.x), d(a.y), d(a.z), d(a.motion_x), d(a.motion_y), d(a.motion_z), a.block.block_id, a.side, a.meta });
    print("c{d} {d} {d};", .{ a.block_x, a.block_y, a.block_z });
    if (a.motion_scale) |v| print("m{x};", .{f(v)});
    if (a.size_scale) |v| print("s{x};", .{f(v)});
    return fx;
}

fn getTexture(_: *mc.RenderEngine, name: []const u8) i32 {
    print("t{s};", .{name});
    return @intCast(name.len);
}

fn sink(call: mc.RenderEngine.GL11.Call) void {
    switch (call) {
        .bind_texture => |b| print("b{d} {d};", .{ b.target, b.texture }),
        else => unreachable,
    }
}

fn getBlockId(_: *anyopaque, _: i32, _: i32, _: i32) i32 {
    print("i;", .{});
    return block_id;
}

fn getBlockMetadata(_: *anyopaque, _: i32, _: i32, _: i32) i32 {
    print("e;", .{});
    return block_meta;
}

fn check(r: *const fixture.Record) !void {
    try r.expectHashBytes(0, log.items);
    try std.testing.expectEqualStrings(r.rets[1]["s:".len..], effects.getStatistics());
    log.clearRetainingCapacity();
}

test "particles are kept, updated, drawn and made as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    defer log.deinit(gpa);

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
    var world: mc.World = .{ .rand = .init(0) };
    world.hooks = .{ .ptr = &world, .vtable = &vtable };

    const engine_hooks: mc.RenderEngine.Hooks = .{ .getTexture = getTexture };
    var engine: mc.RenderEngine = .{ .hooks = &engine_hooks };

    mc.RenderEngine.GL11.sink = sink;
    defer mc.RenderEngine.GL11.sink = null;
    EffectRenderer.new_digging_fx = newDiggingFX;
    defer EffectRenderer.new_digging_fx = null;

    effects = .init(gpa, &world, &engine);
    defer effects.deinit();

    var viewer: mc.Entity = .{};

    var it = fixture.iter(@embedFile("fixtures/EffectRenderer.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("seed")) {
            effects.rand = .init(r.arg(i64, 0));
        } else if (r.is("addEffect")) {
            effects.addEffect(Particle.create(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2)));
            try check(r);
        } else if (r.is("updateEffects")) {
            effects.updateEffects();
            try check(r);
        } else if (r.is("renderParticles")) {
            viewer.rotation_yaw = r.arg(f32, 0);
            viewer.rotation_pitch = r.arg(f32, 1);
            viewer.last_tick_pos_x = r.arg(f64, 2);
            viewer.last_tick_pos_y = r.arg(f64, 3);
            viewer.last_tick_pos_z = r.arg(f64, 4);
            viewer.pos_x = r.arg(f64, 5);
            viewer.pos_y = r.arg(f64, 6);
            viewer.pos_z = r.arg(f64, 7);
            effects.renderParticles(&viewer, r.arg(f32, 8));
            try r.expectHashBytes(0, log.items);
            log.clearRetainingCapacity();
            try r.expect(f64, 1, EntityFX.interp_pos_x);
            try r.expect(f64, 2, EntityFX.interp_pos_y);
            try r.expect(f64, 3, EntityFX.interp_pos_z);
        } else if (r.is("func_1187_b")) {
            effects.func_1187_b(&viewer, r.arg(f32, 0));
            try check(r);
        } else if (r.is("clearEffects")) {
            effects.clearEffects(if (r.arg(bool, 0)) &world else null);
            try std.testing.expectEqual(r.arg(bool, 0), effects.world_obj != null);
            try check(r);
        } else if (r.is("bounds")) {
            Block.blocksList[@intCast(r.arg(i32, 0))].?.setBlockBounds(r.arg(f32, 1), r.arg(f32, 2), r.arg(f32, 3), r.arg(f32, 4), r.arg(f32, 5), r.arg(f32, 6));
        } else if (r.is("addBlockHitEffects")) {
            block_id = r.arg(i32, 4);
            block_meta = r.arg(i32, 5);
            effects.addBlockHitEffects(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3));
            try check(r);
        } else if (r.is("addBlockDestroyEffects")) {
            effects.addBlockDestroyEffects(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4));
            try check(r);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
