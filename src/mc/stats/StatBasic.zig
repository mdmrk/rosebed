const java = @import("java");

const IStatType = @import("IStatType.zig");
const StatBase = @import("StatBase.zig");
const StatList = @import("StatList.zig");

const oop = java.oop;
const StatBasic = @This();

pub const Base = StatBase;

base: StatBase,

/// java: StatBasic.<init>(ILjava/lang/String;LIStatType;)V
pub fn initTyped(id: i32, name: []const u8, stat_type: IStatType) *StatBasic {
    const self = StatList.allocator().create(StatBasic) catch @panic("OOM");
    self.* = .{ .base = .initTyped(.basic, id, name, stat_type) };
    return self;
}

/// java: StatBasic.<init>(ILjava/lang/String;)V
pub fn init(id: i32, name: []const u8) *StatBasic {
    const self = StatList.allocator().create(StatBasic) catch @panic("OOM");
    self.* = .{ .base = .init(.basic, id, name) };
    return self;
}

/// java: StatBasic.registerStat()LStatBase;
pub fn registerStat(self: *StatBasic) *StatBase {
    _ = oop.super(StatBasic, "registerStat", self, .{});
    StatList.field_25187_b.append(StatList.allocator(), &self.base) catch @panic("OOM");
    return &self.base;
}
