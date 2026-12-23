const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Vec3D = @import("../util/Vec3D.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityWeatherEffect = @import("EntityWeatherEffect.zig");

const EntityLightningBolt = @This();

pub const Base = EntityWeatherEffect;

base: EntityWeatherEffect,
field_27028_b: i32 = 0,
field_27029_a: i64 = 0,
field_27030_c: i32 = 0,

fn ignite(world: *World, x: i32, y: i32, z: i32) void {
    if (world.getBlockId(x, y, z) == 0 and oop.virtual(Block, "canPlaceBlockAt", Block.blocksList[Blocks.id.fire].?, .{ world, x, y, z })) {
        _ = world.setBlockWithNotify(x, y, z, Blocks.id.fire);
    }
}

/// java: EntityLightningBolt.<init>(LWorld;DDD)V
pub fn init(world: *World, x: f64, y: f64, z: f64) *EntityLightningBolt {
    const self = world.gpa.create(EntityLightningBolt) catch @panic("OOM");
    self.* = .{ .base = undefined };
    self.base.init(.lightning_bolt, world);
    const e = &self.base.base;
    e.setLocationAndAngles(x, y, z, 0.0, 0.0);
    self.field_27028_b = 2;
    self.field_27029_a = e.rand.nextLong();
    self.field_27030_c = e.rand.nextIntBound(3) + 1;
    if (world.difficulty_setting >= 2 and world.doChunksNearChunkExist(MathHelper.floorDouble(x), MathHelper.floorDouble(y), MathHelper.floorDouble(z), 10)) {
        ignite(world, MathHelper.floorDouble(x), MathHelper.floorDouble(y), MathHelper.floorDouble(z));

        for (0..4) |_| {
            const bx = MathHelper.floorDouble(x) +% e.rand.nextIntBound(3) -% 1;
            const by = MathHelper.floorDouble(y) +% e.rand.nextIntBound(3) -% 1;
            const bz = MathHelper.floorDouble(z) +% e.rand.nextIntBound(3) -% 1;
            ignite(world, bx, by, bz);
        }
    }
    return self;
}

pub fn destroy(self: *EntityLightningBolt) void {
    const gpa = self.base.base.gpa;
    self.base.base.deinit();
    gpa.destroy(self);
}

/// java: EntityLightningBolt.onUpdate()V
pub fn onUpdate(self: *EntityLightningBolt) void {
    const e = &self.base.base;
    oop.super(EntityLightningBolt, "onUpdate", self, .{});
    const world = e.world_obj.?;
    if (self.field_27028_b == 2) {
        world.playSoundEffect(e.pos_x, e.pos_y, e.pos_z, "ambient.weather.thunder", 10000.0, 0.8 + e.rand.nextFloat() * 0.2);
        world.playSoundEffect(e.pos_x, e.pos_y, e.pos_z, "random.explode", 2.0, 0.5 + e.rand.nextFloat() * 0.2);
    }

    self.field_27028_b -%= 1;
    if (self.field_27028_b < 0) {
        if (self.field_27030_c == 0) {
            oop.virtual(Entity, "setEntityDead", e, .{});
        } else if (self.field_27028_b < -e.rand.nextIntBound(10)) {
            self.field_27030_c -= 1;
            self.field_27028_b = 1;
            self.field_27029_a = e.rand.nextLong();
            if (world.doChunksNearChunkExist(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y), MathHelper.floorDouble(e.pos_z), 10)) {
                ignite(world, MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y), MathHelper.floorDouble(e.pos_z));
            }
        }
    }

    if (self.field_27028_b >= 0) {
        const reach: f64 = 3.0;
        const struck = world.getEntitiesWithinAABBExcludingEntity(e, AxisAlignedBB.getBoundingBoxFromPool(e.pos_x - reach, e.pos_y - reach, e.pos_z - reach, e.pos_x + reach, e.pos_y + 6.0 + reach, e.pos_z + reach));

        for (struck) |other| {
            oop.virtual(Entity, "onStruckByLightning", other, .{self});
        }

        world.field_27172_i = 2;
    }
}

/// java: EntityLightningBolt.entityInit()V
pub fn entityInit(_: *EntityLightningBolt) void {}

/// java: EntityLightningBolt.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(_: *EntityLightningBolt, _: *NBTTagCompound) void {}

/// java: EntityLightningBolt.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(_: *EntityLightningBolt, _: *NBTTagCompound) void {}

/// java: EntityLightningBolt.isInRangeToRenderVec3D(LVec3D;)Z (client only)
pub fn isInRangeToRenderVec3D(self: *EntityLightningBolt, _: Vec3D) bool {
    return self.field_27028_b >= 0;
}
