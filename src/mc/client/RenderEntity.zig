const Entity = @import("../entity/Entity.zig");
const Render = @import("Render.zig");

const GL11 = Render.GL11;

const RenderEntity = @This();

pub const Base = Render;

base: Render,

/// java: RenderEntity.<init>()V
pub fn init() RenderEntity {
    var self: RenderEntity = .{ .base = .init() };
    self.base.kind = .render_entity;
    return self;
}

/// java: RenderEntity.doRender(LEntity;DDDFF)V
pub fn doRender(_: *RenderEntity, var1: *Entity, var2: f64, var4: f64, var6: f64, _: f32, _: f32) void {
    GL11.glPushMatrix();
    Render.renderOffsetAABB(&var1.bounding_box, var2 - var1.last_tick_pos_x, var4 - var1.last_tick_pos_y, var6 - var1.last_tick_pos_z);
    GL11.glPopMatrix();
}
