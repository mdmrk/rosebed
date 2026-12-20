const MapColor = @import("MapColor.zig");
const Material = @import("Material.zig");

const MaterialTransparent = @This();

pub const Base = Material;

base: Material,

/// java: MaterialTransparent.<init>(LMapColor;)V
pub fn init(color: *MapColor) MaterialTransparent {
    var self: MaterialTransparent = .{ .base = .init(.transparent, color) };
    _ = self.base.setIsGroundCover();
    return self;
}

/// java: MaterialTransparent.isSolid()Z
pub fn isSolid(_: *MaterialTransparent) bool {
    return false;
}

/// java: MaterialTransparent.getCanBlockGrass()Z
pub fn getCanBlockGrass(_: *MaterialTransparent) bool {
    return false;
}

/// java: MaterialTransparent.getIsSolid()Z
pub fn getIsSolid(_: *MaterialTransparent) bool {
    return false;
}
