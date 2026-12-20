const Entity = @import("../entity/Entity.zig");
const EnumMovingObjectType = @import("EnumMovingObjectType.zig").EnumMovingObjectType;
const Vec3D = @import("Vec3D.zig");

const MovingObjectPosition = @This();

type_of_hit: EnumMovingObjectType,
block_x: i32 = 0,
block_y: i32 = 0,
block_z: i32 = 0,
side_hit: i32 = 0,
// A copy, not the pooled Vec3D: every reader uses it before the pool can be reset.
hit_vec: Vec3D,
entity_hit: ?*Entity = null,

/// java: MovingObjectPosition.<init>(IIIILVec3D;)V
pub fn initTile(x: i32, y: i32, z: i32, side: i32, hit: Vec3D) MovingObjectPosition {
    return .{
        .type_of_hit = .tile,
        .block_x = x,
        .block_y = y,
        .block_z = z,
        .side_hit = side,
        .hit_vec = .createVector(hit.x_coord, hit.y_coord, hit.z_coord),
    };
}

/// java: MovingObjectPosition.<init>(LEntity;)V
pub fn initEntity(entity: *Entity) MovingObjectPosition {
    return .{
        .type_of_hit = .entity,
        .entity_hit = entity,
        .hit_vec = .createVector(entity.pos_x, entity.pos_y, entity.pos_z),
    };
}
