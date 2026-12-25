const std = @import("std");

const java = @import("java");

const oop = java.oop;

const TileEntity = @import("../block/TileEntity.zig");
const TileEntityMobSpawner = @import("../block/TileEntityMobSpawner.zig");
const Entity = @import("../entity/Entity.zig");
const EntityList = @import("../entity/EntityList.zig");
const Render = @import("Render.zig");
const TileEntitySpecialRenderer = @import("TileEntitySpecialRenderer.zig");

const GL11 = Render.GL11;

const TileEntityMobSpawnerRenderer = @This();

pub const Base = TileEntitySpecialRenderer;

base: TileEntitySpecialRenderer = .{ .kind = .tile_entity_mob_spawner_renderer },
// Owns the map and its keys; the entities live as long as the game does.
gpa: std.mem.Allocator = std.heap.smp_allocator,
entity_hash_map: std.StringHashMapUnmanaged(*Entity) = .empty,

/// java: TileEntityMobSpawnerRenderer.<init>()V
pub fn init() TileEntityMobSpawnerRenderer {
    return .{};
}

/// java: TileEntityMobSpawnerRenderer.renderTileEntityMobSpawner(LTileEntityMobSpawner;DDDF)V
pub fn renderTileEntityMobSpawner(self: *TileEntityMobSpawnerRenderer, var1: *TileEntityMobSpawner, var2: f64, var4: f64, var6: f64, var8: f32) void {
    GL11.glPushMatrix();
    GL11.glTranslatef(@as(f32, @floatCast(var2)) + 0.5, @floatCast(var4), @as(f32, @floatCast(var6)) + 0.5);
    var var9 = self.entity_hash_map.get(var1.getMobID());
    if (var9 == null) {
        // Java passes a null world; no constructor that survives that reads it, and setWorld follows.
        var9 = EntityList.createEntityInWorld(var1.getMobID(), var1.base.world_obj.?);
        if (var9) |made| {
            const key = self.gpa.dupe(u8, var1.getMobID()) catch @panic("OOM");
            self.entity_hash_map.put(self.gpa, key, made) catch @panic("OOM");
        }
    }

    if (var9) |entity| {
        oop.virtual(Entity, "setWorld", entity, .{var1.base.world_obj.?});
        const var10: f32 = 7.0 / 16.0;
        GL11.glTranslatef(0.0, 0.4, 0.0);
        GL11.glRotatef(@as(f32, @floatCast(var1.yaw2 + (var1.yaw - var1.yaw2) * @as(f64, var8))) * 10.0, 0.0, 1.0, 0.0);
        GL11.glRotatef(-30.0, 1.0, 0.0, 0.0);
        GL11.glTranslatef(0.0, -0.4, 0.0);
        GL11.glScalef(var10, var10, var10);
        entity.setLocationAndAngles(var2, var4, var6, 0.0, 0.0);
        Render.RenderManager.instance.renderEntityWithPosYaw(entity, 0.0, 0.0, 0.0, 0.0, var8);
    }

    GL11.glPopMatrix();
}

/// java: TileEntityMobSpawnerRenderer.renderTileEntityAt(LTileEntity;DDDF)V
pub fn renderTileEntityAt(self: *TileEntityMobSpawnerRenderer, var1: *TileEntity, var2: f64, var4: f64, var6: f64, var8: f32) void {
    self.renderTileEntityMobSpawner(oop.cast(TileEntityMobSpawner, var1), var2, var4, var6, var8);
}
