const std = @import("std");

const PositionTextureVertex = @import("PositionTextureVertex.zig");
const Tessellator = @import("Tessellator.zig");

const TexturedQuad = @This();

// Every quad of the game has four vertices.
vertex_positions: [4]PositionTextureVertex,
n_vertices: i32 = 0,
invert_normal: bool = false,

/// java: TexturedQuad.<init>([LPositionTextureVertex;)V
pub fn init(vertices: [4]PositionTextureVertex) TexturedQuad {
    return .{ .vertex_positions = vertices, .n_vertices = vertices.len };
}

/// java: TexturedQuad.<init>([LPositionTextureVertex;IIII)V
pub fn initMapped(vertices: [4]PositionTextureVertex, var2: i32, var3: i32, var4: i32, var5: i32) TexturedQuad {
    var self = init(vertices);
    const var6: f32 = 0.0015625;
    const var7: f32 = 0.003125;
    const left = @as(f32, @floatFromInt(var2)) / 64.0;
    const top = @as(f32, @floatFromInt(var3)) / 32.0;
    const right = @as(f32, @floatFromInt(var4)) / 64.0;
    const bottom = @as(f32, @floatFromInt(var5)) / 32.0;
    const p = &self.vertex_positions;
    p[0] = p[0].setTexturePosition(right - var6, top + var7);
    p[1] = p[1].setTexturePosition(left + var6, top + var7);
    p[2] = p[2].setTexturePosition(left + var6, bottom - var7);
    p[3] = p[3].setTexturePosition(right - var6, bottom - var7);
    return self;
}

/// java: TexturedQuad.flipFace()V
pub fn flipFace(self: *TexturedQuad) void {
    std.mem.reverse(PositionTextureVertex, &self.vertex_positions);
}

/// java: TexturedQuad.draw(LTessellator;F)V
pub fn draw(self: *const TexturedQuad, var1: *Tessellator, var2: f32) void {
    const p = &self.vertex_positions;
    const var3 = p[1].vector3d.subtract(p[0].vector3d);
    const var4 = p[1].vector3d.subtract(p[2].vector3d);
    const var5 = var4.crossProduct(var3).normalize();
    var1.startDrawingQuads();
    const nx: f32 = @floatCast(var5.x_coord);
    const ny: f32 = @floatCast(var5.y_coord);
    const nz: f32 = @floatCast(var5.z_coord);
    if (self.invert_normal) {
        var1.setNormal(-nx, -ny, -nz);
    } else {
        var1.setNormal(nx, ny, nz);
    }

    for (p) |var7| {
        const x: f32 = @floatCast(var7.vector3d.x_coord);
        const y: f32 = @floatCast(var7.vector3d.y_coord);
        const z: f32 = @floatCast(var7.vector3d.z_coord);
        var1.addVertexWithUV(x * var2, y * var2, z * var2, var7.texture_position_x, var7.texture_position_y);
    }

    var1.draw();
}
