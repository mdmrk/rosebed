const std = @import("std");

const java = @import("java");
const oop = java.oop;

const BlockBed = @import("../block/BlockBed.zig");
const Material = @import("../block/Material.zig");
const Entity = @import("../entity/Entity.zig");
const EntityChicken = @import("../entity/EntityChicken.zig");
const EntityCow = @import("../entity/EntityCow.zig");
const EntityCreeper = @import("../entity/EntityCreeper.zig");
const EntityGhast = @import("../entity/EntityGhast.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPig = @import("../entity/EntityPig.zig");
const EntityPigZombie = @import("../entity/EntityPigZombie.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const EntitySheep = @import("../entity/EntitySheep.zig");
const EntitySkeleton = @import("../entity/EntitySkeleton.zig");
const EntitySlime = @import("../entity/EntitySlime.zig");
const EntitySpider = @import("../entity/EntitySpider.zig");
const EntitySquid = @import("../entity/EntitySquid.zig");
const EntityWolf = @import("../entity/EntityWolf.zig");
const EntityZombie = @import("../entity/EntityZombie.zig");
const ChunkCoordIntPair = @import("../util/ChunkCoordIntPair.zig");
const ChunkCoordinates = @import("../util/ChunkCoordinates.zig");
const ChunkPosition = @import("../util/ChunkPosition.zig");
const MathHelper = @import("../util/MathHelper.zig");
const SpawnListEntry = @import("../worldgen/SpawnListEntry.zig");
const WorldChunkManager = @import("../worldgen/WorldChunkManager.zig");
const EnumCreatureType = @import("EnumCreatureType.zig").EnumCreatureType;
const World = @import("World.zig");
const Pathfinder = @import("../entity/Pathfinder.zig");

const EntityClass = SpawnListEntry.EntityClass;

// Lets the parity test stand in for the entity classes.
pub const TestHooks = struct {
    ptr: *anyopaque,
    vtable: *const VTable,

    pub const VTable = struct {
        // `entityClass.getConstructor(World.class).newInstance(world)`; null is the exception.
        create: *const fn (*anyopaque, EntityClass, *World) ?*EntityLiving,
        classOf: *const fn (*anyopaque, *EntityLiving) EntityClass,
        getCanSpawnHere: *const fn (*anyopaque, *EntityLiving) bool,
        getMaxSpawnedInChunk: *const fn (*anyopaque, *EntityLiving) i32,
        mountEntity: *const fn (*anyopaque, *EntityLiving, *EntityLiving) void,
        setFleeceColor: *const fn (*anyopaque, *EntityLiving, i32) void,
        wakeUpPlayer: *const fn (*anyopaque, *EntityPlayer, bool, bool, bool) void,
        playLivingSound: *const fn (*anyopaque, *EntityLiving) void,
    };
};

pub var test_hooks: ?TestHooks = null;

fn ClassType(comptime class: EntityClass) type {
    return switch (class) {
        .spider => EntitySpider,
        .zombie => EntityZombie,
        .skeleton => EntitySkeleton,
        .creeper => EntityCreeper,
        .slime => EntitySlime,
        .sheep => EntitySheep,
        .pig => EntityPig,
        .chicken => EntityChicken,
        .cow => EntityCow,
        .squid => EntitySquid,
        .wolf => EntityWolf,
        .ghast => EntityGhast,
        .pig_zombie => EntityPigZombie,
    };
}

fn create(class: EntityClass, world: *World) ?*EntityLiving {
    if (test_hooks) |h| return h.vtable.create(h.ptr, class, world);
    return switch (class) {
        inline else => |c| oop.cast(EntityLiving, ClassType(c).init(world)),
    };
}

fn isClass(entity: *EntityLiving, comptime class: EntityClass) bool {
    if (test_hooks) |h| return h.vtable.classOf(h.ptr, entity) == class;
    return oop.instanceOf(ClassType(class), entity);
}

// An entity that never joined the world, which Java leaves to the collector.
fn discard(entity: *EntityLiving) void {
    if (test_hooks != null) return;
    switch (entity.base.kind) {
        inline .spider, .zombie, .skeleton, .creeper, .slime, .sheep, .pig, .chicken, .cow, .squid, .wolf, .ghast, .pig_zombie => |k| k.Type().destroy(oop.cast(k.Type(), &entity.base)),
        else => unreachable,
    }
}

fn getCanSpawnHere(entity: *EntityLiving) bool {
    if (test_hooks) |h| return h.vtable.getCanSpawnHere(h.ptr, entity);
    return oop.virtual(EntityLiving, "getCanSpawnHere", entity, .{});
}

fn getMaxSpawnedInChunk(entity: *EntityLiving) i32 {
    if (test_hooks) |h| return h.vtable.getMaxSpawnedInChunk(h.ptr, entity);
    return oop.virtual(EntityLiving, "getMaxSpawnedInChunk", entity, .{});
}

fn mountEntity(rider: *EntityLiving, mount: *EntityLiving) void {
    if (test_hooks) |h| return h.vtable.mountEntity(h.ptr, rider, mount);
    oop.virtual(Entity, "mountEntity", &rider.base, .{&mount.base});
}

fn setFleeceColor(entity: *EntityLiving, color: i32) void {
    if (test_hooks) |h| return h.vtable.setFleeceColor(h.ptr, entity, color);
    oop.cast(EntitySheep, &entity.base).setFleeceColor(color);
}

fn wakeUpPlayer(player: *EntityPlayer) void {
    if (test_hooks) |h| return h.vtable.wakeUpPlayer(h.ptr, player, true, false, false);
    oop.virtual(EntityPlayer, "wakeUpPlayer", player, .{ true, false, false });
}

fn playLivingSound(entity: *EntityLiving) void {
    if (test_hooks) |h| return h.vtable.playLivingSound(h.ptr, entity);
    oop.virtual(EntityLiving, "playLivingSound", entity, .{});
}

/// java: SpawnerAnimals.<clinit>()V
pub var eligible_chunks_for_spawning: java.HashSet(ChunkCoordIntPair, ChunkContext) = .empty;

const ChunkContext = struct {
    pub fn hashCode(k: ChunkCoordIntPair) i32 {
        return k.hashCode();
    }
    pub fn equals(a: ChunkCoordIntPair, b: ChunkCoordIntPair) bool {
        return a.equals(b);
    }
};

pub const night_spawn_entities = [_]EntityClass{ .spider, .zombie, .skeleton };

/// java: SpawnerAnimals.getRandomSpawningPointInChunk(LWorld;II)LChunkPosition;
pub fn getRandomSpawningPointInChunk(world: *World, x: i32, z: i32) ChunkPosition {
    const px = x +% world.rand.nextIntBound(16);
    const py = world.rand.nextIntBound(128);
    const pz = z +% world.rand.nextIntBound(16);
    return ChunkPosition.init(px, py, pz);
}

/// java: SpawnerAnimals.performSpawning(LWorld;ZZ)I
pub fn performSpawning(gpa: std.mem.Allocator, world: *World, hostile: bool, peaceful: bool) std.mem.Allocator.Error!i32 {
    if (!hostile and !peaceful) return 0;
    eligible_chunks_for_spawning.clear(gpa);

    var p: usize = 0;
    while (p < world.playerEntities().len) : (p += 1) {
        const player = world.playerEntities()[p];
        const chunk_x = MathHelper.floorDouble(player.base.base.pos_x / 16.0);
        const chunk_z = MathHelper.floorDouble(player.base.base.pos_z / 16.0);
        const radius: i32 = 8;

        var dx: i32 = -radius;
        while (dx <= radius) : (dx += 1) {
            var dz: i32 = -radius;
            while (dz <= radius) : (dz += 1) {
                _ = try eligible_chunks_for_spawning.add(gpa, ChunkCoordIntPair.init(dx +% chunk_x, dz +% chunk_z));
            }
        }
    }

    var count: i32 = 0;
    const spawn = world.getSpawnPoint();

    for (std.enums.values(EnumCreatureType)) |creature_type| {
        if ((!creature_type.getPeacefulCreature() or peaceful) and (creature_type.getPeacefulCreature() or hostile) and
            world.countEntities(creature_type.getCreatureClass()) <= java.int.idiv(creature_type.getMaxNumberOfCreature() *% @as(i32, @intCast(eligible_chunks_for_spawning.count())), 256))
        {
            var it = eligible_chunks_for_spawning.iterator();

            chunks: while (it.next()) |node| {
                const chunk = node.key;
                const biome = oop.virtual(WorldChunkManager, "getBiomeGenAtChunkCoord", world.getWorldChunkManager(), .{chunk});
                const list = biome.getSpawnableList(creature_type);
                if (list.len == 0) continue;

                var total: i32 = 0;
                for (list) |e| total +%= e.spawn_rarity_rate;

                var pick = world.rand.nextIntBound(total);
                var entry = list[0];
                for (list) |e| {
                    pick -%= e.spawn_rarity_rate;
                    if (pick < 0) {
                        entry = e;
                        break;
                    }
                }

                const point = getRandomSpawningPointInChunk(world, chunk.chunk_x_pos *% 16, chunk.chunk_z_pos *% 16);
                if (world.isBlockNormalCube(point.x, point.y, point.z)) continue;
                if (world.getBlockMaterial(point.x, point.y, point.z) != creature_type.getCreatureMaterial()) continue;

                var spawned: i32 = 0;

                var group: i32 = 0;
                while (group < 3) : (group += 1) {
                    var x = point.x;
                    var y = point.y;
                    var z = point.z;
                    const spread: i32 = 6;

                    var attempt: i32 = 0;
                    while (attempt < 4) : (attempt += 1) {
                        const xa = world.rand.nextIntBound(spread);
                        x +%= xa -% world.rand.nextIntBound(spread);
                        const ya = world.rand.nextIntBound(1);
                        y +%= ya -% world.rand.nextIntBound(1);
                        const za = world.rand.nextIntBound(spread);
                        z +%= za -% world.rand.nextIntBound(spread);
                        if (canCreatureTypeSpawnAtLocation(creature_type, world, x, y, z)) {
                            const fx: f32 = @as(f32, @floatFromInt(x)) + 0.5;
                            const fy: f32 = @floatFromInt(y);
                            const fz: f32 = @as(f32, @floatFromInt(z)) + 0.5;
                            if (world.getClosestPlayer(fx, fy, fz, 24.0) == null) {
                                const sx = fx - @as(f32, @floatFromInt(spawn.x));
                                const sy = fy - @as(f32, @floatFromInt(spawn.y));
                                const sz = fz - @as(f32, @floatFromInt(spawn.z));
                                const distance = sx * sx + sy * sy + sz * sz;
                                if (!(distance < 576.0)) {
                                    const entity = create(entry.entity_class, world) orelse return count;
                                    entity.base.setLocationAndAngles(fx, fy, fz, world.rand.nextFloat() * 360.0, 0.0);
                                    if (getCanSpawnHere(entity)) {
                                        spawned += 1;
                                        _ = world.entityJoinedWorld(&entity.base);
                                        creatureSpecificInit(entity, world, fx, fy, fz);
                                        if (spawned >= getMaxSpawnedInChunk(entity)) continue :chunks;
                                    } else discard(entity);

                                    count +%= spawned;
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    return count;
}

/// java: SpawnerAnimals.canCreatureTypeSpawnAtLocation(LEnumCreatureType;LWorld;III)Z
pub fn canCreatureTypeSpawnAtLocation(creature_type: EnumCreatureType, world: *World, x: i32, y: i32, z: i32) bool {
    return if (creature_type.getCreatureMaterial() == Material.water)
        oop.virtual(Material, "getIsLiquid", world.getBlockMaterial(x, y, z), .{}) and !world.isBlockNormalCube(x, y +% 1, z)
    else
        world.isBlockNormalCube(x, y -% 1, z) and !world.isBlockNormalCube(x, y, z) and
            !oop.virtual(Material, "getIsLiquid", world.getBlockMaterial(x, y, z), .{}) and !world.isBlockNormalCube(x, y +% 1, z);
}

/// java: SpawnerAnimals.creatureSpecificInit(LEntityLiving;LWorld;FFF)V
fn creatureSpecificInit(entity: *EntityLiving, world: *World, x: f32, y: f32, z: f32) void {
    if (isClass(entity, .spider) and world.rand.nextIntBound(100) == 0) {
        // Java's constructor cannot fail here: it is a plain `new`.
        const skeleton = create(.skeleton, world).?;
        skeleton.base.setLocationAndAngles(x, y, z, entity.base.rotation_yaw, 0.0);
        _ = world.entityJoinedWorld(&skeleton.base);
        mountEntity(skeleton, entity);
    } else if (isClass(entity, .sheep)) {
        setFleeceColor(entity, EntitySheep.getRandomFleeceColor(&world.rand));
    }
}

/// java: SpawnerAnimals.performSleepSpawning(LWorld;Ljava/util/List;)Z
pub fn performSleepSpawning(world: *World, players: []const *EntityPlayer) bool {
    var result = false;
    var finder = Pathfinder.init(world.gpa, world.blockAccess()) catch @panic("OOM");
    defer finder.deinit();

    for (players) |player| {
        const classes = &night_spawn_entities;
        var done = false;

        var attempt: i32 = 0;
        while (attempt < 20 and !done) : (attempt += 1) {
            const xa = MathHelper.floorDouble(player.base.base.pos_x) +% world.rand.nextIntBound(32);
            const x = xa -% world.rand.nextIntBound(32);
            const za = MathHelper.floorDouble(player.base.base.pos_z) +% world.rand.nextIntBound(32);
            const z = za -% world.rand.nextIntBound(32);
            const ya = MathHelper.floorDouble(player.base.base.pos_y) +% world.rand.nextIntBound(16);
            var base_y = ya -% world.rand.nextIntBound(16);
            if (base_y < 1) {
                base_y = 1;
            } else if (base_y > 128) {
                base_y = 128;
            }

            const pick: usize = @intCast(world.rand.nextIntBound(classes.len));

            var y = base_y;
            while (y > 2 and !world.isBlockNormalCube(x, y - 1, z)) : (y -= 1) {}

            while (!canCreatureTypeSpawnAtLocation(.monster, world, x, y, z) and y < base_y + 16 and y < 128) {
                y += 1;
            }

            if (y < base_y + 16 and y < 128) {
                const fx: f32 = @as(f32, @floatFromInt(x)) + 0.5;
                const fy: f32 = @floatFromInt(y);
                const fz: f32 = @as(f32, @floatFromInt(z)) + 0.5;

                const entity = create(classes[pick], world) orelse return result;
                var joined = false;
                defer if (!joined) discard(entity);
                entity.base.setLocationAndAngles(fx, fy, fz, world.rand.nextFloat() * 360.0, 0.0);
                if (getCanSpawnHere(entity)) {
                    if (finder.createEntityPathTo(&entity.base, &player.base.base, 32.0) catch @panic("OOM")) |path| {
                        defer path.destroy();
                        if (path.path_length > 1) {
                            const end = path.func_22328_c().?;
                            if (java.Math.abs(@as(f64, @floatFromInt(end.x_coord)) - player.base.base.pos_x) < 1.5 and
                                java.Math.abs(@as(f64, @floatFromInt(end.z_coord)) - player.base.base.pos_z) < 1.5 and
                                java.Math.abs(@as(f64, @floatFromInt(end.y_coord)) - player.base.base.pos_y) < 1.5)
                            {
                                const bed = BlockBed.getNearestEmptyChunkCoordinates(world, MathHelper.floorDouble(player.base.base.pos_x), MathHelper.floorDouble(player.base.base.pos_y), MathHelper.floorDouble(player.base.base.pos_z), 1) orelse
                                    ChunkCoordinates.init(x, y + 1, z);
                                const bx: f32 = @as(f32, @floatFromInt(bed.x)) + 0.5;
                                const by: f32 = @floatFromInt(bed.y);
                                const bz: f32 = @as(f32, @floatFromInt(bed.z)) + 0.5;

                                entity.base.setLocationAndAngles(bx, by, bz, 0.0, 0.0);
                                _ = world.entityJoinedWorld(&entity.base);
                                joined = true;
                                creatureSpecificInit(entity, world, bx, by, bz);
                                wakeUpPlayer(player);
                                playLivingSound(entity);
                                result = true;
                                done = true;
                            }
                        }
                    }
                }
            }
        }
    }

    return result;
}
