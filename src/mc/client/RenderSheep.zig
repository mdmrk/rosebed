const java = @import("java");

const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntitySheep = @import("../entity/EntitySheep.zig");
const ModelBase = @import("ModelBase.zig");
const Render = @import("Render.zig");
const RenderLiving = @import("RenderLiving.zig");

const GL11 = Render.GL11;

const RenderSheep = @This();

pub const Base = RenderLiving;

base: RenderLiving,

/// java: RenderSheep.<init>(LModelBase;LModelBase;F)V
pub fn init(var1: *ModelBase, var2: *ModelBase, var3: f32) RenderSheep {
    var self: RenderSheep = .{ .base = .init(var1, var3) };
    self.base.base.kind = .render_sheep;
    self.base.setRenderPassModel(var2);
    return self;
}

/// java: RenderSheep.setWoolColorAndRender(LEntitySheep;IF)Z
pub fn setWoolColorAndRender(self: *RenderSheep, var1: *EntitySheep, var2: i32, var3: f32) bool {
    if (var2 == 0 and !var1.getSheared()) {
        self.base.base.loadTexture("/mob/sheep_fur.png");
        const var4 = oop.virtual(Entity, "getEntityBrightness", oop.cast(Entity, var1), .{var3});
        const var5: usize = @intCast(var1.getFleeceColor());
        GL11.glColor3f(var4 * EntitySheep.fleeceColorTable[var5][0], var4 * EntitySheep.fleeceColorTable[var5][1], var4 * EntitySheep.fleeceColorTable[var5][2]);
        return true;
    } else {
        return false;
    }
}

/// java: RenderSheep.shouldRenderPass(LEntityLiving;IF)Z
pub fn shouldRenderPass(self: *RenderSheep, var1: *EntityLiving, var2: i32, var3: f32) bool {
    return self.setWoolColorAndRender(oop.cast(EntitySheep, var1), var2, var3);
}
