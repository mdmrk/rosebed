const ColorizerWater = @This();

var water_buffer_storage: [65536]i32 = @splat(0);
pub var water_buffer: []const i32 = &water_buffer_storage;

/// java: ColorizerWater.<clinit>()V
pub fn clinit() void {
    water_buffer_storage = @splat(0);
    water_buffer = &water_buffer_storage;
}

/// java: ColorizerWater.<init>()V
pub fn init() ColorizerWater {
    return .{};
}

/// java: ColorizerWater.func_28182_a([I)V
pub fn func_28182_a(colors: []const i32) void {
    water_buffer = colors;
}
