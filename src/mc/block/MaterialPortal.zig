const MapColor = @import("MapColor.zig");
const Material = @import("Material.zig");

const MaterialPortal = @This();

pub const Base = Material;

base: Material,

/// java: MaterialPortal.<init>(LMapColor;)V
pub fn init(color: *MapColor) MaterialPortal {
    return .{ .base = .init(.portal, color) };
}

/// java: MaterialPortal.isSolid()Z
pub fn isSolid(_: *MaterialPortal) bool {
    return false;
}

/// java: MaterialPortal.getCanBlockGrass()Z
pub fn getCanBlockGrass(_: *MaterialPortal) bool {
    return false;
}

/// java: MaterialPortal.getIsSolid()Z
pub fn getIsSolid(_: *MaterialPortal) bool {
    return false;
}
