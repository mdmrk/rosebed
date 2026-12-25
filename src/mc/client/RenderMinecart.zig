const std = @import("std");

const java = @import("java");

const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Entity = @import("../entity/Entity.zig");
const EntityMinecart = @import("../entity/EntityMinecart.zig");
const MathHelper = @import("../util/MathHelper.zig");
const ModelMinecart = @import("ModelMinecart.zig");
const Render = @import("Render.zig");
const RenderBlocks = @import("RenderBlocks.zig");

const GL11 = Render.GL11;

const RenderMinecart = @This();

pub const Base = Render;

base: Render,
model_minecart: ModelMinecart,

/// java: RenderMinecart.<init>()V
pub fn init(gpa: std.mem.Allocator) RenderMinecart {
    var self: RenderMinecart = .{ .base = .init(), .model_minecart = undefined };
    self.base.kind = .render_minecart;
    self.base.shadow_size = 0.5;
    self.model_minecart = .init(gpa);
    return self;
}

/// java: RenderMinecart.func_152_a(LEntityMinecart;DDDFF)V
pub fn func_152_a(self: *RenderMinecart, var1: *EntityMinecart, x: f64, y: f64, z: f64, yaw: f32, var9: f32) void {
    var var2 = x;
    var var4 = y;
    var var6 = z;
    var var8 = yaw;
    const e = &var1.base;
    GL11.glPushMatrix();
    const var10 = e.last_tick_pos_x + (e.pos_x - e.last_tick_pos_x) * @as(f64, var9);
    const var12 = e.last_tick_pos_y + (e.pos_y - e.last_tick_pos_y) * @as(f64, var9);
    const var14 = e.last_tick_pos_z + (e.pos_z - e.last_tick_pos_z) * @as(f64, var9);
    const var16: f64 = @as(f32, 0.3);
    const found = var1.func_514_g(var10, var12, var14);
    var var19 = e.prev_rotation_pitch + (e.rotation_pitch - e.prev_rotation_pitch) * var9;
    if (found) |var18| {
        const var20 = var1.func_515_a(var10, var12, var14, var16) orelse var18;
        const var21 = var1.func_515_a(var10, var12, var14, -var16) orelse var18;

        var2 += var18.x_coord - var10;
        var4 += (var20.y_coord + var21.y_coord) / 2.0 - var12;
        var6 += var18.z_coord - var14;
        var var22 = var21.addVector(-var20.x_coord, -var20.y_coord, -var20.z_coord);
        if (var22.lengthVector() != 0.0) {
            var22 = var22.normalize();
            var8 = @floatCast(java.StrictMath.atan2(var22.z_coord, var22.x_coord) * 180.0 / std.math.pi);
            var19 = @floatCast(java.StrictMath.atan(var22.y_coord) * 73.0);
        }
    }

    GL11.glTranslatef(@floatCast(var2), @floatCast(var4), @floatCast(var6));
    GL11.glRotatef(180.0 - var8, 0.0, 1.0, 0.0);
    GL11.glRotatef(-var19, 0.0, 0.0, 1.0);
    const var23 = @as(f32, @floatFromInt(var1.minecart_time_since_hit)) - var9;
    var var24 = @as(f32, @floatFromInt(var1.minecart_current_damage)) - var9;
    if (var24 < 0.0) {
        var24 = 0.0;
    }

    if (var23 > 0.0) {
        GL11.glRotatef(MathHelper.sin(var23) * var23 * var24 / 10.0 * @as(f32, @floatFromInt(var1.minecart_rock_direction)), 1.0, 0.0, 0.0);
    }

    if (var1.minecart_type != 0) {
        self.base.loadTexture("/terrain.png");
        const var25: f32 = 12.0 / 16.0;
        GL11.glScalef(var25, var25, var25);
        GL11.glTranslatef(0.0, 5.0 / 16.0, 0.0);
        GL11.glRotatef(90.0, 0.0, 1.0, 0.0);
        if (var1.minecart_type == 1) {
            var blocks = RenderBlocks.initEmpty();
            blocks.renderBlockOnInventory(Block.blocksList[Blocks.id.chest].?, 0, oop.virtual(Entity, "getEntityBrightness", e, .{var9}));
        } else if (var1.minecart_type == 2) {
            var blocks = RenderBlocks.initEmpty();
            blocks.renderBlockOnInventory(Block.blocksList[Blocks.id.stoneOvenIdle].?, 0, oop.virtual(Entity, "getEntityBrightness", e, .{var9}));
        }

        GL11.glRotatef(-90.0, 0.0, 1.0, 0.0);
        GL11.glTranslatef(0.0, -@as(f32, 5.0 / 16.0), 0.0);
        GL11.glScalef(1.0 / var25, 1.0 / var25, 1.0 / var25);
    }

    self.base.loadTexture("/item/cart.png");
    GL11.glScalef(-1.0, -1.0, 1.0);
    self.model_minecart.render(0.0, 0.0, -0.1, 0.0, 0.0, 1.0 / 16.0);
    GL11.glPopMatrix();
}

/// java: RenderMinecart.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderMinecart, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.func_152_a(oop.cast(EntityMinecart, var1), var2, var4, var6, var8, var9);
}
