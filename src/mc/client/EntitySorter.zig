const int = @import("java").int;

const Entity = @import("../entity/Entity.zig");
const WorldRenderer = @import("Minecraft.zig").WorldRenderer;

const EntitySorter = @This();

field_30008_a: f64,
field_30007_b: f64,
field_30009_c: f64,

/// java: EntitySorter.<init>(LEntity;)V
pub fn init(entity: *const Entity) EntitySorter {
    return .{
        .field_30008_a = -entity.pos_x,
        .field_30007_b = -entity.pos_y,
        .field_30009_c = -entity.pos_z,
    };
}

/// java: EntitySorter.sortByDistanceToEntity(LWorldRenderer;LWorldRenderer;)I
pub fn sortByDistanceToEntity(self: *const EntitySorter, var1: *const WorldRenderer, var2: *const WorldRenderer) i32 {
    const var3 = @as(f64, @floatFromInt(var1.pos_x_plus)) + self.field_30008_a;
    const var5 = @as(f64, @floatFromInt(var1.pos_y_plus)) + self.field_30007_b;
    const var7 = @as(f64, @floatFromInt(var1.pos_z_plus)) + self.field_30009_c;
    const var9 = @as(f64, @floatFromInt(var2.pos_x_plus)) + self.field_30008_a;
    const var11 = @as(f64, @floatFromInt(var2.pos_y_plus)) + self.field_30007_b;
    const var13 = @as(f64, @floatFromInt(var2.pos_z_plus)) + self.field_30009_c;
    return int.d2i((var3 * var3 + var5 * var5 + var7 * var7 - (var9 * var9 + var11 * var11 + var13 * var13)) * 1024.0);
}

/// java: EntitySorter.compare(Ljava/lang/Object;Ljava/lang/Object;)I
pub fn compare(self: *const EntitySorter, var1: *const WorldRenderer, var2: *const WorldRenderer) i32 {
    return self.sortByDistanceToEntity(var1, var2);
}
