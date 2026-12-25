const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Block = mc.Block;
const Item = mc.Item;
const ItemStack = mc.ItemStack;
const Entity = mc.Entity;
const EntityLiving = mc.EntityLiving;
const Render = mc.Render;
const RenderManager = mc.RenderManager;
const RenderLiving = mc.RenderLiving;
const RenderPlayer = mc.RenderPlayer;
const ItemRenderer = mc.ItemRenderer;
const ModelBase = mc.ModelBase;
const ModelRenderer = mc.ModelRenderer;
const Tessellator = mc.Tessellator;

const gpa = std.testing.allocator;

var log: std.ArrayList(u8) = .empty;
var light: f32 = 0;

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
        .matrix_mode => |v| print("X{d};", .{v}),
        .load_identity => print("I;", .{}),
        .shade_model => unreachable,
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

fn renderItem(_: *EntityLiving, stack: *ItemStack) void {
    print("I{d} {d};", .{ stack.item_id, stack.item_damage });
}

// Gives every model part the display list name the generator gave it.
fn walk(p: anytype) void {
    const T = @TypeOf(p.*);
    if (T == ModelRenderer) {
        p.compiled = true;
        p.display_list = p.texture_offset_x * 256 + p.texture_offset_y + @as(i32, if (p.mirror) 100000 else 0);
    } else switch (@typeInfo(T)) {
        .@"struct" => inline for (@typeInfo(T).@"struct".field_names) |name| walk(&@field(p, name)),
        .array => for (p) |*x| walk(x),
        .optional => if (p.*) |*x| walk(x),
        else => {},
    }
}

fn number(model: *ModelBase) void {
    switch (model.kind) {
        inline else => |k| walk(oop.cast(k.Type(), model)),
    }
}

fn numberRender(render: *Render) void {
    const living = oop.cast(RenderLiving, render);
    number(living.main_model);
    if (living.render_pass_model) |m| number(m);
    switch (render.kind) {
        .render_creeper => number(oop.cast(ModelBase, oop.cast(mc.RenderCreeper, render).field_27008_a)),
        .render_slime => number(oop.cast(mc.RenderSlime, render).scale_amount),
        .render_player => {
            const player = oop.cast(RenderPlayer, render);
            number(oop.cast(ModelBase, player.model_armor_chestplate));
            number(oop.cast(ModelBase, player.model_armor));
        },
        else => {},
    }
}

// The entity classes in the order the fixtures number them.
const Entities = struct {
    spider: mc.EntitySpider = .{},
    pig: mc.EntityPig = .{},
    sheep: mc.EntitySheep = .{},
    cow: mc.EntityCow = .{},
    wolf: mc.EntityWolf = .{},
    chicken: mc.EntityChicken = .{},
    creeper: mc.EntityCreeper = .{},
    skeleton: mc.EntitySkeleton = .{},
    zombie: mc.EntityZombie = .{},
    slime: mc.EntitySlime = .{},
    other: mc.EntityOtherPlayerMP = .{},
    giant: mc.EntityGiantZombie = .{},
    ghast: mc.EntityGhast = .{},
    squid: mc.EntitySquid = .{},
    pig_zombie: mc.EntityPigZombie = .{},
    holder: mc.EntityZombie = .{},
    player_sp: mc.EntityPlayerSP = .{},

    fn all(self: *Entities) [kinds.len]*Entity {
        return .{
            oop.cast(Entity, &self.spider),  oop.cast(Entity, &self.pig),       oop.cast(Entity, &self.sheep),
            oop.cast(Entity, &self.cow),     oop.cast(Entity, &self.wolf),      oop.cast(Entity, &self.chicken),
            oop.cast(Entity, &self.creeper), oop.cast(Entity, &self.skeleton),  oop.cast(Entity, &self.zombie),
            oop.cast(Entity, &self.slime),   oop.cast(Entity, &self.other),     oop.cast(Entity, &self.giant),
            oop.cast(Entity, &self.ghast),   oop.cast(Entity, &self.squid),     oop.cast(Entity, &self.pig_zombie),
            oop.cast(Entity, &self.holder),  oop.cast(Entity, &self.player_sp),
        };
    }
};

const kinds = [_]Entity.Kind{ .spider, .pig, .sheep, .cow, .wolf, .chicken, .creeper, .skeleton, .zombie, .slime, .other_player_mp, .giant_zombie, .ghast, .squid, .pig_zombie, .zombie, .player_sp };

test "the mob and player renderers of b1.7.3 issue the same calls" {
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
    var egg: mc.ItemEgg = undefined;
    egg.init(88);
    var stick: Item = undefined;
    stick.init(.plain, 280 - 256);
    _ = stick.setFull3D();
    var bow: Item = undefined;
    bow.init(.plain, 261 - 256);
    var sword: Item = undefined;
    sword.init(.plain, 267 - 256);
    _ = sword.setFull3D();
    var gold_sword: Item = undefined;
    gold_sword.init(.plain, 283 - 256);
    _ = gold_sword.setFull3D();
    var rod: mc.ItemFishingRod = undefined;
    rod.init(346 - 256);
    var armor: [8]mc.ItemArmor = undefined;
    for (&armor, 0..) |*item, i| {
        const kind: i32 = @intCast(i % 4);
        const diamond = i >= 4;
        item.init(@as(i32, if (diamond) 310 else 298) + kind - 256, if (diamond) 3 else 0, if (diamond) 3 else 0, kind);
    }
    var block_items: [3]mc.ItemBlock = undefined;
    for (&block_items, [_]i32{ 4, 50, 86 }) |*item, id| item.init(id - 256);

    var vtable: mc.World.Hooks.VTable = undefined;
    vtable.getLightBrightness = getLightBrightness;
    vtable.checkChunksExist = checkChunksExist;
    var world: mc.World = .{ .rand = .init(0) };
    world.hooks = .{ .ptr = &world, .vtable = &vtable };

    const engine_hooks: mc.RenderEngine.Hooks = .{ .getTexture = getTexture, .bindTexture = bindTexture };
    var engine: mc.RenderEngine = .{ .hooks = &engine_hooks };
    var images = [_]mc.RenderEngine.ThreadDownloadImageData{ .{ .texture_name = 901 }, .{ .texture_name = 902 } };
    _ = try engine.url_to_image_data_map.put(gpa, "skin://yes", &images[0]);
    _ = try engine.url_to_image_data_map.put(gpa, "cloak://yes", &images[1]);
    defer engine.url_to_image_data_map.deinit(gpa);
    var font: mc.FontRenderer = .{ .measure = measure, .draw = drawText };
    var options: mc.GameSettings = .initEmpty();
    var item_renderer: ItemRenderer = .{};

    Render.GL11.sink = glSink;
    Tessellator.GL11.sink = drawSink;
    ModelRenderer.GL11.sink = modelSink;
    ItemRenderer.render_item_hook = renderItem;
    defer {
        Render.GL11.sink = null;
        Tessellator.GL11.sink = null;
        ModelRenderer.GL11.sink = null;
        ItemRenderer.render_item_hook = null;
    }

    var manager: RenderManager = .{};
    manager.init(gpa);
    defer manager.deinit();
    manager.render_engine = &engine;
    manager.options = &options;
    manager.world_obj = &world;
    manager.font_renderer = &font;
    manager.item_renderer = &item_renderer;

    var renders: [kinds.len]*Render = undefined;
    for (&renders, kinds) |*render, kind| {
        render.* = manager.getEntityClassRenderObject(kind).?;
        numberRender(render.*);
    }

    var entities: Entities = .{};
    const all = entities.all();
    for (all, kinds) |e, kind| e.init(kind, &world);
    defer for (all) |e| e.deinit();
    var other: mc.EntityOtherPlayerMP = .{};
    var mount: Entity = .{};
    var fish: mc.EntityFish = undefined;
    var input: mc.MovementInput = .{};
    var stacks: [5]ItemStack = undefined;
    var held: ItemStack = undefined;
    var cloak = "cloak://yes".*;
    var current: usize = 0;

    var it = fixture.iter(@embedFile("fixtures/RenderPlayer.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("entity")) {
            current = @intCast(r.arg(i32, 0));
            const e = all[current];
            e.pos_x = r.arg(f64, 1);
            e.pos_y = r.arg(f64, 2);
            e.pos_z = r.arg(f64, 3);
            e.rotation_yaw = r.arg(f32, 4);
            e.prev_rotation_yaw = r.arg(f32, 5);
            e.rotation_pitch = r.arg(f32, 6);
            e.prev_rotation_pitch = r.arg(f32, 7);
            e.ticks_existed = r.arg(i32, 8);
            e.y_offset = r.arg(f32, 9);
            light = r.arg(f32, 10);
            e.riding_entity = if (r.arg(bool, 11)) &mount else null;
            try e.data_watcher.updateObject(e.gpa, 0, .{ .byte = if (r.arg(bool, 12)) 2 else 0 });
            input.sneak = r.arg(bool, 12);
        } else if (r.is("living")) {
            const living = oop.cast(EntityLiving, all[current]);
            living.render_yaw_offset = r.arg(f32, 0);
            living.prev_render_yaw_offset = r.arg(f32, 1);
            living.swing_progress = r.arg(f32, 2);
            living.prev_swing_progress = r.arg(f32, 3);
            living.death_time = r.arg(i32, 4);
            living.hurt_time = r.arg(i32, 5);
            living.field_705_q = r.arg(f32, 6);
            living.field_704_r = r.arg(f32, 7);
            living.field_703_s = r.arg(f32, 8);
            living.health = r.arg(i32, 9);
            living.texture = "/mob/t.png";
        } else if (r.is("extra")) {
            const e = all[current];
            const a = r.arg(i32, 0);
            const b = r.arg(i32, 1);
            const c = r.arg(i32, 2);
            var v: [6]f32 = undefined;
            for (&v, 3..) |*x, i| x.* = r.arg(f32, i);
            const watcher = &e.data_watcher;
            switch (kinds[current]) {
                .pig, .sheep, .slime => try watcher.updateObject(e.gpa, 16, .{ .byte = @intCast(a) }),
                .wolf => {
                    try watcher.updateObject(e.gpa, 16, .{ .byte = @intCast(a) });
                    try watcher.updateObject(e.gpa, 18, .{ .int = b });
                    const wolf = &entities.wolf;
                    wolf.time_wolf_is_shaking = v[0];
                    wolf.prev_time_wolf_is_shaking = v[1];
                    wolf.field_25048_b = v[2];
                    wolf.field_25054_c = v[3];
                    wolf.is_wolf_shaking = c != 0;
                },
                .chicken => {
                    entities.chicken.field_756_e = v[0];
                    entities.chicken.field_752_b = v[1];
                    entities.chicken.field_757_d = v[2];
                    entities.chicken.dest_pos = v[3];
                },
                .creeper => {
                    try watcher.updateObject(e.gpa, 17, .{ .byte = @intCast(c) });
                    entities.creeper.time_since_ignited = a;
                    entities.creeper.last_active_time = b;
                },
                .squid => {
                    entities.squid.field_21089_a = v[0];
                    entities.squid.field_21088_b = v[1];
                    entities.squid.field_21087_c = v[2];
                    entities.squid.field_21086_f = v[3];
                    entities.squid.field_21083_i = v[4];
                    entities.squid.field_21082_j = v[5];
                },
                .ghast => {
                    entities.ghast.prev_attack_counter = a;
                    entities.ghast.attack_counter = b;
                },
                else => {},
            }
            if (kinds[current] == .slime) {
                entities.slime.field_768_a = v[0];
                entities.slime.field_767_b = v[1];
            }
            if (current == 15) {
                held = .init(a, 1, 0);
                entities.holder.base.base.base.held_item_hook = if (a != 0) &held else null;
            }
        } else if (r.is("player")) {
            const player = oop.cast(mc.EntityPlayer, all[current]);
            const living = &player.base;
            player.inventory.main_inventory[0] = null;
            const id = r.arg(i32, 0);
            if (id != 0) {
                stacks[0] = .init(id, 1, 0);
                player.inventory.main_inventory[0] = &stacks[0];
            }
            for (0..4) |i| {
                const piece = r.arg(i32, 1 + i);
                player.inventory.armor_inventory[i] = null;
                if (piece != 0) {
                    stacks[1 + i] = .init(piece, 1, 0);
                    player.inventory.armor_inventory[i] = &stacks[1 + i];
                }
            }
            player.username = if (r.arg(bool, 5)) "deadmau5" else "Alex";
            living.base.skin_url = if (r.arg(bool, 6)) "skin://yes" else null;
            player.player_cloak_url = if (r.arg(bool, 7)) &cloak else null;
            player.sleeping = r.arg(bool, 8);
            player.fish_entity = if (r.arg(bool, 9)) &fish else null;
            player.field_22063_x = r.arg(f32, 10);
            player.field_22062_y = r.arg(f32, 11);
            player.field_22061_z = r.arg(f32, 12);
            entities.player_sp.movement_input = &input;
        } else if (r.is("cape")) {
            const player = oop.cast(mc.EntityPlayer, all[current]);
            const e = all[current];
            player.field_20066_r = r.arg(f64, 0);
            player.field_20063_u = r.arg(f64, 1);
            e.prev_pos_x = r.arg(f64, 2);
            player.field_20065_s = r.arg(f64, 3);
            player.field_20062_v = r.arg(f64, 4);
            e.prev_pos_y = r.arg(f64, 5);
            player.field_20064_t = r.arg(f64, 6);
            player.field_20061_w = r.arg(f64, 7);
            e.prev_pos_z = r.arg(f64, 8);
            player.field_775_e = r.arg(f32, 9);
            player.field_774_f = r.arg(f32, 10);
            e.distance_walked_modified = r.arg(f32, 11);
            e.prev_distance_walked_modified = r.arg(f32, 12);
        } else if (r.is("view")) {
            other.base.base.base.pos_x = r.arg(f64, 1);
            other.base.base.base.pos_y = r.arg(f64, 2);
            other.base.base.base.pos_z = r.arg(f64, 3);
            manager.living_player = if (r.arg(bool, 0)) oop.cast(EntityLiving, all[current]) else oop.cast(EntityLiving, &other);
            manager.player_view_y = r.arg(f32, 4);
            manager.player_view_x = r.arg(f32, 5);
        } else if (r.is("render")) {
            const x = r.arg(f64, 1);
            const y = r.arg(f64, 2);
            const z = r.arg(f64, 3);
            const yaw = r.arg(f32, 4);
            const partial = r.arg(f32, 5);
            log.clearRetainingCapacity();
            if (r.arg(i32, 0) == 0) {
                oop.virtual(Render, "doRender", renders[current], .{ all[current], x, y, z, yaw, partial });
            } else {
                oop.virtual(RenderLiving, "doRenderLiving", oop.cast(RenderLiving, renders[current]), .{ oop.cast(EntityLiving, all[current]), x, y, z, yaw, partial });
            }
            try r.expectHashBytes(0, log.items);
            log.clearRetainingCapacity();
        } else if (r.is("drawFirstPersonHand")) {
            log.clearRetainingCapacity();
            oop.cast(RenderPlayer, renders[10]).drawFirstPersonHand();
            try r.expectHashBytes(0, log.items);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
