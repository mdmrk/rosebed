const std = @import("std");

const java = @import("java");
const oop = java.oop;

const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityArrow = @import("EntityArrow.zig");
const EntityBoat = @import("EntityBoat.zig");
const EntityChicken = @import("EntityChicken.zig");
const EntityCow = @import("EntityCow.zig");
const EntityGhast = @import("EntityGhast.zig");
const EntityGiantZombie = @import("EntityGiantZombie.zig");
const EntityMob = @import("EntityMob.zig");
const EntitySheep = @import("EntitySheep.zig");
const EntityFallingSand = @import("EntityFallingSand.zig");
const EntityItem = @import("EntityItem.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityMinecart = @import("EntityMinecart.zig");
const EntityPainting = @import("EntityPainting.zig");
const EntityPig = @import("EntityPig.zig");
const EntitySnowball = @import("EntitySnowball.zig");
const EntitySlime = @import("EntitySlime.zig");
const EntityTNTPrimed = @import("EntityTNTPrimed.zig");
const EntityWolf = @import("EntityWolf.zig");
const EntityCreeper = @import("EntityCreeper.zig");
const EntityPigZombie = @import("EntityPigZombie.zig");
const EntitySkeleton = @import("EntitySkeleton.zig");
const EntitySpider = @import("EntitySpider.zig");
const EntitySquid = @import("EntitySquid.zig");
const EntityZombie = @import("EntityZombie.zig");

pub const Mapping = struct {
    // null while the class is not ported.
    class: ?type,
    java_name: []const u8,
    name: []const u8,
    id: i32,
    // getConstructor().newInstance() of an abstract class throws, which the callers catch.
    is_abstract: bool = false,
};

/// java: EntityList.addMapping(Ljava/lang/Class;Ljava/lang/String;I)V
fn addMapping(class: ?type, java_name: []const u8, name: []const u8, id: i32) Mapping {
    return .{ .class = class, .java_name = java_name, .name = name, .id = id };
}

fn addAbstractMapping(class: ?type, java_name: []const u8, name: []const u8, id: i32) Mapping {
    var mapping = addMapping(class, java_name, name, id);
    mapping.is_abstract = true;
    return mapping;
}

/// java: EntityList.<clinit>()V
pub const mappings = [_]Mapping{
    addMapping(EntityArrow, "EntityArrow", "Arrow", 10),
    addMapping(EntitySnowball, "EntitySnowball", "Snowball", 11),
    addMapping(EntityItem, "EntityItem", "Item", 1),
    addMapping(EntityPainting, "EntityPainting", "Painting", 9),
    addAbstractMapping(EntityLiving, "EntityLiving", "Mob", 48),
    addMapping(EntityMob, "EntityMob", "Monster", 49),
    addMapping(EntityCreeper, "EntityCreeper", "Creeper", 50),
    addMapping(EntitySkeleton, "EntitySkeleton", "Skeleton", 51),
    addMapping(EntitySpider, "EntitySpider", "Spider", 52),
    addMapping(EntityGiantZombie, "EntityGiantZombie", "Giant", 53),
    addMapping(EntityZombie, "EntityZombie", "Zombie", 54),
    addMapping(EntitySlime, "EntitySlime", "Slime", 55),
    addMapping(EntityGhast, "EntityGhast", "Ghast", 56),
    addMapping(EntityPigZombie, "EntityPigZombie", "PigZombie", 57),
    addMapping(EntityPig, "EntityPig", "Pig", 90),
    addMapping(EntitySheep, "EntitySheep", "Sheep", 91),
    addMapping(EntityCow, "EntityCow", "Cow", 92),
    addMapping(EntityChicken, "EntityChicken", "Chicken", 93),
    addMapping(EntitySquid, "EntitySquid", "Squid", 94),
    addMapping(EntityWolf, "EntityWolf", "Wolf", 95),
    addMapping(EntityTNTPrimed, "EntityTNTPrimed", "PrimedTnt", 20),
    addMapping(EntityFallingSand, "EntityFallingSand", "FallingSand", 21),
    addMapping(EntityMinecart, "EntityMinecart", "Minecart", 40),
    addMapping(EntityBoat, "EntityBoat", "Boat", 41),
};

// The `(World)` constructor is `init` or, where that name has another overload, `initWorld`.
fn construct(comptime mapping: Mapping, world: *World) ?*Entity {
    if (mapping.is_abstract) {
        std.log.scoped(.stack_trace).warn("java.lang.InstantiationException: {s}", .{mapping.java_name});
        return null;
    }
    if (mapping.class) |T| {
        if (@hasDecl(T, "initWorld")) return oop.cast(Entity, T.initWorld(world));
        if (@hasDecl(T, "init")) {
            if (@TypeOf(T.init) == fn (*World) *T) return oop.cast(Entity, T.init(world));
        }
    }
    @compileError("no (World) constructor for " ++ mapping.java_name);
}

fn createByName(name: []const u8, world: *World) ?*Entity {
    inline for (mappings) |mapping| {
        if (std.mem.eql(u8, mapping.name, name)) return construct(mapping, world);
    }
    return null;
}

/// java: EntityList.createEntityInWorld(Ljava/lang/String;LWorld;)LEntity;
pub fn createEntityInWorld(name: []const u8, world: *World) ?*Entity {
    return createByName(name, world);
}

/// java: EntityList.createEntityFromNBT(LNBTTagCompound;LWorld;)LEntity;
pub fn createEntityFromNBT(tag: *NBTTagCompound, world: *World) ?*Entity {
    const entity = createByName(tag.getString("id"), world);
    if (entity) |e| {
        e.readFromNBT(tag);
    } else {
        std.log.scoped(.stdout).info("Skipping Entity with id {s}", .{tag.getString("id")});
    }

    return entity;
}

/// java: EntityList.createEntity(ILWorld;)LEntity; (client only)
pub fn createEntity(id: i32, world: *World) ?*Entity {
    const entity: ?*Entity = inline for (mappings) |mapping| {
        if (mapping.id == id) break construct(mapping, world);
    } else null;

    if (entity == null) {
        std.log.scoped(.stdout).info("Skipping Entity with id {d}", .{id});
    }

    return entity;
}

const Key = struct { name: []const u8, id: i32 };

// The mapping of the entity's own class, as `getClass()` keys the Java maps.
fn keyOf(entity: *const Entity) ?Key {
    switch (entity.kind) {
        inline else => |k| {
            @setEvalBranchQuota(4000);
            const found: ?Key = comptime for (mappings) |mapping| {
                if (mapping.class) |T| {
                    if (T == k.Type()) break Key{ .name = mapping.name, .id = mapping.id };
                }
            } else null;
            return found;
        },
    }
}

/// java: EntityList.getEntityID(LEntity;)I
pub fn getEntityID(entity: *const Entity) i32 {
    return keyOf(entity).?.id;
}

/// java: EntityList.getEntityString(LEntity;)Ljava/lang/String;
pub fn getEntityString(entity: *const Entity) ?[]const u8 {
    return if (keyOf(entity)) |key| key.name else null;
}
