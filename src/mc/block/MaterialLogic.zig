const MapColor = @import("MapColor.zig");
const Material = @import("Material.zig");

const MaterialLogic = @This();

pub const Base = Material;

base: Material,

/// java: MaterialLogic.<init>(LMapColor;)V
pub fn init(color: *MapColor) MaterialLogic {
    return .{ .base = .init(.logic, color) };
}

/// java: MaterialLogic.isSolid()Z
pub fn isSolid(_: *MaterialLogic) bool {
    return false;
}

/// java: MaterialLogic.getCanBlockGrass()Z
pub fn getCanBlockGrass(_: *MaterialLogic) bool {
    return false;
}

/// java: MaterialLogic.getIsSolid()Z
pub fn getIsSolid(_: *MaterialLogic) bool {
    return false;
}
