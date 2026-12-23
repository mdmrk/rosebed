const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");
const biomeAt = @import("WorldChunkManager.zig").biomeAt;

const Spawner = mc.SpawnerAnimals;
const World = mc.World;
const EntityClass = mc.SpawnListEntry.EntityClass;
const EnumCreatureType = mc.EnumCreatureType;
const CreatureClass = @TypeOf(EnumCreatureType.getCreatureClass(.monster));

// The fake world and the fake classes of the generator.
const Fake = struct {
    gpa: std.mem.Allocator,
    world: World,
    mode: i32 = 0,
    seed: i32 = 0,
    counts: [3]i32 = @splat(0),
    spawn: mc.ChunkCoordinates = .zero,
    manager: ?*mc.WorldChunkManager = null,
    players: [3]mc.EntityPlayer = @splat(.{}),
    player_ptrs: [3]*mc.EntityPlayer = undefined,
    player_count: usize = 0,
    entities: std.ArrayList(*Mob) = .empty,
    joined: std.ArrayList(*Mob) = .empty,
    log: std.ArrayList(u8) = .empty,
    paths: []const i32 = &.{},

    const Mob = struct {
        living: mc.EntityLiving = .{},
        class: EntityClass,
        riding: ?*Mob = null,
        fleece: i32 = 0,
    };

    fn of(p: *anyopaque) *Fake {
        return @ptrCast(@alignCast(p));
    }

    fn mob(e: *mc.EntityLiving) *Mob {
        return @fieldParentPtr("living", e);
    }

    fn put(self: *Fake, v: i32) void {
        var b: [4]u8 = undefined;
        std.mem.writeInt(i32, &b, v, .big);
        self.log.appendSlice(self.gpa, &b) catch @panic("oom");
    }

    fn putDouble(self: *Fake, v: f64) void {
        var b: [8]u8 = undefined;
        std.mem.writeInt(u64, &b, @bitCast(v), .big);
        self.log.appendSlice(self.gpa, &b) catch @panic("oom");
    }

    fn reset(self: *Fake) void {
        for (self.entities.items) |e| self.gpa.destroy(e);
        self.entities.clearRetainingCapacity();
        self.joined.clearRetainingCapacity();
        self.log.clearRetainingCapacity();
    }

    fn after(self: *Fake) void {
        for (self.joined.items, 0..) |e, i| {
            if (e.riding) |mount| {
                self.put(104);
                self.put(@intCast(i));
                self.put(@intCast(std.mem.indexOfScalar(*Mob, self.joined.items, mount).?));
            }
            if (e.class == .sheep) {
                self.put(105);
                self.put(@intCast(i));
                self.put(e.fleece);
            }
        }
    }

    fn setPlayers(self: *Fake, pos: []const f64) void {
        self.player_count = pos.len / 3;
        for (0..self.player_count) |i| {
            self.players[i] = .{};
            self.players[i].base.base.pos_x = pos[i * 3];
            self.players[i].base.base.pos_y = pos[i * 3 + 1];
            self.players[i].base.base.pos_z = pos[i * 3 + 2];
            self.player_ptrs[i] = &self.players[i];
        }
    }

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const self = of(p);
        if (y < 0 or y >= 128) return 0;
        var h: i32 = (x *% 73856093) ^ (y *% 19349663) ^ (z *% 83492791) ^ self.seed;
        h ^= java.int.iushr(h, 13);
        h *%= 1274126177;
        const m = java.int.irem(java.int.iushr(h, 8), 100);
        if (self.mode == 1) {
            if (y < 64) return 1;
            return if (m < 2) 1 else if (m < 3) 20 else 0;
        }
        if ((y & 3) == 0) return if (m < 10) 9 else if (m < 14) 20 else 1;
        return if (m < 5) 1 else if (m < 25) 9 else if (m < 28) 20 else 0;
    }

    fn getBlockMetadata(_: *anyopaque, _: i32, _: i32, _: i32) i32 {
        return 0;
    }

    fn getWorldChunkManager(p: *anyopaque) *mc.WorldChunkManager {
        return of(p).manager.?;
    }

    fn entityJoinedWorld(p: *anyopaque, entity: *mc.Entity) bool {
        const self = of(p);
        const living: *mc.EntityLiving = @fieldParentPtr("base", entity);
        const e = mob(living);
        self.joined.append(self.gpa, e) catch @panic("oom");
        self.put(103);
        self.put(@backingInt(e.class));
        self.putDouble(entity.pos_x);
        self.putDouble(entity.pos_y);
        self.putDouble(entity.pos_z);
        self.put(@bitCast(entity.rotation_yaw));
        return true;
    }

    fn countEntities(p: *anyopaque, class: CreatureClass) i32 {
        return of(p).counts[@backingInt(class)];
    }

    fn getSpawnPoint(p: *anyopaque) mc.ChunkCoordinates {
        return of(p).spawn;
    }

    fn playerEntities(p: *anyopaque) []const *mc.EntityPlayer {
        const self = of(p);
        return self.player_ptrs[0..self.player_count];
    }

    fn getClosestPlayer(p: *anyopaque, x: f64, y: f64, z: f64, r: f64) ?*mc.EntityPlayer {
        var best: ?*mc.EntityPlayer = null;
        var best_d: f64 = -1.0;
        for (playerEntities(p)) |player| {
            const dx = player.base.base.pos_x - x;
            const dy = player.base.base.pos_y - y;
            const dz = player.base.base.pos_z - z;
            const d = dx * dx + dy * dy + dz * dz;
            if (d < r * r and (best_d == -1.0 or d < best_d)) {
                best_d = d;
                best = player;
            }
        }
        return best;
    }

    fn create(p: *anyopaque, class: EntityClass, _: *World) ?*mc.EntityLiving {
        const self = of(p);
        const e = self.gpa.create(Mob) catch @panic("oom");
        e.* = .{ .class = class };
        self.entities.append(self.gpa, e) catch @panic("oom");
        return &e.living;
    }

    fn classOf(_: *anyopaque, e: *mc.EntityLiving) EntityClass {
        return mob(e).class;
    }

    fn getCanSpawnHere(p: *anyopaque, e: *mc.EntityLiving) bool {
        const self = of(p);
        const k = mc.MathHelper.floorDouble(e.base.pos_x) *% 31 +% mc.MathHelper.floorDouble(e.base.pos_z) *% 17 +% java.int.d2i(e.base.pos_y);
        const r = @mod(k, 3) != 0;
        self.put(100);
        self.put(@backingInt(mob(e).class));
        self.put(@intFromBool(r));
        return r;
    }

    fn getMaxSpawnedInChunk(_: *anyopaque, e: *mc.EntityLiving) i32 {
        return 1 + @mod(@as(i32, @backingInt(mob(e).class)), 4);
    }

    fn mountEntity(_: *anyopaque, rider: *mc.EntityLiving, mount: *mc.EntityLiving) void {
        mob(rider).riding = mob(mount);
    }

    // EntitySheep.getRandomFleeceColor, until entities-2.
    fn getRandomFleeceColor(_: *anyopaque, rand: *java.Random) i32 {
        const n = rand.nextIntBound(100);
        return if (n < 5) 15 else if (n < 10) 7 else if (n < 15) 8 else if (n < 18) 12 else if (rand.nextIntBound(500) == 0) 6 else 0;
    }

    fn setFleeceColor(_: *anyopaque, e: *mc.EntityLiving, color: i32) void {
        mob(e).fleece = color;
    }

    fn createEntityPathTo(p: *anyopaque, _: *World, _: *mc.EntityLiving, _: *mc.EntityPlayer, _: f32) ?Spawner.PathEntity {
        const self = of(p);
        const v = self.paths[0..4];
        self.paths = self.paths[4..];
        if (v[0] < 0) return null;
        return .{ .path_length = v[0], .final = .{ .x_coord = v[1], .y_coord = v[2], .z_coord = v[3] } };
    }

    fn wakeUpPlayer(p: *anyopaque, player: *mc.EntityPlayer, a: bool, b: bool, c: bool) void {
        const self = of(p);
        self.put(101);
        self.put(@intCast(std.mem.indexOfScalar(*mc.EntityPlayer, &self.player_ptrs, player).?));
        self.put(@intFromBool(a));
        self.put(@intFromBool(b));
        self.put(@intFromBool(c));
    }

    fn playLivingSound(p: *anyopaque, e: *mc.EntityLiving) void {
        const self = of(p);
        self.put(102);
        self.put(@backingInt(mob(e).class));
    }
};

test "spawning picks the places and creatures b1.7.3 does" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    const Block = mc.Block;
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();
    mc.BiomeGenBase.clinit();

    var fake: Fake = .{ .gpa = gpa, .world = .{ .rand = .init(0) } };
    defer {
        fake.reset();
        fake.entities.deinit(gpa);
        fake.joined.deinit(gpa);
        fake.log.deinit(gpa);
        Spawner.eligible_chunks_for_spawning.deinit(gpa);
        Spawner.eligible_chunks_for_spawning = .empty;
        Spawner.unported = null;
    }

    var hooks: World.Hooks.VTable = undefined;
    hooks.getBlockId = Fake.getBlockId;
    hooks.getBlockMetadata = Fake.getBlockMetadata;
    hooks.getWorldChunkManager = Fake.getWorldChunkManager;
    hooks.entityJoinedWorld = Fake.entityJoinedWorld;
    const spawn_hooks: World.SpawnHooks.VTable = .{
        .countEntities = Fake.countEntities,
        .getSpawnPoint = Fake.getSpawnPoint,
        .getClosestPlayer = Fake.getClosestPlayer,
        .playerEntities = Fake.playerEntities,
    };
    const unported: Spawner.Unported.VTable = .{
        .create = Fake.create,
        .classOf = Fake.classOf,
        .getCanSpawnHere = Fake.getCanSpawnHere,
        .getMaxSpawnedInChunk = Fake.getMaxSpawnedInChunk,
        .mountEntity = Fake.mountEntity,
        .getRandomFleeceColor = Fake.getRandomFleeceColor,
        .setFleeceColor = Fake.setFleeceColor,
        .createEntityPathTo = Fake.createEntityPathTo,
        .wakeUpPlayer = Fake.wakeUpPlayer,
        .playLivingSound = Fake.playLivingSound,
    };
    const world = &fake.world;
    world.hooks = .{ .ptr = &fake, .vtable = &hooks };
    world.spawn_hooks = .{ .ptr = &fake, .vtable = &spawn_hooks };
    Spawner.unported = .{ .ptr = &fake, .vtable = &unported };

    var it = fixture.iter(@embedFile("fixtures/SpawnerAnimals.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("type")) {
            const t: EnumCreatureType = @fromBackingInt(@intCast(r.arg(i32, 0)));
            try r.expect(i32, 0, t.getMaxNumberOfCreature());
            try r.expect(i32, 1, if (t.getCreatureMaterial() == mc.Material.water) 1 else if (t.getCreatureMaterial() == mc.Material.air) 0 else -1);
            try r.expect(bool, 2, t.getPeacefulCreature());
            try r.expect(i32, 3, @backingInt(t.getCreatureClass()));
        } else if (r.is("point")) {
            world.rand = .init(r.arg(i64, 0));
            const p = Spawner.getRandomSpawningPointInChunk(world, r.arg(i32, 1), r.arg(i32, 2));
            try r.expect(i32, 0, p.x);
            try r.expect(i32, 1, p.y);
            try r.expect(i32, 2, p.z);
            try r.expect(i64, 3, world.rand.nextLong());
        } else if (r.is("can")) {
            fake.mode = r.arg(i32, 1);
            fake.seed = r.arg(i32, 2);
            try r.expect(bool, 0, Spawner.canCreatureTypeSpawnAtLocation(@fromBackingInt(@intCast(r.arg(i32, 0))), world, r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5)));
        } else if (r.is("spawn")) {
            fake.reset();
            fake.mode = r.arg(i32, 0);
            fake.seed = r.arg(i32, 1);
            world.rand = .init(r.arg(i64, 2));
            var manager: mc.WorldChunkManagerHell = .init(gpa, biomeAt(r.arg(i32, 3)), 0, 0);
            defer manager.base.deinit();
            fake.manager = &manager.base;
            var pos: [9]f64 = undefined;
            fake.setPlayers(fixture.parseArray(f64, r.args[6], &pos));
            _ = fixture.parseArray(i32, r.args[7], &fake.counts);
            var spawn: [3]i32 = undefined;
            _ = fixture.parseArray(i32, r.args[8], &spawn);
            fake.spawn = .init(spawn[0], spawn[1], spawn[2]);
            const result = try Spawner.performSpawning(gpa, world, r.arg(bool, 4), r.arg(bool, 5));
            fake.after();
            try r.expect(i32, 0, result);
            try r.expect(i32, 1, @intCast(fake.joined.items.len));
            try r.expectHashBytes(2, fake.log.items);
            try r.expect(i64, 3, world.rand.nextLong());
        } else if (r.is("sleep")) {
            fake.reset();
            fake.mode = r.arg(i32, 0);
            fake.seed = r.arg(i32, 1);
            world.rand = .init(r.arg(i64, 2));
            var pos: [3]f64 = undefined;
            fake.setPlayers(fixture.parseArray(f64, r.args[3], &pos));
            var paths: [256]i32 = undefined;
            fake.paths = fixture.parseArray(i32, r.args[4], &paths);
            const result = Spawner.performSleepSpawning(world, world.playerEntities());
            fake.after();
            try r.expect(bool, 0, result);
            try r.expect(i32, 1, @intCast(fake.joined.items.len));
            try r.expectHashBytes(2, fake.log.items);
            try r.expect(i64, 3, world.rand.nextLong());
            try std.testing.expectEqual(0, fake.paths.len);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
