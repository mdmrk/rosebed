const BiomeGenBase = @import("BiomeGenBase.zig");

const BiomeGenDesert = @This();

pub const Base = BiomeGenBase;

base: BiomeGenBase,

/// java: BiomeGenDesert.<init>()V
pub fn init(self: *BiomeGenDesert) void {
    self.base.init();
    self.base.kind = .desert;
}
