const MapData = @import("MapData.zig");

const MapCoord = @This();

field_28217_a: i8,
field_28216_b: i8,
field_28220_c: i8,
field_28219_d: i8,
map_data: *MapData,

/// java: MapCoord.<init>(LMapData;BBBB)V
pub fn init(map_data: *MapData, a: i8, b: i8, c: i8, d: i8) MapCoord {
    return .{ .map_data = map_data, .field_28217_a = a, .field_28216_b = b, .field_28220_c = c, .field_28219_d = d };
}
