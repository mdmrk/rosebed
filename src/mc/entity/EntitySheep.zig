const java = @import("java");
const oop = java.oop;

const Blocks = @import("../block/Blocks.zig");
const Items = @import("../item/Items.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityAnimal = @import("EntityAnimal.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityPlayer = @import("EntityPlayer.zig");

const EntitySheep = @This();

pub const Base = EntityAnimal;

base: EntityAnimal = .{},

/// java: EntitySheep.<clinit>()V
pub const fleeceColorTable = [16][3]f32{
    .{ 1.0, 1.0, 1.0 }, .{ 0.95, 0.7, 0.2 }, .{ 0.9, 0.5, 0.85 }, .{ 0.6, 0.7, 0.95 },
    .{ 0.9, 0.9, 0.2 }, .{ 0.5, 0.8, 0.1 },  .{ 0.95, 0.7, 0.8 }, .{ 0.3, 0.3, 0.3 },
    .{ 0.6, 0.6, 0.6 }, .{ 0.3, 0.6, 0.7 },  .{ 0.7, 0.4, 0.9 },  .{ 0.2, 0.4, 0.8 },
    .{ 0.5, 0.4, 0.3 }, .{ 0.4, 0.5, 0.2 },  .{ 0.8, 0.3, 0.3 },  .{ 0.1, 0.1, 0.1 },
};

/// java: EntitySheep.<init>(LWorld;)V
pub fn init(world: *World) *EntitySheep {
    const self = world.gpa.create(EntitySheep) catch @panic("OOM");
    self.* = .{};
    self.base.init(.sheep, world);
    const living = oop.cast(EntityLiving, self);
    living.texture = "/mob/sheep.png";
    oop.virtual(Entity, "setSize", &living.base, .{ 0.9, 1.3 });
    return self;
}

pub fn destroy(self: *EntitySheep) void {
    const gpa = oop.cast(Entity, self).gpa;
    self.base.base.deinit();
    gpa.destroy(self);
}

/// java: EntitySheep.entityInit()V
pub fn entityInit(self: *EntitySheep) void {
    oop.super(EntitySheep, "entityInit", self, .{});
    const e = oop.cast(Entity, self);
    e.data_watcher.addObject(e.gpa, 16, .{ .byte = 0 }) catch @panic("OOM");
}

/// java: EntitySheep.attackEntityFrom(LEntity;I)Z
pub fn attackEntityFrom(self: *EntitySheep, attacker: ?*Entity, damage: i32) bool {
    return oop.super(EntitySheep, "attackEntityFrom", self, .{ attacker, damage });
}

/// java: EntitySheep.dropFewItems()V
pub fn dropFewItems(self: *EntitySheep) void {
    if (!self.getSheared()) {
        _ = oop.cast(Entity, self).entityDropItem(.init(Blocks.id.cloth, 1, self.getFleeceColor()), 0.0);
    }
}

/// java: EntitySheep.getDropItemId()I
pub fn getDropItemId(_: *EntitySheep) i32 {
    return Blocks.id.cloth;
}

/// java: EntitySheep.interact(LEntityPlayer;)Z
pub fn interact(self: *EntitySheep, player: *EntityPlayer) bool {
    const held = player.inventory.getCurrentItem();
    if (held != null and held.?.item_id == Items.id.shears and !self.getSheared()) {
        const e = oop.cast(Entity, self);
        if (!e.world_obj.?.multiplayer_world) {
            self.setSheared(true);
            const count = 2 + e.rand.nextIntBound(3);

            var i: i32 = 0;
            while (i < count) : (i += 1) {
                const item = e.entityDropItem(.init(Blocks.id.cloth, 1, self.getFleeceColor()), 1.0);
                const drop = oop.cast(Entity, item);
                drop.motion_y += @as(f64, e.rand.nextFloat() * 0.05);
                const x1 = e.rand.nextFloat();
                const x2 = e.rand.nextFloat();
                drop.motion_x += @as(f64, (x1 - x2) * 0.1);
                const z1 = e.rand.nextFloat();
                const z2 = e.rand.nextFloat();
                drop.motion_z += @as(f64, (z1 - z2) * 0.1);
            }
        }

        held.?.damageItem(1, oop.cast(Entity, player));
    }

    return false;
}

/// java: EntitySheep.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntitySheep, tag: *NBTTagCompound) void {
    oop.super(EntitySheep, "writeEntityToNBT", self, .{tag});
    tag.setBoolean("Sheared", self.getSheared()) catch @panic("OOM");
    tag.setByte("Color", java.int.i2b(self.getFleeceColor())) catch @panic("OOM");
}

/// java: EntitySheep.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntitySheep, tag: *NBTTagCompound) void {
    oop.super(EntitySheep, "readEntityFromNBT", self, .{tag});
    self.setSheared(tag.getBoolean("Sheared"));
    self.setFleeceColor(tag.getByte("Color"));
}

/// java: EntitySheep.getLivingSound()Ljava/lang/String;
pub fn getLivingSound(_: *EntitySheep) ?[]const u8 {
    return "mob.sheep";
}

/// java: EntitySheep.getHurtSound()Ljava/lang/String;
pub fn getHurtSound(_: *EntitySheep) ?[]const u8 {
    return "mob.sheep";
}

/// java: EntitySheep.getDeathSound()Ljava/lang/String;
pub fn getDeathSound(_: *EntitySheep) ?[]const u8 {
    return "mob.sheep";
}

fn wool(self: *EntitySheep) i32 {
    return oop.cast(Entity, self).data_watcher.getWatchableObjectByte(16);
}

fn setWool(self: *EntitySheep, value: i32) void {
    const e = oop.cast(Entity, self);
    e.data_watcher.updateObject(e.gpa, 16, .{ .byte = java.int.i2b(value) }) catch @panic("OOM");
}

/// java: EntitySheep.getFleeceColor()I
pub fn getFleeceColor(self: *EntitySheep) i32 {
    return self.wool() & 15;
}

/// java: EntitySheep.setFleeceColor(I)V
pub fn setFleeceColor(self: *EntitySheep, color: i32) void {
    const value = self.wool();
    self.setWool((value & 240) | (color & 15));
}

/// java: EntitySheep.getSheared()Z
pub fn getSheared(self: *EntitySheep) bool {
    return (self.wool() & 16) != 0;
}

/// java: EntitySheep.setSheared(Z)V
pub fn setSheared(self: *EntitySheep, sheared: bool) void {
    const value = self.wool();
    if (sheared) {
        self.setWool(value | 16);
    } else {
        self.setWool(value & -17);
    }
}

/// java: EntitySheep.getRandomFleeceColor(Ljava/util/Random;)I
pub fn getRandomFleeceColor(rand: *java.Random) i32 {
    const n = rand.nextIntBound(100);
    return if (n < 5) 15 else if (n < 10) 7 else if (n < 15) 8 else if (n < 18) 12 else if (rand.nextIntBound(500) == 0) 6 else 0;
}
