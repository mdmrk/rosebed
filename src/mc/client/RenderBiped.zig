const java = @import("java");

const oop = java.oop;

const Block = @import("../block/Block.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const Item = @import("../item/Item.zig");
const ModelBase = @import("ModelBase.zig");
const ModelBiped = @import("ModelBiped.zig");
const Render = @import("Render.zig");
const RenderBlocks = @import("RenderBlocks.zig");
const RenderLiving = @import("RenderLiving.zig");

const GL11 = Render.GL11;

const RenderBiped = @This();

pub const Base = RenderLiving;

base: RenderLiving,
model_biped_main: *ModelBiped,

/// java: RenderBiped.<init>(LModelBiped;F)V
pub fn init(var1: *ModelBiped, var2: f32) RenderBiped {
    var self: RenderBiped = .{ .base = .init(oop.cast(ModelBase, var1), var2), .model_biped_main = var1 };
    self.base.base.kind = .render_biped;
    return self;
}

/// java: RenderBiped.renderEquippedItems(LEntityLiving;F)V
pub fn renderEquippedItems(self: *RenderBiped, var1: *EntityLiving, _: f32) void {
    if (oop.virtual(EntityLiving, "getHeldItem", var1, .{})) |var3| {
        GL11.glPushMatrix();
        self.model_biped_main.biped_right_arm.postRender(1.0 / 16.0);
        GL11.glTranslatef(-@as(f32, 1.0 / 16.0), 7.0 / 16.0, 1.0 / 16.0);
        var var4: f32 = undefined;
        if (var3.item_id < 256 and RenderBlocks.renderItemIn3d(oop.virtual(Block, "getRenderType", Block.blocksList[@intCast(var3.item_id)].?, .{}))) {
            var4 = 0.5;
            GL11.glTranslatef(0.0, 3.0 / 16.0, -@as(f32, 5.0 / 16.0));
            var4 *= 12.0 / 16.0;
            GL11.glRotatef(20.0, 1.0, 0.0, 0.0);
            GL11.glRotatef(45.0, 0.0, 1.0, 0.0);
            GL11.glScalef(var4, -var4, var4);
        } else if (oop.virtual(Item, "isFull3D", Item.itemsList[@intCast(var3.item_id)].?, .{})) {
            var4 = 10.0 / 16.0;
            GL11.glTranslatef(0.0, 3.0 / 16.0, 0.0);
            GL11.glScalef(var4, -var4, var4);
            GL11.glRotatef(-100.0, 1.0, 0.0, 0.0);
            GL11.glRotatef(45.0, 0.0, 1.0, 0.0);
        } else {
            var4 = 6.0 / 16.0;
            GL11.glTranslatef(0.25, 3.0 / 16.0, -@as(f32, 3.0 / 16.0));
            GL11.glScalef(var4, var4, var4);
            GL11.glRotatef(60.0, 0.0, 0.0, 1.0);
            GL11.glRotatef(-90.0, 1.0, 0.0, 0.0);
            GL11.glRotatef(20.0, 0.0, 0.0, 1.0);
        }

        self.base.base.render_manager.item_renderer.?.renderItem(var1, var3);
        GL11.glPopMatrix();
    }
}
