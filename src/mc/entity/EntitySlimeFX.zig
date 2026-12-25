const java = @import("java");
const int = java.int;
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Tessellator = @import("../client/Tessellator.zig");
const Item = @import("../item/Item.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityFX = @import("EntityFX.zig");

const EntitySlimeFX = @This();

pub const Base = EntityFX;

base: EntityFX,

/// java: EntitySlimeFX.<init>(LWorld;DDDLItem;)V
pub fn init(world: *World, x: f64, y: f64, z: f64, item: *Item) *EntitySlimeFX {
    const self = world.gpa.create(EntitySlimeFX) catch @panic("OOM");
    self.* = .{ .base = undefined };
    EntityFX.construct(&self.base, .slime_fx, world, x, y, z, 0.0, 0.0, 0.0);
    self.base.particle_texture_index = oop.virtual(Item, "getIconFromDamage", item, .{0});
    self.base.particle_blue = 1.0;
    self.base.particle_green = 1.0;
    self.base.particle_red = 1.0;
    self.base.particle_gravity = Block.blocksList[Blocks.id.blockSnow].?.block_particle_gravity;
    self.base.particle_scale /= 2.0;
    return self;
}

/// java: EntitySlimeFX.getFXLayer()I
pub fn getFXLayer(_: *EntitySlimeFX) i32 {
    return 2;
}

/// java: EntitySlimeFX.renderParticle(LTessellator;FFFFFF)V
pub fn renderParticle(self: *EntitySlimeFX, t: *Tessellator, partial: f32, rx: f32, rxz: f32, rz: f32, ryz: f32, rxy: f32) void {
    const fx = &self.base;
    const e = &fx.base;
    const tex = fx.particle_texture_index;
    const left = (@as(f32, @floatFromInt(int.irem(tex, 16))) + fx.particle_texture_jitter_x / 4.0) / 16.0;
    const right = left + @as(f32, 0.999) / 64.0;
    const top = (@as(f32, @floatFromInt(int.idiv(tex, 16))) + fx.particle_texture_jitter_y / 4.0) / 16.0;
    const bottom = top + @as(f32, 0.999) / 64.0;
    const s = @as(f32, 0.1) * fx.particle_scale;
    const x: f32 = @floatCast(e.prev_pos_x + (e.pos_x - e.prev_pos_x) * @as(f64, partial) - EntityFX.interp_pos_x);
    const y: f32 = @floatCast(e.prev_pos_y + (e.pos_y - e.prev_pos_y) * @as(f64, partial) - EntityFX.interp_pos_y);
    const z: f32 = @floatCast(e.prev_pos_z + (e.pos_z - e.prev_pos_z) * @as(f64, partial) - EntityFX.interp_pos_z);
    const light = oop.virtual(Entity, "getEntityBrightness", e, .{partial});
    t.setColorOpaque_F(light * fx.particle_red, light * fx.particle_green, light * fx.particle_blue);
    t.addVertexWithUV(x - rx * s - ryz * s, y - rxz * s, z - rz * s - rxy * s, left, bottom);
    t.addVertexWithUV(x - rx * s + ryz * s, y + rxz * s, z - rz * s + rxy * s, left, top);
    t.addVertexWithUV(x + rx * s + ryz * s, y + rxz * s, z + rz * s + rxy * s, right, top);
    t.addVertexWithUV(x + rx * s - ryz * s, y - rxz * s, z + rz * s - rxy * s, right, bottom);
}
