const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityLiving = @import("EntityLiving.zig");

const EntityFlying = @This();

pub const Base = EntityLiving;

base: EntityLiving = .{},

/// java: EntityFlying.<init>(LWorld;)V
pub fn init(self: *EntityFlying, kind: Entity.Kind, world: ?*World) void {
    self.base.init(kind, world);
}

/// java: EntityFlying.fall(F)V
pub fn fall(_: *EntityFlying, _: f32) void {}

// The friction of the block under the feet, or that of air.
fn friction(e: *Entity) f32 {
    var result: f32 = 0.91;
    if (e.on_ground) {
        result = @as(f32, 546.0) * 0.1 * 0.1 * 0.1;
        const id = e.world_obj.?.getBlockId(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.bounding_box.min_y) -% 1, MathHelper.floorDouble(e.pos_z));
        if (id > 0) {
            result = Block.blocksList[@intCast(id)].?.slipperiness * 0.91;
        }
    }
    return result;
}

fn move(e: *Entity) void {
    oop.virtual(Entity, "moveEntity", e, .{ e.motion_x, e.motion_y, e.motion_z });
}

/// java: EntityFlying.moveEntityWithHeading(FF)V
pub fn moveEntityWithHeading(self: *EntityFlying, strafe: f32, forward: f32) void {
    const living = &self.base;
    const e = &living.base;
    if (oop.virtual(Entity, "isInWater", e, .{})) {
        e.moveFlying(strafe, forward, 0.02);
        move(e);
        e.motion_x *= @as(f64, @as(f32, 0.8));
        e.motion_y *= @as(f64, @as(f32, 0.8));
        e.motion_z *= @as(f64, @as(f32, 0.8));
    } else if (oop.virtual(Entity, "handleLavaMovement", e, .{})) {
        e.moveFlying(strafe, forward, 0.02);
        move(e);
        e.motion_x *= 0.5;
        e.motion_y *= 0.5;
        e.motion_z *= 0.5;
    } else {
        var drag = friction(e);
        const grip = @as(f32, 0.16277136) / (drag * drag * drag);
        e.moveFlying(strafe, forward, if (e.on_ground) @as(f32, 0.1) * grip else 0.02);
        drag = friction(e);
        move(e);
        e.motion_x *= @as(f64, drag);
        e.motion_y *= @as(f64, drag);
        e.motion_z *= @as(f64, drag);
    }

    living.field_705_q = living.field_704_r;
    const dx = e.pos_x - e.prev_pos_x;
    const dz = e.pos_z - e.prev_pos_z;
    var swing = MathHelper.sqrtDouble(dx * dx + dz * dz) * 4.0;
    if (swing > 1.0) {
        swing = 1.0;
    }

    living.field_704_r += (swing - living.field_704_r) * 0.4;
    living.field_703_s += living.field_704_r;
}

/// java: EntityFlying.isOnLadder()Z
pub fn isOnLadder(_: *EntityFlying) bool {
    return false;
}
