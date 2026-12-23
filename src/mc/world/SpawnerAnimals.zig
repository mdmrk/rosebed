const std = @import("std");

const java = @import("java");
const oop = java.oop;

const BlockBed = @import("../block/BlockBed.zig");
const Material = @import("../block/Material.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const ChunkCoordIntPair = @import("../util/ChunkCoordIntPair.zig");
const ChunkCoordinates = @import("../util/ChunkCoordinates.zig");
const ChunkPosition = @import("../util/ChunkPosition.zig");
const MathHelper = @import("../util/MathHelper.zig");
const SpawnListEntry = @import("../worldgen/SpawnListEntry.zig");
const WorldChunkManager = @import("../worldgen/WorldChunkManager.zig");
const EnumCreatureType = @import("EnumCreatureType.zig").EnumCreatureType;
const World = @import("World.zig");

const EntityClass = SpawnListEntry.EntityClass;

// TODO(port: pathfinding): PathPoint and PathEntity, only what sleep spawning reads.
pub const PathPoint = struct { x_coord: i32, y_coord: i32, z_coord: i32 };
pub const PathEntity = struct {
    path_length: i32,
    final: PathPoint,

    pub fn func_22328_c(self: PathEntity) PathPoint {
        return self.final;
    }
};

// TODO(port: entities-2, entities-3, pathfinding): what the spawner asks of classes that are not
// ported yet. Only the parity tests provide it.
pub const Unported = struct {
    ptr: *anyopaque,
    vtable: *const VTable,

    pub const VTable = struct {
        // `entityClass.getConstructor(World.class).newInstance(world)`; null is the exception.
        create: *const fn (*anyopaque, EntityClass, *World) ?*EntityLiving,
        classOf: *const fn (*anyopaque, *EntityLiving) EntityClass,
        getCanSpawnHere: *const fn (*anyopaque, *EntityLiving) bool,
        getMaxSpawnedInChunk: *const fn (*anyopaque, *EntityLiving) i32,
        mountEntity: *const fn (*anyopaque, *EntityLiving, *EntityLiving) void,
        getRandomFleeceColor: *const fn (*anyopaque, *java.Random) i32,
        setFleeceColor: *const fn (*anyopaque, *EntityLiving, i32) void,
        createEntityPathTo: *const fn (*anyopaque, *World, *EntityLiving, *EntityPlayer, f32) ?PathEntity,
        wakeUpPlayer: *const fn (*anyopaque, *EntityPlayer, bool, bool, bool) void,
        playLivingSound: *const fn (*anyopaque, *EntityLiving) void,
    };
};

pub var unported: ?Unported = null;

fn stubs() Unported {
    return unported orelse @panic("TODO(port: entities-2)");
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
                                    const s = stubs();
                                    const entity = s.vtable.create(s.ptr, entry.entity_class, world) orelse return count;
                                    entity.base.setLocationAndAngles(fx, fy, fz, world.rand.nextFloat() * 360.0, 0.0);
                                    if (s.vtable.getCanSpawnHere(s.ptr, entity)) {
                                        spawned += 1;
                                        _ = world.entityJoinedWorld(&entity.base);
                                        creatureSpecificInit(entity, world, fx, fy, fz);
                                        if (spawned >= s.vtable.getMaxSpawnedInChunk(s.ptr, entity)) continue :chunks;
                                    }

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
    const s = stubs();
    if (s.vtable.classOf(s.ptr, entity) == .spider and world.rand.nextIntBound(100) == 0) {
        // Java's constructor cannot fail here: it is a plain `new`.
        const skeleton = s.vtable.create(s.ptr, .skeleton, world).?;
        skeleton.base.setLocationAndAngles(x, y, z, entity.base.rotation_yaw, 0.0);
        _ = world.entityJoinedWorld(&skeleton.base);
        s.vtable.mountEntity(s.ptr, skeleton, entity);
    } else if (s.vtable.classOf(s.ptr, entity) == .sheep) {
        s.vtable.setFleeceColor(s.ptr, entity, s.vtable.getRandomFleeceColor(s.ptr, &world.rand));
    }
}

/// java: SpawnerAnimals.performSleepSpawning(LWorld;Ljava/util/List;)Z
pub fn performSleepSpawning(world: *World, players: []const *EntityPlayer) bool {
    var result = false;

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

                const s = stubs();
                const entity = s.vtable.create(s.ptr, classes[pick], world) orelse return result;
                entity.base.setLocationAndAngles(fx, fy, fz, world.rand.nextFloat() * 360.0, 0.0);
                if (s.vtable.getCanSpawnHere(s.ptr, entity)) {
                    if (s.vtable.createEntityPathTo(s.ptr, world, entity, player, 32.0)) |path| {
                        if (path.path_length > 1) {
                            const end = path.func_22328_c();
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
                                creatureSpecificInit(entity, world, bx, by, bz);
                                s.vtable.wakeUpPlayer(s.ptr, player, true, false, false);
                                s.vtable.playLivingSound(s.ptr, entity);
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
