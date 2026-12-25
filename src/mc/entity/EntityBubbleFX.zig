const java = @import("java");
const int = java.int;

const Material = @import("../block/Material.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const EntityFX = @import("EntityFX.zig");

const EntityBubbleFX = @This();

pub const Base = EntityFX;

base: EntityFX,

/// java: EntityBubbleFX.<init>(LWorld;DDDDDD)V
pub fn init(world: *World, x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64) *EntityBubbleFX {
    const self = world.gpa.create(EntityBubbleFX) catch @panic("OOM");
    self.* = .{ .base = undefined };
    EntityFX.construct(&self.base, .bubble_fx, world, x, y, z, vx, vy, vz);
    const e = &self.base.base;
    self.base.particle_red = 1.0;
    self.base.particle_green = 1.0;
    self.base.particle_blue = 1.0;
    self.base.particle_texture_index = 32;
    e.setSize(0.02, 0.02);
    self.base.particle_scale *= e.rand.nextFloat() * 0.6 + 0.2;
    e.motion_x = vx * @as(f32, 0.2) + @as(f64, @as(f32, @floatCast(java.Math.random() * 2.0 - 1.0)) * 0.02);
    e.motion_y = vy * @as(f32, 0.2) + @as(f64, @as(f32, @floatCast(java.Math.random() * 2.0 - 1.0)) * 0.02);
    e.motion_z = vz * @as(f32, 0.2) + @as(f64, @as(f32, @floatCast(java.Math.random() * 2.0 - 1.0)) * 0.02);
    self.base.particle_max_age = int.d2i(8.0 / (java.Math.random() * 0.8 + 0.2));
    return self;
}

/// java: EntityBubbleFX.onUpdate()V
pub fn onUpdate(self: *EntityBubbleFX) void {
    const e = &self.base.base;
    e.prev_pos_x = e.pos_x;
    e.prev_pos_y = e.pos_y;
    e.prev_pos_z = e.pos_z;
    e.motion_y += 0.002;
    e.moveEntity(e.motion_x, e.motion_y, e.motion_z);
    e.motion_x *= @as(f32, 0.85);
    e.motion_y *= @as(f32, 0.85);
    e.motion_z *= @as(f32, 0.85);
    if (e.world_obj.?.getBlockMaterial(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y), MathHelper.floorDouble(e.pos_z)) != Material.water) {
        e.setEntityDead();
    }

    const left = self.base.particle_max_age;
    self.base.particle_max_age = left -% 1;
    if (left <= 0) {
        e.setEntityDead();
    }
}
