const StatBase = @import("StatBase.zig");
const StatList = @import("StatList.zig");

const StatCrafting = @This();

pub const Base = StatBase;

base: StatBase,
field_25073_a: i32,

/// java: StatCrafting.<init>(ILjava/lang/String;I)V
pub fn init(id: i32, name: []const u8, item_id: i32) *StatCrafting {
    const self = StatList.allocator().create(StatCrafting) catch @panic("OOM");
    self.* = .{ .base = .init(.crafting, id, name), .field_25073_a = item_id };
    return self;
}

/// java: StatCrafting.func_25072_b()I
pub fn func_25072_b(self: *const StatCrafting) i32 {
    return self.field_25073_a;
}
