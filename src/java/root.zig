const std = @import("std");

pub const allocator = if (@import("builtin").os.tag == .emscripten) std.heap.c_allocator else std.heap.smp_allocator;

pub const Deflater = @import("Deflater.zig");
pub const FloatingDecimal = @import("FloatingDecimal.zig");
pub const Format = @import("Format.zig");
const hash_map = @import("HashMap.zig");
pub const HashMap = hash_map.HashMap;
pub const HashSet = hash_map.HashSet;
pub const ImageIO = @import("ImageIO.zig");
pub const Inflater = @import("Inflater.zig");
pub const IntegerContext = hash_map.IntegerContext;
pub const StringContext = hash_map.StringContext;
pub const int = @import("int.zig");
pub const Math = @import("Math.zig");
pub const nio = @import("nio.zig");
pub const oop = @import("oop.zig");
pub const Properties = @import("Properties.zig");
pub const Random = @import("Random.zig");
pub const StrictMath = @import("StrictMath.zig");
pub const string = @import("string.zig");

test {
    _ = Deflater;
    _ = FloatingDecimal;
    _ = Format;
    _ = hash_map;
    _ = ImageIO;
    _ = Inflater;
    _ = Properties;
    _ = oop;
    _ = Random;
    _ = Math;
    _ = nio;
    _ = StrictMath;
    _ = int;
    _ = string;
}
