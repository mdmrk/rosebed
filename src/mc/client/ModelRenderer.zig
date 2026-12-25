const std = @import("std");

const GLAllocation = @import("GLAllocation.zig");
const PositionTextureVertex = @import("PositionTextureVertex.zig");
const Tessellator = @import("Tessellator.zig");
const TexturedQuad = @import("TexturedQuad.zig");

const ModelRenderer = @This();

const pi_f: f32 = @floatCast(std.math.pi);

const gl11 = @import("GL11.zig");

pub const GL11 = struct {
    pub const GL_COMPILE: i32 = 4864;

    pub const Call = union(enum) {
        new_list: struct { list: i32, mode: i32 },
        end_list,
        call_list: i32,
        push_matrix,
        pop_matrix,
        translatef: [3]f32,
        rotatef: [4]f32,
        color3f: [3]f32,
    };

    // Receives the calls in place of the GL context.
    pub var sink: ?*const fn (Call) void = null;

    fn emit(call: Call) void {
        const f = sink orelse {
            _ = gl11.dispatch(call);
            return;
        };
        f(call);
    }

    fn glNewList(list: i32, mode: i32) void {
        emit(.{ .new_list = .{ .list = list, .mode = mode } });
    }
    fn glEndList() void {
        emit(.end_list);
    }
    fn glCallList(list: i32) void {
        emit(.{ .call_list = list });
    }
    fn glPushMatrix() void {
        emit(.push_matrix);
    }
    fn glPopMatrix() void {
        emit(.pop_matrix);
    }
    fn glTranslatef(x: f32, y: f32, z: f32) void {
        emit(.{ .translatef = .{ x, y, z } });
    }
    fn glRotatef(angle: f32, x: f32, y: f32, z: f32) void {
        emit(.{ .rotatef = .{ angle, x, y, z } });
    }
    pub fn glColor3f(r: f32, g: f32, b: f32) void {
        emit(.{ .color3f = .{ r, g, b } });
    }
};

// Only for the display list names GLAllocation keeps.
gpa: std.mem.Allocator,
corners: ?[8]PositionTextureVertex = null,
faces: ?[6]TexturedQuad = null,
texture_offset_x: i32,
texture_offset_y: i32,
rotation_point_x: f32 = 0,
rotation_point_y: f32 = 0,
rotation_point_z: f32 = 0,
rotate_angle_x: f32 = 0,
rotate_angle_y: f32 = 0,
rotate_angle_z: f32 = 0,
compiled: bool = false,
display_list: i32 = 0,
mirror: bool = false,
show_model: bool = true,
field_1402_i: bool = false,

/// java: ModelRenderer.<init>(II)V
pub fn init(gpa: std.mem.Allocator, u: i32, v: i32) ModelRenderer {
    return .{ .gpa = gpa, .texture_offset_x = u, .texture_offset_y = v };
}

/// java: ModelRenderer.addBox(FFFIII)V
pub fn addBox(self: *ModelRenderer, var1: f32, var2: f32, var3: f32, var4: i32, var5: i32, var6: i32) void {
    self.addBoxExpanded(var1, var2, var3, var4, var5, var6, 0.0);
}

/// java: ModelRenderer.addBox(FFFIIIF)V
pub fn addBoxExpanded(self: *ModelRenderer, x_in: f32, y_in: f32, z_in: f32, var4: i32, var5: i32, var6: i32, var7: f32) void {
    var var1 = x_in;
    var var2 = y_in;
    var var3 = z_in;
    var var8 = var1 + @as(f32, @floatFromInt(var4));
    var var9 = var2 + @as(f32, @floatFromInt(var5));
    var var10 = var3 + @as(f32, @floatFromInt(var6));
    var1 -= var7;
    var2 -= var7;
    var3 -= var7;
    var8 += var7;
    var9 += var7;
    var10 += var7;
    if (self.mirror) {
        const var11 = var8;
        var8 = var1;
        var1 = var11;
    }

    const var20: PositionTextureVertex = .init(var1, var2, var3, 0.0, 0.0);
    const var12: PositionTextureVertex = .init(var8, var2, var3, 0.0, 8.0);
    const var13: PositionTextureVertex = .init(var8, var9, var3, 8.0, 8.0);
    const var14: PositionTextureVertex = .init(var1, var9, var3, 8.0, 0.0);
    const var15: PositionTextureVertex = .init(var1, var2, var10, 0.0, 0.0);
    const var16: PositionTextureVertex = .init(var8, var2, var10, 0.0, 8.0);
    const var17: PositionTextureVertex = .init(var8, var9, var10, 8.0, 8.0);
    const var18: PositionTextureVertex = .init(var1, var9, var10, 8.0, 0.0);
    self.corners = .{ var20, var12, var13, var14, var15, var16, var17, var18 };
    const u = self.texture_offset_x;
    const v = self.texture_offset_y;
    self.faces = .{
        .initMapped(.{ var16, var12, var13, var17 }, u +% var6 +% var4, v +% var6, u +% var6 +% var4 +% var6, v +% var6 +% var5),
        .initMapped(.{ var20, var15, var18, var14 }, u +% 0, v +% var6, u +% var6, v +% var6 +% var5),
        .initMapped(.{ var16, var15, var20, var12 }, u +% var6, v +% 0, u +% var6 +% var4, v +% var6),
        .initMapped(.{ var13, var14, var18, var17 }, u +% var6 +% var4, v +% 0, u +% var6 +% var4 +% var4, v +% var6),
        .initMapped(.{ var12, var20, var14, var13 }, u +% var6, v +% var6, u +% var6 +% var4, v +% var6 +% var5),
        .initMapped(.{ var15, var16, var17, var18 }, u +% var6 +% var4 +% var6, v +% var6, u +% var6 +% var4 +% var6 +% var4, v +% var6 +% var5),
    };
    if (self.mirror) {
        for (&self.faces.?) |*face| face.flipFace();
    }
}

/// java: ModelRenderer.setRotationPoint(FFF)V
pub fn setRotationPoint(self: *ModelRenderer, x: f32, y: f32, z: f32) void {
    self.rotation_point_x = x;
    self.rotation_point_y = y;
    self.rotation_point_z = z;
}

/// java: ModelRenderer.render(F)V
pub fn render(self: *ModelRenderer, var1: f32) void {
    if (!self.field_1402_i) {
        if (self.show_model) {
            if (!self.compiled) {
                self.compileDisplayList(var1);
            }

            if (self.rotate_angle_x == 0.0 and self.rotate_angle_y == 0.0 and self.rotate_angle_z == 0.0) {
                if (self.rotation_point_x == 0.0 and self.rotation_point_y == 0.0 and self.rotation_point_z == 0.0) {
                    GL11.glCallList(self.display_list);
                } else {
                    GL11.glTranslatef(self.rotation_point_x * var1, self.rotation_point_y * var1, self.rotation_point_z * var1);
                    GL11.glCallList(self.display_list);
                    GL11.glTranslatef(-self.rotation_point_x * var1, -self.rotation_point_y * var1, -self.rotation_point_z * var1);
                }
            } else {
                GL11.glPushMatrix();
                GL11.glTranslatef(self.rotation_point_x * var1, self.rotation_point_y * var1, self.rotation_point_z * var1);
                if (self.rotate_angle_z != 0.0) {
                    GL11.glRotatef(self.rotate_angle_z * (@as(f32, 180.0) / pi_f), 0.0, 0.0, 1.0);
                }

                if (self.rotate_angle_y != 0.0) {
                    GL11.glRotatef(self.rotate_angle_y * (@as(f32, 180.0) / pi_f), 0.0, 1.0, 0.0);
                }

                if (self.rotate_angle_x != 0.0) {
                    GL11.glRotatef(self.rotate_angle_x * (@as(f32, 180.0) / pi_f), 1.0, 0.0, 0.0);
                }

                GL11.glCallList(self.display_list);
                GL11.glPopMatrix();
            }
        }
    }
}

/// java: ModelRenderer.renderWithRotation(F)V
pub fn renderWithRotation(self: *ModelRenderer, var1: f32) void {
    if (!self.field_1402_i) {
        if (self.show_model) {
            if (!self.compiled) {
                self.compileDisplayList(var1);
            }

            GL11.glPushMatrix();
            GL11.glTranslatef(self.rotation_point_x * var1, self.rotation_point_y * var1, self.rotation_point_z * var1);
            if (self.rotate_angle_y != 0.0) {
                GL11.glRotatef(self.rotate_angle_y * (@as(f32, 180.0) / pi_f), 0.0, 1.0, 0.0);
            }

            if (self.rotate_angle_x != 0.0) {
                GL11.glRotatef(self.rotate_angle_x * (@as(f32, 180.0) / pi_f), 1.0, 0.0, 0.0);
            }

            if (self.rotate_angle_z != 0.0) {
                GL11.glRotatef(self.rotate_angle_z * (@as(f32, 180.0) / pi_f), 0.0, 0.0, 1.0);
            }

            GL11.glCallList(self.display_list);
            GL11.glPopMatrix();
        }
    }
}

/// java: ModelRenderer.postRender(F)V
pub fn postRender(self: *ModelRenderer, var1: f32) void {
    if (!self.field_1402_i) {
        if (self.show_model) {
            if (!self.compiled) {
                self.compileDisplayList(var1);
            }

            if (self.rotate_angle_x == 0.0 and self.rotate_angle_y == 0.0 and self.rotate_angle_z == 0.0) {
                if (self.rotation_point_x != 0.0 or self.rotation_point_y != 0.0 or self.rotation_point_z != 0.0) {
                    GL11.glTranslatef(self.rotation_point_x * var1, self.rotation_point_y * var1, self.rotation_point_z * var1);
                }
            } else {
                GL11.glTranslatef(self.rotation_point_x * var1, self.rotation_point_y * var1, self.rotation_point_z * var1);
                if (self.rotate_angle_z != 0.0) {
                    GL11.glRotatef(self.rotate_angle_z * (@as(f32, 180.0) / pi_f), 0.0, 0.0, 1.0);
                }

                if (self.rotate_angle_y != 0.0) {
                    GL11.glRotatef(self.rotate_angle_y * (@as(f32, 180.0) / pi_f), 0.0, 1.0, 0.0);
                }

                if (self.rotate_angle_x != 0.0) {
                    GL11.glRotatef(self.rotate_angle_x * (@as(f32, 180.0) / pi_f), 1.0, 0.0, 0.0);
                }
            }
        }
    }
}

/// java: ModelRenderer.compileDisplayList(F)V
fn compileDisplayList(self: *ModelRenderer, var1: f32) void {
    self.display_list = GLAllocation.generateDisplayLists(self.gpa, 1) catch @panic("OOM");
    GL11.glNewList(self.display_list, GL11.GL_COMPILE);
    const tessellator = &Tessellator.instance;

    for (&self.faces.?) |*face| face.draw(tessellator, var1);

    GL11.glEndList();
    self.compiled = true;
}
