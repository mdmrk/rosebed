const java = @import("java");

const ColorizerFoliage = @This();

var foliage_buffer_storage: [65536]i32 = @splat(0);
pub var foliage_buffer: []const i32 = &foliage_buffer_storage;

/// java: ColorizerFoliage.<clinit>()V
pub fn clinit() void {
    foliage_buffer_storage = @splat(0);
    foliage_buffer = &foliage_buffer_storage;
}

/// java: ColorizerFoliage.<init>()V
pub fn init() ColorizerFoliage {
    return .{};
}

/// java: ColorizerFoliage.func_28152_a([I)V
pub fn func_28152_a(colors: []const i32) void {
    foliage_buffer = colors;
}

/// java: ColorizerFoliage.getFoliageColor(DD)I
pub fn getFoliageColor(temperature: f64, humidity_in: f64) i32 {
    var humidity = humidity_in;
    humidity *= temperature;
    const x = java.int.d2i((1.0 - temperature) * 255.0);
    const y = java.int.d2i((1.0 - humidity) * 255.0);
    return foliage_buffer[@intCast(java.int.ishl(y, 8) | x)];
}

/// java: ColorizerFoliage.getFoliageColorPine()I
pub fn getFoliageColorPine() i32 {
    return 6396257;
}

/// java: ColorizerFoliage.getFoliageColorBirch()I
pub fn getFoliageColorBirch() i32 {
    return 8431445;
}

/// java: ColorizerFoliage.func_31073_c()I
pub fn func_31073_c() i32 {
    return 4764952;
}
