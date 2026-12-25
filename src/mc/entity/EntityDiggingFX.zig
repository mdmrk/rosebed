const java = @import("java");
const int = java.int;
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Tessellator = @import("../client/Tessellator.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityFX = @import("EntityFX.zig");

const EntityDiggingFX = @This();

pub const Base = EntityFX;

base: EntityFX,
block: *Block,
side: i32 = 0,

/// java: EntityDiggingFX.<init>(LWorld;DDDDDDLBlock;II)V
pub fn init(world: *World, x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64, block: *Block, side: i32, meta: i32) *EntityDiggingFX {
    const self = world.gpa.create(EntityDiggingFX) catch @panic("OOM");
    self.* = .{ .base = undefined, .block = block };
    EntityFX.construct(&self.base, .digging_fx, world, x, y, z, vx, vy, vz);
    self.base.particle_texture_index = oop.virtual(Block, "getBlockTextureFromSideAndMetadata", block, .{ 0, meta });
    self.base.particle_gravity = block.block_particle_gravity;
    self.base.particle_blue = 0.6;
    self.base.particle_green = 0.6;
    self.base.particle_red = 0.6;
    self.base.particle_scale /= 2.0;
    self.side = side;
    return self;
}

/// java: EntityDiggingFX.func_4041_a(III)LEntityDiggingFX;
pub fn func_4041_a(self: *EntityDiggingFX, x: i32, y: i32, z: i32) *EntityDiggingFX {
    if (self.block == Block.blocksList[Blocks.id.grass]) {
        return self;
    } else {
        const color = oop.virtual(Block, "colorMultiplier", self.block, .{ self.base.base.world_obj.?.blockAccess(), x, y, z });
        self.base.particle_red *= @as(f32, @floatFromInt((color >> 16) & 255)) / 255.0;
        self.base.particle_green *= @as(f32, @floatFromInt((color >> 8) & 255)) / 255.0;
        self.base.particle_blue *= @as(f32, @floatFromInt(color & 255)) / 255.0;
        return self;
    }
}

/// java: EntityDiggingFX.getFXLayer()I
pub fn getFXLayer(_: *EntityDiggingFX) i32 {
    return 1;
}

/// java: EntityDiggingFX.renderParticle(LTessellator;FFFFFF)V
pub fn renderParticle(self: *EntityDiggingFX, t: *Tessellator, partial: f32, rx: f32, rxz: f32, rz: f32, ryz: f32, rxy: f32) void {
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
