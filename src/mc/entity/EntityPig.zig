const EntityLiving = @import("EntityLiving.zig");

const EntityPig = @This();

pub const Base = EntityLiving;

// TODO(port: entities-3)
base: EntityLiving = .{},

pub fn getSaddled(_: *EntityPig) bool {
    @panic("TODO(port: entities-3)");
}

pub fn setSaddled(_: *EntityPig, _: bool) void {
    @panic("TODO(port: entities-3)");
}
