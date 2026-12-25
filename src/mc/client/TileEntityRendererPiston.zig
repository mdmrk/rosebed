const java = @import("java");

const oop = java.oop;

const Block = @import("../block/Block.zig");
const BlockPistonBase = @import("../block/BlockPistonBase.zig");
const BlockPistonExtension = @import("../block/BlockPistonExtension.zig");
const Blocks = @import("../block/Blocks.zig");
const TileEntity = @import("../block/TileEntity.zig");
const TileEntityPiston = @import("../block/TileEntityPiston.zig");
const World = @import("../world/World.zig");
const Minecraft = @import("Minecraft.zig");
const Render = @import("Render.zig");
const RenderBlocks = @import("RenderBlocks.zig");
const RenderHelper = @import("RenderHelper.zig");
const Tessellator = @import("Tessellator.zig");
const TileEntitySpecialRenderer = @import("TileEntitySpecialRenderer.zig");

const GL11 = Render.GL11;

const TileEntityRendererPiston = @This();

pub const Base = TileEntitySpecialRenderer;

base: TileEntitySpecialRenderer = .{ .kind = .tile_entity_renderer_piston },
field_31071_b: ?RenderBlocks = null,

/// java: TileEntityRendererPiston.<init>()V
pub fn init() TileEntityRendererPiston {
    return .{};
}

fn float(v: i32) f32 {
    return @floatFromInt(v);
}

/// java: TileEntityRendererPiston.func_31070_a(LTileEntityPiston;DDDF)V
pub fn func_31070_a(self: *TileEntityRendererPiston, var1: *TileEntityPiston, var2: f64, var4: f64, var6: f64, var8: f32) void {
    const stored = Block.blocksList[@intCast(var1.getStoredBlockID())];
    if (stored) |var9| {
        if (var1.func_31008_a(var8) < 1.0) {
            const var10 = &Tessellator.instance;
            self.base.bindTextureByName("/terrain.png");
            RenderHelper.disableStandardItemLighting();
            GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
            GL11.glEnable(GL11.GL_BLEND);
            GL11.glDisable(GL11.GL_CULL_FACE);
            if (Minecraft.isAmbientOcclusionEnabled()) {
                GL11.glShadeModel(GL11.GL_SMOOTH);
            } else {
                GL11.glShadeModel(GL11.GL_FLAT);
            }

            const x = var1.base.x_coord;
            const y = var1.base.y_coord;
            const z = var1.base.z_coord;
            const render_blocks = &self.field_31071_b.?;
            const extension = Block.blocksList[@intCast(Blocks.id.pistonExtension)].?;

            var10.startDrawingQuads();
            var10.setTranslationD(
                @as(f32, @floatCast(var2)) - float(x) + var1.func_31017_b(var8),
                @as(f32, @floatCast(var4)) - float(y) + var1.func_31014_c(var8),
                @as(f32, @floatCast(var6)) - float(z) + var1.func_31013_d(var8),
            );
            var10.setColorOpaque(1, 1, 1);
            if (var9 == extension and var1.func_31008_a(var8) < 0.5) {
                render_blocks.func_31079_a(var9, x, y, z, false);
            } else if (var1.func_31012_k() and !var1.func_31015_b()) {
                const head = oop.cast(BlockPistonExtension, extension);
                head.setField31053A(oop.cast(BlockPistonBase, var9).func_31040_i());
                render_blocks.func_31079_a(extension, x, y, z, var1.func_31008_a(var8) < 0.5);
                head.resetField31053A();
                var10.setTranslationD(
                    @as(f32, @floatCast(var2)) - float(x),
                    @as(f32, @floatCast(var4)) - float(y),
                    @as(f32, @floatCast(var6)) - float(z),
                );
                render_blocks.func_31078_d(var9, x, y, z);
            } else {
                render_blocks.func_31075_a(var9, x, y, z);
            }

            var10.setTranslationD(0.0, 0.0, 0.0);
            var10.draw();
            RenderHelper.enableStandardItemLighting();
        }
    }
}

/// java: TileEntityRendererPiston.func_31069_a(LWorld;)V
pub fn func_31069_a(self: *TileEntityRendererPiston, var1: ?*World) void {
    self.field_31071_b = if (var1) |world| RenderBlocks.init(world.blockAccess()) else RenderBlocks.initEmpty();
}

/// java: TileEntityRendererPiston.renderTileEntityAt(LTileEntity;DDDF)V
pub fn renderTileEntityAt(self: *TileEntityRendererPiston, var1: *TileEntity, var2: f64, var4: f64, var6: f64, var8: f32) void {
    self.func_31070_a(oop.cast(TileEntityPiston, var1), var2, var4, var6, var8);
}
