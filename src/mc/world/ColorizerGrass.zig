const java = @import("java");

const ColorizerGrass = @This();

var grass_buffer_storage: [65536]i32 = @splat(0);
pub var grass_buffer: []const i32 = &grass_buffer_storage;

/// java: ColorizerGrass.<clinit>()V
pub fn clinit() void {
    grass_buffer_storage = @splat(0);
    grass_buffer = &grass_buffer_storage;
}

/// java: ColorizerGrass.<init>()V
pub fn init() ColorizerGrass {
    return .{};
}

/// java: ColorizerGrass.func_28181_a([I)V
pub fn func_28181_a(colors: []const i32) void {
    grass_buffer = colors;
}

/// java: ColorizerGrass.getGrassColor(DD)I
pub fn getGrassColor(temperature: f64, humidity_in: f64) i32 {
    var humidity = humidity_in;
    humidity *= temperature;
    const x = java.int.d2i((1.0 - temperature) * 255.0);
    const y = java.int.d2i((1.0 - humidity) * 255.0);
    return grass_buffer[@intCast(java.int.ishl(y, 8) | x)];
}
