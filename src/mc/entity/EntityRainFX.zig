const java = @import("java");
const int = java.int;
const oop = java.oop;

const BlockFluid = @import("../block/BlockFluid.zig");
const Material = @import("../block/Material.zig");
const Tessellator = @import("../client/Tessellator.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityFX = @import("EntityFX.zig");

const EntityRainFX = @This();

pub const Base = EntityFX;

base: EntityFX,

/// java: EntityRainFX.<init>(LWorld;DDD)V
pub fn init(world: *World, x: f64, y: f64, z: f64) *EntityRainFX {
    const self = world.gpa.create(EntityRainFX) catch @panic("OOM");
    construct(self, .rain_fx, world, x, y, z);
    return self;
}

pub fn construct(self: *EntityRainFX, kind: Entity.Kind, world: *World, x: f64, y: f64, z: f64) void {
    self.* = .{ .base = undefined };
    EntityFX.construct(&self.base, kind, world, x, y, z, 0.0, 0.0, 0.0);
    const e = &self.base.base;
    e.motion_x *= @as(f32, 0.3);
    e.motion_y = @as(f32, @floatCast(java.Math.random())) * 0.2 + 0.1;
    e.motion_z *= @as(f32, 0.3);
    self.base.particle_red = 1.0;
    self.base.particle_green = 1.0;
    self.base.particle_blue = 1.0;
    self.base.particle_texture_index = 19 + e.rand.nextIntBound(4);
    e.setSize(0.01, 0.01);
    self.base.particle_gravity = 0.06;
    self.base.particle_max_age = int.d2i(8.0 / (java.Math.random() * 0.8 + 0.2));
}

/// java: EntityRainFX.renderParticle(LTessellator;FFFFFF)V
pub fn renderParticle(self: *EntityRainFX, t: *Tessellator, partial: f32, rx: f32, rxz: f32, rz: f32, ryz: f32, rxy: f32) void {
    EntityFX.renderParticle(&self.base, t, partial, rx, rxz, rz, ryz, rxy);
}

/// java: EntityRainFX.onUpdate()V
pub fn onUpdate(self: *EntityRainFX) void {
    const e = &self.base.base;
    e.prev_pos_x = e.pos_x;
    e.prev_pos_y = e.pos_y;
    e.prev_pos_z = e.pos_z;
    e.motion_y -= self.base.particle_gravity;
    e.moveEntity(e.motion_x, e.motion_y, e.motion_z);
    e.motion_x *= @as(f32, 0.98);
    e.motion_y *= @as(f32, 0.98);
    e.motion_z *= @as(f32, 0.98);
    const left = self.base.particle_max_age;
    self.base.particle_max_age = left -% 1;
    if (left <= 0) {
        e.setEntityDead();
    }

    if (e.on_ground) {
        if (java.Math.random() < 0.5) {
            e.setEntityDead();
        }

        e.motion_x *= @as(f32, 0.7);
        e.motion_z *= @as(f32, 0.7);
    }

    const world = e.world_obj.?;
    const material = world.getBlockMaterial(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y), MathHelper.floorDouble(e.pos_z));
    if (oop.virtual(Material, "getIsLiquid", material, .{}) or oop.virtual(Material, "isSolid", material, .{})) {
        const surface: f64 = @as(f32, @floatFromInt(MathHelper.floorDouble(e.pos_y) +% 1)) - BlockFluid.getPercentAir(world.getBlockMetadata(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y), MathHelper.floorDouble(e.pos_z)));
        if (e.pos_y < surface) {
            e.setEntityDead();
        }
    }
}
