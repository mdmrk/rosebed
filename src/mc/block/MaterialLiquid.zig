const MapColor = @import("MapColor.zig");
const Material = @import("Material.zig");

const MaterialLiquid = @This();

pub const Base = Material;

base: Material,

/// java: MaterialLiquid.<init>(LMapColor;)V
pub fn init(color: *MapColor) MaterialLiquid {
    var self: MaterialLiquid = .{ .base = .init(.liquid, color) };
    _ = self.base.setIsGroundCover();
    _ = self.base.setNoPushMobility();
    return self;
}

/// java: MaterialLiquid.getIsLiquid()Z
pub fn getIsLiquid(_: *MaterialLiquid) bool {
    return true;
}

/// java: MaterialLiquid.getIsSolid()Z
pub fn getIsSolid(_: *MaterialLiquid) bool {
    return false;
}

/// java: MaterialLiquid.isSolid()Z
pub fn isSolid(_: *MaterialLiquid) bool {
    return false;
}
