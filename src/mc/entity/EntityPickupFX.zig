const RenderManager = @import("../client/RenderManager.zig");
const Tessellator = @import("../client/Tessellator.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityFX = @import("EntityFX.zig");

const EntityPickupFX = @This();

pub const Base = EntityFX;

base: EntityFX,
field_675_a: *Entity,
field_679_o: *Entity,
field_678_p: i32 = 0,
field_677_q: i32 = 0,
field_676_r: f32 = 0,

/// java: EntityPickupFX.<init>(LWorld;LEntity;LEntity;F)V
pub fn init(world: *World, item: *Entity, collector: *Entity, rise: f32) *EntityPickupFX {
    const self = world.gpa.create(EntityPickupFX) catch @panic("OOM");
    self.* = .{ .base = undefined, .field_675_a = item, .field_679_o = collector };
    EntityFX.construct(&self.base, .pickup_fx, world, item.pos_x, item.pos_y, item.pos_z, item.motion_x, item.motion_y, item.motion_z);
    self.field_677_q = 3;
    self.field_676_r = rise;
    return self;
}

/// java: EntityPickupFX.renderParticle(LTessellator;FFFFFF)V
pub fn renderParticle(self: *EntityPickupFX, _: *Tessellator, partial: f32, _: f32, _: f32, _: f32, _: f32, _: f32) void {
    const e = &self.base.base;
    var f = (@as(f32, @floatFromInt(self.field_678_p)) + partial) / @as(f32, @floatFromInt(self.field_677_q));
    f *= f;
    const from = self.field_675_a;
    const to = self.field_679_o;
    const x0 = from.pos_x;
    const y0 = from.pos_y;
    const z0 = from.pos_z;
    const x1 = to.last_tick_pos_x + (to.pos_x - to.last_tick_pos_x) * @as(f64, partial);
    const y1 = to.last_tick_pos_y + (to.pos_y - to.last_tick_pos_y) * @as(f64, partial) + @as(f64, self.field_676_r);
    const z1 = to.last_tick_pos_z + (to.pos_z - to.last_tick_pos_z) * @as(f64, partial);
    var x = x0 + (x1 - x0) * @as(f64, f);
    var y = y0 + (y1 - y0) * @as(f64, f);
    var z = z0 + (z1 - z0) * @as(f64, f);
    const light = e.world_obj.?.getLightBrightness(MathHelper.floorDouble(x), MathHelper.floorDouble(y + @as(f64, e.y_offset / 2.0)), MathHelper.floorDouble(z));
    x -= EntityFX.interp_pos_x;
    y -= EntityFX.interp_pos_y;
    z -= EntityFX.interp_pos_z;
    Tessellator.GL11.glColor4f(light, light, light, 1.0);
    RenderManager.instance.renderEntityWithPosYaw(from, @as(f32, @floatCast(x)), @as(f32, @floatCast(y)), @as(f32, @floatCast(z)), from.rotation_yaw, partial);
}

/// java: EntityPickupFX.onUpdate()V
pub fn onUpdate(self: *EntityPickupFX) void {
    self.field_678_p +%= 1;
    if (self.field_678_p == self.field_677_q) {
        self.base.base.setEntityDead();
    }
}

/// java: EntityPickupFX.getFXLayer()I
pub fn getFXLayer(_: *EntityPickupFX) i32 {
    return 3;
}
