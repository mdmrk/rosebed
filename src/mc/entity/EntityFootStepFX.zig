const RenderEngine = @import("../client/RenderEngine.zig");
const Tessellator = @import("../client/Tessellator.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const EntityFX = @import("EntityFX.zig");

const EntityFootStepFX = @This();

pub const Base = EntityFX;

const gl11 = @import("../client/GL11.zig");

pub const GL11 = struct {
    pub const GL_LIGHTING: i32 = 2896;
    pub const GL_BLEND: i32 = 3042;
    pub const GL_SRC_ALPHA: i32 = 770;
    pub const GL_ONE_MINUS_SRC_ALPHA: i32 = 771;

    pub const Call = union(enum) {
        enable: i32,
        disable: i32,
        blend_func: [2]i32,
    };

    // Receives the calls in place of the GL context.
    pub var sink: ?*const fn (Call) void = null;

    fn emit(call: Call) void {
        const f = sink orelse {
            _ = gl11.dispatch(call);
            return;
        };
        f(call);
    }
};

base: EntityFX,
field_27018_a: i32 = 0,
field_27020_o: i32 = 0,
field_27019_p: *RenderEngine,

/// java: EntityFootStepFX.<init>(LRenderEngine;LWorld;DDD)V
pub fn init(engine: *RenderEngine, world: *World, x: f64, y: f64, z: f64) *EntityFootStepFX {
    const self = world.gpa.create(EntityFootStepFX) catch @panic("OOM");
    self.* = .{ .base = undefined, .field_27019_p = engine };
    EntityFX.construct(&self.base, .footstep_fx, world, x, y, z, 0.0, 0.0, 0.0);
    const e = &self.base.base;
    e.motion_z = 0.0;
    e.motion_y = 0.0;
    e.motion_x = 0.0;
    self.field_27020_o = 200;
    return self;
}

/// java: EntityFootStepFX.renderParticle(LTessellator;FFFFFF)V
pub fn renderParticle(self: *EntityFootStepFX, t: *Tessellator, partial: f32, _: f32, _: f32, _: f32, _: f32, _: f32) void {
    const e = &self.base.base;
    var f = (@as(f32, @floatFromInt(self.field_27018_a)) + partial) / @as(f32, @floatFromInt(self.field_27020_o));
    f *= f;
    var alpha = 2.0 - f * 2.0;
    if (alpha > 1.0) {
        alpha = 1.0;
    }

    alpha *= 0.2;
    GL11.emit(.{ .disable = GL11.GL_LIGHTING });
    const s: f32 = 2.0 / 16.0;
    const x: f32 = @floatCast(e.pos_x - EntityFX.interp_pos_x);
    const y: f32 = @floatCast(e.pos_y - EntityFX.interp_pos_y);
    const z: f32 = @floatCast(e.pos_z - EntityFX.interp_pos_z);
    const light = e.world_obj.?.getLightBrightness(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y), MathHelper.floorDouble(e.pos_z));
    self.field_27019_p.bindTexture(self.field_27019_p.getTexture("/misc/footprint.png"));
    GL11.emit(.{ .enable = GL11.GL_BLEND });
    GL11.emit(.{ .blend_func = .{ GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA } });
    t.startDrawingQuads();
    t.setColorRGBA_F(light, light, light, alpha);
    t.addVertexWithUV(x - s, y, z + s, 0.0, 1.0);
    t.addVertexWithUV(x + s, y, z + s, 1.0, 1.0);
    t.addVertexWithUV(x + s, y, z - s, 1.0, 0.0);
    t.addVertexWithUV(x - s, y, z - s, 0.0, 0.0);
    t.draw();
    GL11.emit(.{ .disable = GL11.GL_BLEND });
    GL11.emit(.{ .enable = GL11.GL_LIGHTING });
}

/// java: EntityFootStepFX.onUpdate()V
pub fn onUpdate(self: *EntityFootStepFX) void {
    self.field_27018_a +%= 1;
    if (self.field_27018_a == self.field_27020_o) {
        self.base.base.setEntityDead();
    }
}

/// java: EntityFootStepFX.getFXLayer()I
pub fn getFXLayer(_: *EntityFootStepFX) i32 {
    return 3;
}
