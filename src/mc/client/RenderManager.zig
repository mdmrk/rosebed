const std = @import("std");

const java = @import("java");

const oop = java.oop;

const Blocks = @import("../block/Blocks.zig");
const Item = @import("../item/Item.zig");
const Items = @import("../item/Items.zig");
const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const FontRenderer = @import("FontRenderer.zig");
const GameSettings = @import("GameSettings.zig");
const ItemRenderer = @import("ItemRenderer.zig");
const Render = @import("Render.zig");
const RenderArrow = @import("RenderArrow.zig");
const RenderBoat = @import("RenderBoat.zig");
const RenderEngine = @import("RenderEngine.zig");
const RenderEntity = @import("RenderEntity.zig");
const RenderFallingSand = @import("RenderFallingSand.zig");
const RenderFireball = @import("RenderFireball.zig");
const RenderFish = @import("RenderFish.zig");
const RenderLightningBolt = @import("RenderLightningBolt.zig");
const RenderMinecart = @import("RenderMinecart.zig");
const RenderPainting = @import("RenderPainting.zig");
const RenderSnowball = @import("RenderSnowball.zig");
const RenderTNTPrimed = @import("RenderTNTPrimed.zig");
const RenderLiving = @import("RenderLiving.zig");
const RenderItem = @import("RenderItem.zig");
const ModelBase = @import("ModelBase.zig");
const ModelBiped = @import("ModelBiped.zig");
const ModelChicken = @import("ModelChicken.zig");
const ModelCow = @import("ModelCow.zig");
const ModelPig = @import("ModelPig.zig");
const ModelSheep1 = @import("ModelSheep1.zig");
const ModelSheep2 = @import("ModelSheep2.zig");
const ModelSkeleton = @import("ModelSkeleton.zig");
const ModelSlime = @import("ModelSlime.zig");
const ModelSquid = @import("ModelSquid.zig");
const ModelWolf = @import("ModelWolf.zig");
const ModelZombie = @import("ModelZombie.zig");
const RenderBiped = @import("RenderBiped.zig");
const RenderChicken = @import("RenderChicken.zig");
const RenderCow = @import("RenderCow.zig");
const RenderCreeper = @import("RenderCreeper.zig");
const RenderGhast = @import("RenderGhast.zig");
const RenderGiantZombie = @import("RenderGiantZombie.zig");
const RenderPig = @import("RenderPig.zig");
const RenderPlayer = @import("RenderPlayer.zig");
const RenderSheep = @import("RenderSheep.zig");
const RenderSlime = @import("RenderSlime.zig");
const RenderSpider = @import("RenderSpider.zig");
const RenderSquid = @import("RenderSquid.zig");
const RenderWolf = @import("RenderWolf.zig");

const RenderManager = @This();

// Lets the RenderGlobal test record its calls instead of drawing.
pub const ManagerCall = union(enum) {
    func_852_a: ?*World,
    cache_active_render_info: struct { world: ?*World, engine: *RenderEngine, font: *FontRenderer, viewer: *EntityLiving, settings: *const GameSettings, partial: f32 },
    render_entity: struct { entity: *Entity, partial: f32 },
    render_entity_with_pos_yaw: struct { entity: *Entity, x: f64, y: f64, z: f64, yaw: f32, partial: f32 },
};
pub var sink: ?*const fn (ManagerCall) void = null;

pub var instance: RenderManager = .{};
pub var render_pos_x: f64 = 0;
pub var render_pos_y: f64 = 0;
pub var render_pos_z: f64 = 0;

// Owns the renderers and their models.
arena: ?std.heap.ArenaAllocator = null,
entity_render_map: std.EnumArray(Entity.Kind, ?*Render) = .initFill(null),
font_renderer: ?*FontRenderer = null,
render_engine: *RenderEngine = undefined,
item_renderer: ?*ItemRenderer = null,
world_obj: ?*World = null,
living_player: ?*EntityLiving = null,
player_view_y: f32 = 0,
player_view_x: f32 = 0,
options: *const GameSettings = undefined,
field_1222_l: f64 = 0,
field_1221_m: f64 = 0,
field_1220_n: f64 = 0,

/// java: RenderManager.<clinit>()V
pub fn clinit(gpa: std.mem.Allocator) void {
    if (instance.arena == null) instance.init(gpa);
}

fn create(self: *RenderManager, renderer: anytype) *Render {
    const stored = self.arena.?.allocator().create(@TypeOf(renderer)) catch @panic("OOM");
    stored.* = renderer;
    return oop.cast(Render, stored);
}

fn store(a: std.mem.Allocator, value: anytype) *@TypeOf(value) {
    const stored = a.create(@TypeOf(value)) catch @panic("OOM");
    stored.* = value;
    return stored;
}

fn model(a: std.mem.Allocator, value: anytype) *ModelBase {
    return oop.cast(ModelBase, store(a, value));
}

fn itemIcon(id: i32) i32 {
    return oop.virtual(Item, "getIconFromDamage", Item.itemsList[@intCast(id)].?, .{0});
}

/// java: RenderManager.<init>()V
pub fn init(self: *RenderManager, gpa: std.mem.Allocator) void {
    self.arena = .init(gpa);
    const a = self.arena.?.allocator();
    const map = &self.entity_render_map;
    map.set(.spider, self.create(RenderSpider.init(a)));
    map.set(.pig, self.create(RenderPig.init(model(a, ModelPig.init(a)), model(a, ModelPig.initExpanded(a, 0.5)), 0.7)));
    map.set(.sheep, self.create(RenderSheep.init(model(a, ModelSheep2.init(a)), model(a, ModelSheep1.init(a)), 0.7)));
    map.set(.cow, self.create(RenderCow.init(model(a, ModelCow.init(a)), 0.7)));
    map.set(.wolf, self.create(RenderWolf.init(model(a, ModelWolf.init(a)), 0.5)));
    map.set(.chicken, self.create(RenderChicken.init(model(a, ModelChicken.init(a)), 0.3)));
    map.set(.creeper, self.create(RenderCreeper.init(a)));
    map.set(.skeleton, self.create(RenderBiped.init(oop.cast(ModelBiped, store(a, ModelSkeleton.init(a))), 0.5)));
    map.set(.zombie, self.create(RenderBiped.init(oop.cast(ModelBiped, store(a, ModelZombie.init(a))), 0.5)));
    map.set(.slime, self.create(RenderSlime.init(model(a, ModelSlime.init(a, 16)), model(a, ModelSlime.init(a, 0)), 0.25)));
    map.set(.player, self.create(RenderPlayer.init(a)));
    map.set(.giant_zombie, self.create(RenderGiantZombie.init(model(a, ModelZombie.init(a)), 0.5, 6.0)));
    map.set(.ghast, self.create(RenderGhast.init(a)));
    map.set(.squid, self.create(RenderSquid.init(model(a, ModelSquid.init(a)), 0.7)));
    map.set(.living, self.create(RenderLiving.init(model(a, ModelBiped.init(a)), 0.5)));
    map.set(.plain, self.create(RenderEntity.init()));
    map.set(.painting, self.create(RenderPainting.init()));
    map.set(.arrow, self.create(RenderArrow.init()));
    map.set(.snowball, self.create(RenderSnowball.init(itemIcon(Items.id.snowball))));
    map.set(.egg, self.create(RenderSnowball.init(itemIcon(Items.id.egg))));
    map.set(.fireball, self.create(RenderFireball.init()));
    map.set(.item, self.create(RenderItem.init()));
    map.set(.tnt_primed, self.create(RenderTNTPrimed.init()));
    map.set(.falling_sand, self.create(RenderFallingSand.init()));
    map.set(.minecart, self.create(RenderMinecart.init(a)));
    map.set(.boat, self.create(RenderBoat.init(a)));
    map.set(.fish, self.create(RenderFish.init()));
    map.set(.lightning_bolt, self.create(RenderLightningBolt.init()));

    var var1 = map.iterator();
    while (var1.next()) |entry| {
        if (entry.value.*) |var2| var2.setRenderManager(self);
    }
}

pub fn deinit(self: *RenderManager) void {
    if (self.arena) |*arena| arena.deinit();
    self.* = .{};
}

// The nearest superclass that has a kind; the ones without have no renderer of their own.
fn superKind(comptime T: type) Entity.Kind {
    @setEvalBranchQuota(10_000);
    const B = T.Base;
    if (B == Entity) return .plain;
    for (std.enums.values(Entity.Kind)) |k| {
        if (k.Type() == B) return k;
    }
    return superKind(B);
}

/// java: RenderManager.getEntityClassRenderObject(Ljava/lang/Class;)LRender;
pub fn getEntityClassRenderObject(self: *RenderManager, var1: Entity.Kind) ?*Render {
    var var2 = self.entity_render_map.get(var1);
    if (var2 == null and var1 != .plain) {
        const above: Entity.Kind = switch (var1) {
            .plain => unreachable,
            inline else => |k| comptime superKind(k.Type()),
        };
        var2 = self.getEntityClassRenderObject(above);
        self.entity_render_map.set(var1, var2);
    }

    return var2;
}

/// java: RenderManager.getEntityRenderObject(LEntity;)LRender;
pub fn getEntityRenderObject(self: *RenderManager, var1: *Entity) ?*Render {
    return self.getEntityClassRenderObject(var1.kind);
}

/// java: RenderManager.cacheActiveRenderInfo(LWorld;LRenderEngine;LFontRenderer;LEntityLiving;LGameSettings;F)V
pub fn cacheActiveRenderInfo(self: *RenderManager, var1: ?*World, var2: *RenderEngine, var3: ?*FontRenderer, var4: *EntityLiving, var5: *const GameSettings, var6: f32) void {
    self.world_obj = var1;
    self.render_engine = var2;
    self.options = var5;
    self.living_player = var4;
    self.font_renderer = var3;
    const e = &var4.base;
    if (oop.virtual(EntityLiving, "isPlayerSleeping", var4, .{})) {
        const var7 = var1.?.getBlockId(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y), MathHelper.floorDouble(e.pos_z));
        if (var7 == Blocks.id.blockBed) {
            const var8 = var1.?.getBlockMetadata(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y), MathHelper.floorDouble(e.pos_z));
            const var9 = var8 & 3;
            self.player_view_y = @floatFromInt(var9 *% 90 +% 180);
            self.player_view_x = 0.0;
        }
    } else {
        self.player_view_y = e.prev_rotation_yaw + (e.rotation_yaw - e.prev_rotation_yaw) * var6;
        self.player_view_x = e.prev_rotation_pitch + (e.rotation_pitch - e.prev_rotation_pitch) * var6;
    }

    self.field_1222_l = e.last_tick_pos_x + (e.pos_x - e.last_tick_pos_x) * @as(f64, var6);
    self.field_1221_m = e.last_tick_pos_y + (e.pos_y - e.last_tick_pos_y) * @as(f64, var6);
    self.field_1220_n = e.last_tick_pos_z + (e.pos_z - e.last_tick_pos_z) * @as(f64, var6);
}

/// java: RenderManager.renderEntity(LEntity;F)V
pub fn renderEntity(self: *RenderManager, var1: *Entity, var2: f32) void {
    const var3 = var1.last_tick_pos_x + (var1.pos_x - var1.last_tick_pos_x) * @as(f64, var2);
    const var5 = var1.last_tick_pos_y + (var1.pos_y - var1.last_tick_pos_y) * @as(f64, var2);
    const var7 = var1.last_tick_pos_z + (var1.pos_z - var1.last_tick_pos_z) * @as(f64, var2);
    const var9 = var1.prev_rotation_yaw + (var1.rotation_yaw - var1.prev_rotation_yaw) * var2;
    const var10 = oop.virtual(Entity, "getEntityBrightness", var1, .{var2});
    Render.GL11.glColor3f(var10, var10, var10);
    self.renderEntityWithPosYaw(var1, var3 - render_pos_x, var5 - render_pos_y, var7 - render_pos_z, var9, var2);
}

/// java: RenderManager.renderEntityWithPosYaw(LEntity;DDDFF)V
pub fn renderEntityWithPosYaw(self: *RenderManager, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    if (sink) |f| return f(.{ .render_entity_with_pos_yaw = .{ .entity = var1, .x = var2, .y = var4, .z = var6, .yaw = var8, .partial = var9 } });
    if (self.getEntityRenderObject(var1)) |var10| {
        oop.virtual(Render, "doRender", var10, .{ var1, var2, var4, var6, var8, var9 });
        var10.doRenderShadowAndFire(var1, var2, var4, var6, var8, var9);
    }
}

/// java: RenderManager.func_852_a(LWorld;)V
pub fn func_852_a(self: *RenderManager, var1: ?*World) void {
    self.world_obj = var1;
}

/// java: RenderManager.func_851_a(DDD)D
pub fn func_851_a(self: *const RenderManager, x: f64, y: f64, z: f64) f64 {
    const dx = x - self.field_1222_l;
    const dy = y - self.field_1221_m;
    const dz = z - self.field_1220_n;
    return dx * dx + dy * dy + dz * dz;
}

/// java: RenderManager.getFontRenderer()LFontRenderer;
pub fn getFontRenderer(self: *const RenderManager) ?*FontRenderer {
    return self.font_renderer;
}
