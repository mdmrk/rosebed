// TODO(port: WorldClient)
const WorldClient = opaque {};

const WorldBlockPositionType = @This();

field_1202_a: i32,
field_1201_b: i32,
field_1207_c: i32,
field_1206_d: i32,
field_1205_e: i32,
field_1204_f: i32,
field_1203_g: ?*WorldClient,

/// java: WorldBlockPositionType.<init>(LWorldClient;IIIII)V
pub fn init(world: ?*WorldClient, a: i32, b: i32, c: i32, e: i32, f: i32) WorldBlockPositionType {
    return .{ .field_1203_g = world, .field_1202_a = a, .field_1201_b = b, .field_1207_c = c, .field_1206_d = 80, .field_1205_e = e, .field_1204_f = f };
}
