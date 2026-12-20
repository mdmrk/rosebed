pub const int = @import("int.zig");
pub const Math = @import("Math.zig");
pub const oop = @import("oop.zig");
pub const Random = @import("Random.zig");
pub const StrictMath = @import("StrictMath.zig");
pub const string = @import("string.zig");

test {
    _ = oop;
    _ = Random;
    _ = Math;
    _ = StrictMath;
    _ = int;
    _ = string;
}
