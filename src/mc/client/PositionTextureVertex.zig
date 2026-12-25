const Vec3D = @import("../util/Vec3D.zig");

const PositionTextureVertex = @This();

vector3d: Vec3D,
texture_position_x: f32,
texture_position_y: f32,

/// java: PositionTextureVertex.<init>(FFFFF)V
pub fn init(x: f32, y: f32, z: f32, u: f32, v: f32) PositionTextureVertex {
    return initVec(.createVectorHelper(x, y, z), u, v);
}

/// java: PositionTextureVertex.setTexturePosition(FF)LPositionTextureVertex;
pub fn setTexturePosition(self: PositionTextureVertex, u: f32, v: f32) PositionTextureVertex {
    return initCopy(self, u, v);
}

/// java: PositionTextureVertex.<init>(LPositionTextureVertex;FF)V
pub fn initCopy(other: PositionTextureVertex, u: f32, v: f32) PositionTextureVertex {
    return .{ .vector3d = other.vector3d, .texture_position_x = u, .texture_position_y = v };
}

/// java: PositionTextureVertex.<init>(LVec3D;FF)V
pub fn initVec(vector: Vec3D, u: f32, v: f32) PositionTextureVertex {
    return .{ .vector3d = vector, .texture_position_x = u, .texture_position_y = v };
}
