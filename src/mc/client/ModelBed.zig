const ModelBed = @This();

/// java: ModelBed.<clinit>()V
pub const field_22280_a = [4]i32{ 3, 4, 2, 5 };
pub const field_22279_b = [4]i32{ 2, 3, 0, 1 };
pub const bed_direction = [4][6]i32{
    .{ 1, 0, 3, 2, 5, 4 },
    .{ 1, 0, 5, 4, 2, 3 },
    .{ 1, 0, 2, 3, 4, 5 },
    .{ 1, 0, 4, 5, 3, 2 },
};

/// java: ModelBed.<init>()V
pub fn init() ModelBed {
    return .{};
}
