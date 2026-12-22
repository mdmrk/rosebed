const BiomeGenBase = @import("BiomeGenBase.zig");

const BiomeGenSwamp = @This();

pub const Base = BiomeGenBase;

base: BiomeGenBase,

/// java: BiomeGenSwamp.<init>()V
pub fn init(self: *BiomeGenSwamp) void {
    self.base.init();
    self.base.kind = .swamp;
}
