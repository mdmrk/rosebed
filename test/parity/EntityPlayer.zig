const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Entity = mc.Entity;
const Living = mc.EntityLiving;
const Player = mc.EntityPlayer;
const World = mc.World;
const Item = mc.Item;
const ItemStack = mc.ItemStack;
const Block = mc.Block;
const Blocks = mc.Blocks;

fn noise(x: i32, y: i32, z: i32, salt: i32) i32 {
    var h: i32 = (x *% 73428767) ^ (y *% 9122713) ^ (z *% 42317861) ^ (salt *% 1234577);
    h ^= java.int.iushr(h, 13);
    h *%= 0x5bd1e995;
    h ^= java.int.iushr(h, 15);
    return h;
}

fn bits(v: f64) u64 {
    return @bitCast(v);
}

fn bits32(v: f32) u32 {
    return @bitCast(v);
}

fn float(v: i32) f32 {
    return @floatFromInt(v);
}

var log: std.Io.Writer.Allocating = undefined;

fn print(comptime format: []const u8, args: anytype) void {
    log.writer.print(format, args) catch @panic("OOM");
}

fn onStat(_: *Player, stat: ?*mc.StatBase, count: i32) void {
    print("s {d} {d};", .{ if (stat) |s| s.stat_id else -1, count });
}

const Scene = struct {
    world: World,
    info: mc.WorldInfo,
    provider: mc.WorldProvider,
    salt: i32,
    density: i32,
    sx: i32,
    sz: i32,
    bed: bool = false,
    bed_x: i32 = 0,
    bed_y: i32 = 0,
    bed_z: i32 = 0,
    bed_meta: i32 = 0,
    near: bool = false,
    listed: [1]*Entity = undefined,
    chunk: *mc.Chunk = undefined,
    bare: *mc.Chunk = undefined,
    player: Player = .{},
    zombie: *mc.EntityZombie = undefined,
    pig: *mc.EntityPig = undefined,
    arrow: *mc.EntityArrow = undefined,
    stray: *mc.EntityArrow = undefined,
    cart: *mc.EntityMinecart = undefined,
    boat: *mc.EntityBoat = undefined,
    wolves: [3]*mc.EntityWolf = undefined,

    fn from(p: *anyopaque) *Scene {
        return @ptrCast(@alignCast(p));
    }

    fn atBed(self: *Scene, x: i32, y: i32, z: i32) bool {
        return self.bed and x == self.bed_x and y == self.bed_y and z == self.bed_z;
    }

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const self = from(p);
        if (self.atBed(x, y, z)) return Blocks.id.blockBed;
        if (y < 0 or y >= 128) return 0;
        const h = noise(x, y, z, self.salt);
        if (y < 64) {
            const n = @mod(h, 16);
            return if (n < 10) 1 else if (n < 12) 2 else if (n < 15) 9 else 0;
        }
        const n = @mod(h, self.density);
        return if (n == 0) 1 else if (n == 1) 65 else 0;
    }
    fn getBlockMetadata(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const self = from(p);
        return if (self.atBed(x, y, z)) self.bed_meta else 0;
    }
    fn setBlockMetadataWithNotify(_: *anyopaque, x: i32, y: i32, z: i32, meta: i32) void {
        print("m {d} {d} {d} {d};", .{ x, y, z, meta });
    }
    fn checkChunksExist(_: *anyopaque, _: i32, _: i32, _: i32, _: i32, _: i32, _: i32) bool {
        return true;
    }
    fn canBlockBeRainedOn(_: *anyopaque, _: i32, _: i32, _: i32) bool {
        return false;
    }
    fn getLightBrightness(p: *anyopaque, x: i32, y: i32, z: i32) f32 {
        return float(java.int.iushr(noise(x, y, z, from(p).salt), 7) & 15) / 15.0;
    }
    fn spawnParticle(_: *anyopaque, name: []const u8, x: f64, y: f64, z: f64, dx: f64, dy: f64, dz: f64) void {
        print("p {s} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ name, bits(x), bits(y), bits(z), bits(dx), bits(dy), bits(dz) });
    }
    fn playSoundAtEntity(_: *anyopaque, _: *Entity, name: []const u8, volume: f32, pitch: f32) void {
        print("a {s} {x:0>8} {x:0>8};", .{ name, bits32(volume), bits32(pitch) });
    }
    fn getEntities(p: *anyopaque, skip: ?*Entity, _: *mc.AxisAlignedBB) []const *Entity {
        const self = from(p);
        const pig = oop.cast(Entity, self.pig);
        if (!self.near or skip == pig) return &.{};
        self.listed[0] = pig;
        return &self.listed;
    }
    fn joined(_: *anyopaque, e: *Entity) bool {
        const item = oop.cast(mc.EntityItem, e);
        print("j {d} {d} {d} {d} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ item.item.item_id, item.item.stack_size, item.item.getItemDamage(), item.delay_before_can_pickup, bits(e.pos_x), bits(e.pos_y), bits(e.pos_z), bits(e.motion_x), bits(e.motion_y), bits(e.motion_z) });
        return true;
    }

    fn chunkExists(_: *anyopaque, _: i32, _: i32) bool {
        return true;
    }
    fn provideChunk(p: *anyopaque, _: std.mem.Allocator, x: i32, z: i32) anyerror!*mc.Chunk {
        const self = from(p);
        const chunk = if (x == 0 and z == 0) self.chunk else self.bare;
        chunk.x_position = x;
        chunk.z_position = z;
        return chunk;
    }

    fn pick(self: *Scene, k: i32) ?*Entity {
        return switch (k) {
            1 => oop.cast(Entity, self.zombie),
            2 => oop.cast(Entity, self.arrow),
            3 => oop.cast(Entity, self.stray),
            4 => oop.cast(Entity, self.pig),
            5 => oop.cast(Entity, self.wolves[0]),
            6 => oop.cast(Entity, self.cart),
            7 => oop.cast(Entity, self.boat),
            else => null,
        };
    }

    fn state(self: *Scene, r: *const fixture.Record) !void {
        const p = &self.player;
        const living = &p.base;
        const e = &living.base;
        const b = e.bounding_box;
        const doubles = [_]f64{ e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z, b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z, p.field_20066_r, p.field_20065_s, p.field_20064_t, p.field_20063_u, p.field_20062_v, p.field_20061_w };
        try r.expectHashDoubles(0, &doubles);

        const floats = [_]f32{ e.rotation_yaw, e.rotation_pitch, e.y_offset, e.width, e.height, p.field_775_e, p.field_774_f, living.field_9328_r, living.swing_progress, e.fall_distance, p.field_22063_x, p.field_22061_z };
        var want_floats: [floats.len]f32 = undefined;
        const expected_floats = fixture.parseArray(f32, r.rets[1], &want_floats);
        for (floats, expected_floats) |actual, expected| try std.testing.expectEqual(bits32(expected), bits32(actual));

        var ints: [60]i32 = @splat(0);
        const bed = p.bed_chunk_coordinates orelse mc.ChunkCoordinates.zero;
        const spawn = p.player_spawn_coordinate orelse mc.ChunkCoordinates.zero;
        const start = p.start_minecart_riding_coordinate orelse mc.ChunkCoordinates.zero;
        const head = [_]i32{
            living.health,                                   living.hurt_time,                              living.entity_age,    p.score,                                                 @intFromBool(p.sleeping),
            p.sleep_timer,                                   @intFromBool(p.is_swinging),                   p.swing_progress_int, p.damage_remainder,                                      @intFromBool(e.on_ground),
            p.time_until_portal,                             @intFromBool(p.in_portal),                     living.death_time,    e.hearts_life,                                           e.air,
            e.fire,                                          @intFromBool(p.bed_chunk_coordinates != null), bed.x,                bed.y,                                                   bed.z,
            @intFromBool(p.player_spawn_coordinate != null), spawn.x,                                       spawn.y,              spawn.z,                                                 @intFromBool(p.start_minecart_riding_coordinate != null),
            start.x,                                         start.y,                                       start.z,              @intFromBool(p.crafting_inventory == p.inventory_slots), @intFromBool(self.world.all_players_sleeping),
            @intFromBool(e.is_dead),                         p.dimension,
        };
        @memcpy(ints[0..head.len], &head);
        var at: usize = head.len;
        for (0..5) |i| {
            const stack = if (i == 0) p.inventory.getCurrentItem() else p.inventory.armor_inventory[i - 1];
            if (stack) |s| ints[at..][0..3].* = .{ s.item_id, s.stack_size, s.getItemDamage() };
            at += 3;
        }
        ints[at] = oop.cast(Living, self.zombie).health;
        ints[at + 1] = oop.cast(Living, self.pig).health;
        at += 2;
        for (self.wolves) |wolf| {
            ints[at] = @intFromBool(wolf.isWolfSitting());
            ints[at + 1] = @intFromBool(oop.cast(mc.EntityCreature, wolf).getTarget() != null);
            at += 2;
        }
        var want_ints: [64]i32 = undefined;
        try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[2], &want_ints), &ints);

        try r.expectHashBytes(3, log.written());
        log.clearRetainingCapacity();
    }
};

const Op = struct {
    op: i32,
    a: i32,
    b: i32,
    c: i32,
    d: i32,
    x: f64,
    y: f64,
    z: f64,
};

fn setPosition(e: *Entity, x: f64, y: f64, z: f64) void {
    oop.virtual(Entity, "setPosition", e, .{ x, y, z });
}

fn tick(p: *Player) void {
    oop.virtual(Entity, "onUpdate", oop.cast(Entity, p), .{});
}

// Returns the extra value of the record; `nbt` receives the bytes of the save.
fn run(s: *Scene, o: Op, a_gpa: std.mem.Allocator, nbt: *std.Io.Writer.Allocating) !i32 {
    const p = &s.player;
    const living = &p.base;
    const e = &living.base;
    const w = &s.world;
    const a = o.a;
    const b = o.b;
    const c = o.c;
    const d = o.d;
    const x = o.x;
    const y = o.y;
    const z = o.z;
    var extra: i32 = 0;
    switch (o.op) {
        0 => {
            e.motion_x = x * 0.6;
            e.motion_y = y;
            e.motion_z = z * 0.6;
            e.rotation_yaw = float(a) * 45.0 + float(b);
            living.move_forward = float(c - 3) / 4.0;
            living.move_strafing = float(d - 3) / 4.0;
            living.is_jumping = a < 3;
            s.near = b < 3;
            w.difficulty_setting = @mod(c, 4);
            w.skylight_subtracted = if (d < 4) 0 else 11;
            e.ticks_existed = a * 5;
            if (b == 7) e.riding_entity = null;
            for (0..@intCast(@mod(a, 3) + 1)) |_| tick(p);
        },
        1 => {
            const mount = s.pick(if (b < 3) 6 else if (b < 5) 7 else 4).?;
            if (e.riding_entity != mount) e.mountEntity(mount);
            const far: f64 = if (c == 0) 40.0 else if (c == 1) 0.0 else 1.0;
            setPosition(mount, e.pos_x + x * far, e.pos_y + y * @as(f64, if (c == 1) 0.0 else 1.0), e.pos_z + z * far);
            oop.virtual(Entity, "updateRidden", e, .{});
            if (a == 0) e.mountEntity(null);
        },
        2 => oop.virtual(Entity, "fall", e, .{@as(f32, @floatCast(x * 12.0 + @as(f64, @floatFromInt(a))))}),
        3 => {
            w.difficulty_setting = @mod(b, 4);
            if (c < 4) e.hearts_life = 0;
            for (s.wolves) |wolf| {
                wolf.setWolfTamed((d & 1) == 0);
                wolf.setWolfOwner(if (d < 6) p.username else "steve");
                oop.cast(mc.EntityCreature, wolf).setTarget(null);
                wolf.setWolfSitting(d >= 4);
            }
            extra = @intFromBool(oop.virtual(Entity, "attackEntityFrom", e, .{ s.pick(a), (c - 1) * (d + 1) }));
        },
        4 => {
            const target = s.pick(if (a == 0) 4 else if (@mod(a, 2) == 0) 1 else 5).?;
            for (s.wolves) |wolf| {
                wolf.setWolfTamed(true);
                wolf.setWolfOwner(p.username);
                oop.cast(mc.EntityCreature, wolf).setTarget(null);
                wolf.setWolfSitting(d >= 4);
            }
            target.hearts_life = 0;
            if (b < 4) oop.cast(Living, target).health = 10;
            e.motion_y = y;
            if (c < 2) p.useCurrentItemOnEntity(target) else p.attackTargetEntityWithCurrentItem(target);
        },
        6 => {
            e.rotation_yaw = float(a) * 45.0 + float(b);
            e.rotation_pitch = float(c) * 22.5 - 90.0;
            if (d < 3) {
                oop.virtual(Player, "dropCurrentItem", p, .{});
            } else {
                const stack = try a_gpa.create(ItemStack);
                stack.* = .init(2276, a + 1, b);
                p.dropPlayerItemWithRandomChoice(stack, d < 6);
            }
        },
        7 => {
            s.bed = a < 6;
            s.bed_meta = b;
            s.bed_x = java.int.d2i(@floor(e.pos_x)) + @as(i32, if (c == 0) 5 else 0);
            s.bed_y = 65;
            s.bed_z = java.int.d2i(@floor(e.pos_z));
            s.provider.is_nether = d == 0;
            w.skylight_subtracted = if (d == 1) 0 else 11;
            if (a == 7) s.bed_y = 200;
            extra = @backingInt(oop.virtual(Player, "sleepInBedAt", p, .{ s.bed_x, s.bed_y, s.bed_z }));
        },
        8 => {
            if (p.bed_chunk_coordinates) |at| {
                s.bed_x = at.x;
                s.bed_y = at.y;
                s.bed_z = at.z;
            }
            s.bed = d < 5;
            s.bed_meta = c;
            oop.virtual(Player, "wakeUpPlayer", p, .{ a < 4, b < 4, c < 4 and p.bed_chunk_coordinates != null });
            extra = @intFromBool(p.isPlayerFullyAsleep());
        },
        9 => {
            const victim = if (b < 4) oop.cast(Entity, s.pig) else e;
            oop.virtual(Entity, "addToPlayerScore", e, .{ victim, a - 3 });
            const killed = if (c < 4) oop.cast(Living, s.zombie) else oop.cast(Living, s.pig);
            oop.virtual(Entity, "onKillEntity", e, .{killed});
            oop.virtual(Entity, "setInPortal", e, .{});
            if (d < 3) p.time_until_portal = 0;
            extra = p.getScore();
        },
        10 => {
            if (a < 4) oop.virtual(Player, "swingItem", p, .{});
            for (0..@intCast(b + 1)) |_| oop.virtual(Living, "updatePlayerActionState", living, .{});
        },
        11 => {
            oop.virtual(Living, "jump", living, .{});
            e.on_ground = a < 4;
            s.bed = false;
            const id = if (b < 2) Blocks.id.stone else if (b < 4) Blocks.id.dirt else if (b < 6) Blocks.id.blockClay else Blocks.id.web;
            const block = Block.blocksList[@intCast(id)].?;
            const strength: i32 = @bitCast(p.getCurrentPlayerStrVsBlock(block));
            extra = strength ^ @intFromBool(p.canHarvestBlock(block));
        },
        12 => {
            living.health = a + 1;
            living.death_time = 0;
            living.attacked_at_yaw = float(b) * 30.0;
            oop.virtual(Living, "onDeath", living, .{if (c < 4) s.pick(1) else null});
            extra = @intFromBool(oop.virtual(Living, "isMovementBlocked", living, .{}));
        },
        13 => {
            if (a == 0) _ = oop.virtual(Player, "sleepInBedAt", p, .{ java.int.d2i(@floor(e.pos_x)), 65, java.int.d2i(@floor(e.pos_z)) });
            p.dimension = b - 4;
            const tag = try mc.NBTTagCompound.init(a_gpa);
            oop.virtual(Entity, "writeEntityToNBT", e, .{tag});
            try mc.NBTBase.writeTag(&tag.base, &nbt.writer);
            p.dimension = 9;
            if (c < 4) p.setPlayerSpawnCoordinate(if (c < 2) null else .init(a, b, d));
            oop.virtual(Entity, "readEntityFromNBT", e, .{tag});
        },
        14 => oop.virtual(Entity, "preparePlayerToSpawn", e, .{}),
        15 => {
            living.health = 20 - a;
            oop.virtual(Living, "damageEntity", living, .{b * c - 4});
            extra = @intFromBool(oop.virtual(Entity, "isEntityInsideOpaqueBlock", e, .{}));
        },
        16 => oop.virtual(Living, "moveEntityWithHeading", living, .{ @as(f32, @floatCast(x)), @as(f32, @floatCast(z)) }),
        17 => {
            living.health = 20;
            living.death_time = 0;
            e.motion_x = x * 30.0;
            e.motion_z = z * 30.0;
            e.pos_x += x * 30.0;
            e.pos_y += y * 30.0;
            e.pos_z += z * 30.0;
            setPosition(e, e.pos_x, e.pos_y, e.pos_z);
            w.difficulty_setting = 2;
            tick(p);
            setPosition(e, @as(f64, @floatFromInt(s.sx)) + 0.5, 65.0 + 1.62, @as(f64, @floatFromInt(s.sz)) + 0.5);
        },
        // The give of op 5 comes with its own record.
        else => {},
    }
    return extra;
}

test "the player behaves like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var items: std.heap.ArenaAllocator = .init(gpa);
    defer items.deinit();
    log = .init(gpa);
    defer log.deinit();
    var nbt: std.Io.Writer.Allocating = .init(gpa);
    defer nbt.deinit();

    mc.Material.clinit();
    const saved_blocks = Block.blocksList;
    defer Block.blocksList = saved_blocks;
    Block.blocksList = @splat(null);
    Blocks.clinit();
    const saved_items = Item.itemsList;
    defer Item.itemsList = saved_items;
    Item.itemsList = @splat(null);
    mc.StatList.reset();
    defer mc.StatList.reset();
    mc.StatList.func_27360_a();
    const saved_math = java.Math.random_source;
    defer java.Math.random_source = saved_math;

    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = Scene.getBlockId;
    vtable.getBlockMetadata = Scene.getBlockMetadata;
    vtable.setBlockMetadataWithNotify = Scene.setBlockMetadataWithNotify;
    vtable.checkChunksExist = Scene.checkChunksExist;
    vtable.canBlockBeRainedOn = Scene.canBlockBeRainedOn;
    vtable.getLightBrightness = Scene.getLightBrightness;
    vtable.spawnParticle = Scene.spawnParticle;
    vtable.playSoundAtEntity = Scene.playSoundAtEntity;
    vtable.entityJoinedWorld = Scene.joined;
    vtable.getEntitiesWithinAABBExcludingEntity = Scene.getEntities;
    var chunks: mc.IChunkProvider.VTable = undefined;
    chunks.chunkExists = Scene.chunkExists;
    chunks.provideChunk = Scene.provideChunk;
    chunks.prepareChunk = Scene.provideChunk;

    var s: *Scene = undefined;
    var o: Op = undefined;
    var extra: i32 = 0;
    var salt: [7]i64 = undefined;

    var it = fixture.iter(@embedFile("fixtures/EntityPlayer.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        const a = arena.allocator();
        if (r.is("armor")) {
            const item = try items.allocator().create(mc.ItemArmor);
            item.init(r.arg(i32, 0), r.arg(i32, 1), 0, r.arg(i32, 2));
        } else if (r.is("sword")) {
            const item = try items.allocator().create(mc.ItemSword);
            item.init(r.arg(i32, 0), mc.EnumToolMaterial.values()[@intCast(r.arg(i32, 1))]);
        } else if (r.is("plain")) {
            const item = try items.allocator().create(Item);
            item.init(.plain, r.arg(i32, 0));
        } else if (r.is("rod")) {
            const item = try items.allocator().create(Item);
            item.init(.plain, r.arg(i32, 0) - 256);
            item.icon_index = r.arg(i32, 1);
        } else if (r.is("scene")) {
            _ = arena.reset(.retain_capacity);
            mc.AxisAlignedBB.clearBoundingBoxPool();
            salt = .{ r.arg(i64, 0), r.arg(i64, 1), r.arg(i64, 2), r.arg(i64, 3), r.arg(i64, 4), r.arg(i64, 5), r.arg(i64, 6) };
            s = try a.create(Scene);
            s.* = .{
                .world = .{ .rand = .init(r.arg(i64, 4)), .gpa = a, .multiplayer_world = r.arg(bool, 7) },
                .info = undefined,
                .provider = .{ .gpa = a },
                .salt = r.arg(i32, 0),
                .density = r.arg(i32, 1),
                .sx = r.arg(i32, 5),
                .sz = r.arg(i32, 6),
            };
            const w = &s.world;
            s.info.spawn_x = s.sx;
            s.info.spawn_y = 64;
            s.info.spawn_z = s.sz;
            w.world_info = &s.info;
            w.provider = &s.provider;
            w.hooks = .{ .ptr = s, .vtable = &vtable };
            w.chunk_provider = .{ .ptr = s, .vtable = &chunks };
            s.chunk = try mc.Chunk.init(a, w, 0, 0);
            s.bare = try mc.Chunk.init(a, w, 0, 0);
            java.Math.random_source = .init(r.arg(i64, 2));

            s.zombie = mc.EntityZombie.init(w);
            s.pig = mc.EntityPig.init(w);
            s.arrow = mc.EntityArrow.initWorld(w);
            s.arrow.owner = oop.cast(Living, s.zombie);
            s.stray = mc.EntityArrow.initWorld(w);
            s.cart = mc.EntityMinecart.initWorld(w);
            s.boat = mc.EntityBoat.initWorld(w);
            const sx: f64 = @floatFromInt(s.sx);
            const sz: f64 = @floatFromInt(s.sz);
            for (&s.wolves, 0..) |*wolf, i| {
                wolf.* = mc.EntityWolf.init(w);
                const e = oop.cast(Entity, wolf.*);
                e.setLocationAndAngles(sx + @as(f64, @floatFromInt(i)), 65.0, sz + 1.0, 0.0, 0.0);
                try s.chunk.addEntity(e);
            }
            oop.cast(Entity, s.zombie).setLocationAndAngles(sx + 1.5, 65.0, sz + 0.5, 0.0, 0.0);
            oop.cast(Entity, s.pig).setLocationAndAngles(sx + 0.7, 65.0, sz + 0.6, 0.0, 0.0);

            s.player.init(.player, w);
            s.player.stat_hook = onStat;
            try w.player_entities.append(a, &s.player);
            const seed = r.arg(i64, 3);
            oop.cast(Entity, &s.player).rand = .init(seed);
            oop.cast(Entity, s.pig).rand = .init(seed +% 1);
            oop.cast(Entity, s.zombie).rand = .init(seed +% 2);
            for (s.wolves, 0..) |wolf, i| oop.cast(Entity, wolf).rand = .init(seed +% 3 +% @as(i64, @intCast(i)));
            log.clearRetainingCapacity();
        } else if (r.is("player")) {
            s.player.username = if (std.mem.eql(u8, r.args[0], "s:Notch")) "Notch" else "Steve";
        } else if (r.is("made") or r.is("dead")) {
            if (r.is("dead")) oop.virtual(Entity, "setEntityDead", oop.cast(Entity, &s.player), .{});
            try s.state(r);
        } else if (r.is("op")) {
            mc.AxisAlignedBB.clearBoundingBoxPool();
            o = .{ .op = r.arg(i32, 0), .a = r.arg(i32, 1), .b = r.arg(i32, 2), .c = r.arg(i32, 3), .d = r.arg(i32, 4), .x = r.arg(f64, 5), .y = r.arg(f64, 6), .z = r.arg(f64, 7) };
            nbt.clearRetainingCapacity();
            extra = try run(s, o, a, &nbt);
        } else if (r.is("give")) {
            const slot: usize = @intCast(r.arg(i32, 0));
            var stack: ?*ItemStack = null;
            if (r.arg(i32, 1) != 0) {
                stack = try a.create(ItemStack);
                stack.?.* = .init(r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3));
            }
            const inv = &s.player.inventory;
            if (slot < 4) inv.armor_inventory[slot] = stack else inv.main_inventory[@intCast(inv.current_item)] = stack;
            extra = if (inv.getCurrentItem()) |held| oop.virtual(Living, "getItemIcon", &s.player.base, .{held}) else -1;
        } else if (r.is("orient")) {
            try r.expect(f32, 0, s.player.getBedOrientationInDegrees());
        } else if (r.is("found")) {
            const found = if (s.player.bed_chunk_coordinates) |at| try Player.func_25060_a(&s.world, at) else null;
            const at = found orelse mc.ChunkCoordinates.zero;
            try r.expect(bool, 0, found != null);
            try r.expect(i32, 1, at.x);
            try r.expect(i32, 2, at.y);
            try r.expect(i32, 3, at.z);
        } else if (r.is("nbt")) {
            try r.expectHashBytes(0, nbt.written());
        } else if (r.is("after")) {
            try std.testing.expectEqual(r.arg(i32, 0), extra);
            try s.state(r);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
