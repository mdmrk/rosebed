const std = @import("std");

const java = @import("java");
const oop = java.oop;

const EntityList = @import("../entity/EntityList.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const TileEntity = @import("TileEntity.zig");

const TileEntityMobSpawner = @This();

pub const Base = TileEntity;

base: TileEntity,
// Stands in for the garbage collector: mob ids are copied with it and never freed.
gpa: std.mem.Allocator,
delay: i32 = -1,
mob_id: []const u8 = "Pig",
yaw: f64 = 0,
yaw2: f64 = 0.0,

/// java: TileEntityMobSpawner.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*TileEntityMobSpawner {
    const self = try gpa.create(TileEntityMobSpawner);
    self.* = .{ .base = .init(), .gpa = gpa };
    self.base.kind = .mob_spawner;
    self.delay = 20;
    return self;
}

/// java: TileEntityMobSpawner.getMobID()Ljava/lang/String; (client only)
pub fn getMobID(self: *const TileEntityMobSpawner) []const u8 {
    return self.mob_id;
}

/// java: TileEntityMobSpawner.setMobID(Ljava/lang/String;)V
pub fn setMobID(self: *TileEntityMobSpawner, var1: []const u8) void {
    self.mob_id = self.gpa.dupe(u8, var1) catch @panic("OOM");
}

/// java: TileEntityMobSpawner.anyPlayerInRange()Z
pub fn anyPlayerInRange(self: *TileEntityMobSpawner) bool {
    return self.base.world_obj.?.getClosestPlayer(
        @as(f64, @floatFromInt(self.base.x_coord)) + 0.5,
        @as(f64, @floatFromInt(self.base.y_coord)) + 0.5,
        @as(f64, @floatFromInt(self.base.z_coord)) + 0.5,
        16.0,
    ) != null;
}

/// java: TileEntityMobSpawner.updateEntity()V
pub fn updateEntity(self: *TileEntityMobSpawner) void {
    self.yaw2 = self.yaw;
    if (self.anyPlayerInRange()) {
        const world = self.base.world_obj.?;
        const x = self.base.x_coord;
        const y = self.base.y_coord;
        const z = self.base.z_coord;
        var var1: f64 = @as(f32, @floatFromInt(x)) + world.rand.nextFloat();
        var var3: f64 = @as(f32, @floatFromInt(y)) + world.rand.nextFloat();
        var var5: f64 = @as(f32, @floatFromInt(z)) + world.rand.nextFloat();
        world.spawnParticle("smoke", var1, var3, var5, 0.0, 0.0, 0.0);
        world.spawnParticle("flame", var1, var3, var5, 0.0, 0.0, 0.0);

        self.yaw += @as(f32, 1000.0) / (@as(f32, @floatFromInt(self.delay)) + 200.0);
        while (self.yaw > 360.0) : (self.yaw2 -= 360.0) {
            self.yaw -= 360.0;
        }

        if (!world.isMultiplayerWorld()) {
            if (self.delay == -1) {
                self.updateDelay();
            }

            if (self.delay > 0) {
                self.delay -= 1;
                return;
            }

            const var7: i8 = 4;

            var var8: i32 = 0;
            while (var8 < var7) : (var8 += 1) {
                const entity = EntityList.createEntityInWorld(self.mob_id, world) orelse return;
                const var9 = oop.cast(EntityLiving, entity);

                const box = AxisAlignedBB.getBoundingBoxFromPool(
                    @floatFromInt(x),
                    @floatFromInt(y),
                    @floatFromInt(z),
                    @floatFromInt(x +% 1),
                    @floatFromInt(y +% 1),
                    @floatFromInt(z +% 1),
                ).expand(8.0, 4.0, 8.0);
                const var10 = switch (entity.kind) {
                    inline else => |k| count: {
                        const same = world.getEntitiesWithinAABB(k.Type(), box);
                        defer world.gpa.free(same);
                        break :count same.len;
                    },
                };
                if (var10 >= 6) {
                    self.updateDelay();
                    return;
                }

                const first_x = world.rand.nextDouble();
                const var11 = @as(f64, @floatFromInt(x)) + (first_x - world.rand.nextDouble()) * 4.0;
                const var13: f64 = @floatFromInt(y +% world.rand.nextIntBound(3) -% 1);
                const first_z = world.rand.nextDouble();
                const var15 = @as(f64, @floatFromInt(z)) + (first_z - world.rand.nextDouble()) * 4.0;
                var9.base.setLocationAndAngles(var11, var13, var15, world.rand.nextFloat() * 360.0, 0.0);
                if (oop.virtual(EntityLiving, "getCanSpawnHere", var9, .{})) {
                    _ = world.entityJoinedWorld(entity);

                    var var17: i32 = 0;
                    while (var17 < 20) : (var17 += 1) {
                        var1 = @as(f64, @floatFromInt(x)) + 0.5 + (@as(f64, world.rand.nextFloat()) - 0.5) * 2.0;
                        var3 = @as(f64, @floatFromInt(y)) + 0.5 + (@as(f64, world.rand.nextFloat()) - 0.5) * 2.0;
                        var5 = @as(f64, @floatFromInt(z)) + 0.5 + (@as(f64, world.rand.nextFloat()) - 0.5) * 2.0;
                        world.spawnParticle("smoke", var1, var3, var5, 0.0, 0.0, 0.0);
                        world.spawnParticle("flame", var1, var3, var5, 0.0, 0.0, 0.0);
                    }

                    var9.spawnExplosionParticle();
                    self.updateDelay();
                }
            }
        }

        oop.super(TileEntityMobSpawner, "updateEntity", self, .{});
    }
}

/// java: TileEntityMobSpawner.updateDelay()V
pub fn updateDelay(self: *TileEntityMobSpawner) void {
    self.delay = 200 + self.base.world_obj.?.rand.nextIntBound(600);
}

/// java: TileEntityMobSpawner.readFromNBT(LNBTTagCompound;)V
pub fn readFromNBT(self: *TileEntityMobSpawner, var1: *NBTTagCompound) void {
    self.base.readFromNBT(var1);
    self.setMobID(var1.getString("EntityId"));
    self.delay = var1.getShort("Delay");
}

/// java: TileEntityMobSpawner.writeToNBT(LNBTTagCompound;)V
pub fn writeToNBT(self: *TileEntityMobSpawner, var1: *NBTTagCompound) void {
    self.base.writeToNBT(var1);
    var1.setString("EntityId", self.mob_id) catch @panic("OOM");
    var1.setShort("Delay", java.int.i2s(self.delay)) catch @panic("OOM");
}
