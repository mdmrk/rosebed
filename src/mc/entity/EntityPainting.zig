const std = @import("std");

const java = @import("java");

const Material = @import("../block/Material.zig");
const ItemStack = @import("../item/ItemStack.zig");
const Items = @import("../item/Items.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const EnumArt = @import("../util/EnumArt.zig").EnumArt;
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityItem = @import("EntityItem.zig");

const oop = java.oop;

const EntityPainting = @This();

pub const Base = Entity;

base: Entity,
field_695_c: i32 = 0,
direction: i32 = 0,
x_position: i32 = 0,
y_position: i32 = 0,
z_position: i32 = 0,
art: ?EnumArt = null,

pub fn destroy(self: *EntityPainting) void {
    const gpa = self.base.gpa;
    self.base.deinit();
    gpa.destroy(self);
}

/// java: EntityPainting.<init>(LWorld;)V
pub fn initWorld(world: *World) *EntityPainting {
    const self = world.gpa.create(EntityPainting) catch @panic("OOM");
    self.* = .{ .base = undefined };
    Entity.init(&self.base, .painting, world);
    self.base.y_offset = 0.0;
    self.base.setSize(0.5, 0.5);
    return self;
}

/// java: EntityPainting.<init>(LWorld;IIII)V
pub fn init(world: *World, x: i32, y: i32, z: i32, direction: i32) *EntityPainting {
    const self = initWorld(world);
    self.x_position = x;
    self.y_position = y;
    self.z_position = z;
    var fitting: [EnumArt.values().len]EnumArt = undefined;
    var count: usize = 0;

    for (EnumArt.values()) |art| {
        self.art = art;
        self.func_412_b(direction);
        if (self.func_410_i()) {
            fitting[count] = art;
            count += 1;
        }
    }

    if (count > 0) {
        self.art = fitting[@intCast(self.base.rand.nextIntBound(@intCast(count)))];
    }

    self.func_412_b(direction);
    return self;
}

/// java: EntityPainting.<init>(LWorld;IIIILjava/lang/String;)V
pub fn initMotive(world: *World, x: i32, y: i32, z: i32, direction: i32, title: []const u8) *EntityPainting {
    const self = initWorld(world);
    self.x_position = x;
    self.y_position = y;
    self.z_position = z;

    for (EnumArt.values()) |art| {
        if (std.mem.eql(u8, art.fields().title, title)) {
            self.art = art;
            break;
        }
    }

    self.func_412_b(direction);
    return self;
}

/// java: EntityPainting.entityInit()V
pub fn entityInit(_: *EntityPainting) void {}

/// java: EntityPainting.func_412_b(I)V
pub fn func_412_b(self: *EntityPainting, direction: i32) void {
    const e = &self.base;
    self.direction = direction;
    e.rotation_yaw = @floatFromInt(direction *% 90);
    e.prev_rotation_yaw = e.rotation_yaw;
    const art = self.art.?.fields();
    var half_x: f32 = @floatFromInt(art.size_x);
    var half_y: f32 = @floatFromInt(art.size_y);
    var half_z: f32 = @floatFromInt(art.size_x);
    if (direction != 0 and direction != 2) {
        half_x = 0.5;
    } else {
        half_z = 0.5;
    }

    half_x /= 32.0;
    half_y /= 32.0;
    half_z /= 32.0;
    var x = @as(f32, @floatFromInt(self.x_position)) + 0.5;
    var y = @as(f32, @floatFromInt(self.y_position)) + 0.5;
    var z = @as(f32, @floatFromInt(self.z_position)) + 0.5;
    const out: f32 = 9.0 / 16.0;
    if (direction == 0) {
        z -= out;
    }

    if (direction == 1) {
        x -= out;
    }

    if (direction == 2) {
        z += out;
    }

    if (direction == 3) {
        x += out;
    }

    if (direction == 0) {
        x -= func_411_c(art.size_x);
    }

    if (direction == 1) {
        z += func_411_c(art.size_x);
    }

    if (direction == 2) {
        x += func_411_c(art.size_x);
    }

    if (direction == 3) {
        z -= func_411_c(art.size_x);
    }

    y += func_411_c(art.size_y);
    e.setPosition(x, y, z);
    const shrink: f32 = -(@as(f32, 0.1) / 16.0);
    _ = e.bounding_box.setBounds(x - half_x - shrink, y - half_y - shrink, z - half_z - shrink, x + half_x + shrink, y + half_y + shrink, z + half_z + shrink);
}

/// java: EntityPainting.func_411_c(I)F
fn func_411_c(size: i32) f32 {
    return if (size == 32) 0.5 else (if (size == 64) 0.5 else 0.0);
}

/// java: EntityPainting.onUpdate()V
pub fn onUpdate(self: *EntityPainting) void {
    const ticks = self.field_695_c;
    self.field_695_c +%= 1;
    if (ticks == 100 and !self.base.world_obj.?.multiplayer_world) {
        self.field_695_c = 0;
        if (!self.func_410_i()) {
            self.base.setEntityDead();
            self.dropPainting();
        }
    }
}

/// java: EntityPainting.func_410_i()Z
pub fn func_410_i(self: *EntityPainting) bool {
    const e = &self.base;
    const world = e.world_obj.?;
    if (world.getCollidingBoundingBoxes(e, &e.bounding_box).len > 0) {
        return false;
    } else {
        const art = self.art.?.fields();
        const width = java.int.idiv(art.size_x, 16);
        const height = java.int.idiv(art.size_y, 16);
        var x = self.x_position;
        var y = self.y_position;
        var z = self.z_position;
        const half_width: f64 = @as(f32, @floatFromInt(art.size_x)) / 32.0;
        if (self.direction == 0) {
            x = MathHelper.floorDouble(e.pos_x - half_width);
        }

        if (self.direction == 1) {
            z = MathHelper.floorDouble(e.pos_z - half_width);
        }

        if (self.direction == 2) {
            x = MathHelper.floorDouble(e.pos_x - half_width);
        }

        if (self.direction == 3) {
            z = MathHelper.floorDouble(e.pos_z - half_width);
        }

        y = MathHelper.floorDouble(e.pos_y - @as(f64, @as(f32, @floatFromInt(art.size_y)) / 32.0));

        var i: i32 = 0;
        while (i < width) : (i += 1) {
            var j: i32 = 0;
            while (j < height) : (j += 1) {
                const material = if (self.direction != 0 and self.direction != 2)
                    world.getBlockMaterial(self.x_position, y +% j, z +% i)
                else
                    world.getBlockMaterial(x +% i, y +% j, self.z_position);

                if (!oop.virtual(Material, "isSolid", material, .{})) {
                    return false;
                }
            }
        }

        for (world.getEntitiesWithinAABBExcludingEntity(e, &e.bounding_box)) |other| {
            if (oop.instanceOf(EntityPainting, other)) {
                return false;
            }
        }

        return true;
    }
}

/// java: EntityPainting.canBeCollidedWith()Z
pub fn canBeCollidedWith(_: *EntityPainting) bool {
    return true;
}

/// java: EntityPainting.attackEntityFrom(LEntity;I)Z
pub fn attackEntityFrom(self: *EntityPainting, _: ?*Entity, _: i32) bool {
    if (!self.base.is_dead and !self.base.world_obj.?.multiplayer_world) {
        self.base.setEntityDead();
        self.base.setBeenAttacked();
        self.dropPainting();
    }

    return true;
}

// The statement the Java repeats wherever a painting breaks.
fn dropPainting(self: *EntityPainting) void {
    const e = &self.base;
    const world = e.world_obj.?;
    const item = EntityItem.create(world, e.pos_x, e.pos_y, e.pos_z, ItemStack.init(Items.id.painting, 1, 0));
    _ = world.entityJoinedWorld(&item.base);
}

/// java: EntityPainting.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityPainting, tag: *NBTTagCompound) void {
    tag.setByte("Dir", java.int.i2b(self.direction)) catch @panic("OOM");
    tag.setString("Motive", self.art.?.fields().title) catch @panic("OOM");
    tag.setInteger("TileX", self.x_position) catch @panic("OOM");
    tag.setInteger("TileY", self.y_position) catch @panic("OOM");
    tag.setInteger("TileZ", self.z_position) catch @panic("OOM");
}

/// java: EntityPainting.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityPainting, tag: *NBTTagCompound) void {
    self.direction = tag.getByte("Dir");
    self.x_position = tag.getInteger("TileX");
    self.y_position = tag.getInteger("TileY");
    self.z_position = tag.getInteger("TileZ");
    const title = tag.getString("Motive");

    for (EnumArt.values()) |art| {
        if (std.mem.eql(u8, art.fields().title, title)) {
            self.art = art;
        }
    }

    if (self.art == null) {
        self.art = .kebab;
    }

    self.func_412_b(self.direction);
}

/// java: EntityPainting.moveEntity(DDD)V
pub fn moveEntity(self: *EntityPainting, x: f64, y: f64, z: f64) void {
    if (!self.base.world_obj.?.multiplayer_world and x * x + y * y + z * z > 0.0) {
        self.base.setEntityDead();
        self.dropPainting();
    }
}

/// java: EntityPainting.addVelocity(DDD)V
pub fn addVelocity(self: *EntityPainting, x: f64, y: f64, z: f64) void {
    if (!self.base.world_obj.?.multiplayer_world and x * x + y * y + z * z > 0.0) {
        self.base.setEntityDead();
        self.dropPainting();
    }
}
