const std = @import("std");

const java = @import("java");

const AchievementMap = @import("AchievementMap.zig");
const IStatType = @import("IStatType.zig");
const StatList = @import("StatList.zig");
const StatTypeDistance = @import("StatTypeDistance.zig");
const StatTypeSimple = @import("StatTypeSimple.zig");
const StatTypeTime = @import("StatTypeTime.zig");

const StatBase = @This();

pub const Kind = enum {
    base,
    basic,
    crafting,
    achievement,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .base => StatBase,
            .basic => @import("StatBasic.zig"),
            .crafting => @import("StatCrafting.zig"),
            .achievement => @import("Achievement.zig"),
        };
    }
};

/// `NumberFormat.getIntegerInstance(Locale.US)`.
pub const NumberFormat = struct {
    pub fn format(_: NumberFormat, gpa: std.mem.Allocator, value: i64) std.mem.Allocator.Error![]u8 {
        var digits_buf: [24]u8 = undefined;
        const digits = std.fmt.bufPrint(&digits_buf, "{d}", .{@abs(value)}) catch unreachable;
        var out: std.ArrayList(u8) = .empty;
        errdefer out.deinit(gpa);
        if (value < 0) try out.append(gpa, '-');
        for (digits, 0..) |c, i| {
            if (i != 0 and (digits.len - i) % 3 == 0) try out.append(gpa, ',');
            try out.append(gpa, c);
        }
        return out.toOwnedSlice(gpa);
    }
};

/// `new DecimalFormat("########0.00")` with US symbols: the exact binary value, rounded half even.
pub const DecimalFormat = struct {
    pub fn format(_: DecimalFormat, gpa: std.mem.Allocator, value: f64) std.mem.Allocator.Error![]u8 {
        const bits: u64 = @bitCast(value);
        const exponent: i32 = @intCast((bits >> 52) & 0x7ff);
        var mantissa: u128 = bits & ((@as(u64, 1) << 52) - 1);
        if (exponent != 0) mantissa |= @as(u128, 1) << 52;
        // Typed: @max alone narrows to an unsigned type.
        const e = @as(i32, @max(exponent, 1)) - 1075;
        var scaled: u128 = mantissa * 100;
        if (e >= 0) {
            // Stat values are ints, so what is formatted stays far below 2^64.
            scaled <<= @intCast(e);
        } else if (e < -100) {
            scaled = 0;
        } else {
            const shift: u7 = @intCast(-e);
            const q = scaled >> shift;
            const rest = scaled - (q << shift);
            const half = @as(u128, 1) << (shift - 1);
            scaled = if (rest > half or (rest == half and (q & 1) == 1)) q + 1 else q;
        }
        const sign: []const u8 = if (bits >> 63 != 0) "-" else "";
        return std.fmt.allocPrint(gpa, "{s}{d}.{d:0>2}", .{ sign, scaled / 100, @as(u8, @intCast(scaled % 100)) });
    }
};

/// java: StatBase.<clinit>()V
pub const field_27087_i: IStatType = StatTypeSimple.instance;
pub const field_27086_j: IStatType = StatTypeTime.instance;
pub const field_27085_k: IStatType = StatTypeDistance.instance;

kind: Kind,
stat_id: i32,
stat_name: []const u8,
field_27088_g: bool = false,
stat_guid: ?[]const u8 = null,
field_26902_a: IStatType,

/// java: StatBase.<init>(ILjava/lang/String;LIStatType;)V
pub fn initTyped(kind: Kind, id: i32, name: []const u8, stat_type: IStatType) StatBase {
    return .{ .kind = kind, .field_27088_g = false, .stat_id = id, .stat_name = name, .field_26902_a = stat_type };
}

/// java: StatBase.<init>(ILjava/lang/String;)V
pub fn init(kind: Kind, id: i32, name: []const u8) StatBase {
    return initTyped(kind, id, name, field_27087_i);
}

/// java: StatBase.func_27082_h()LStatBase;
pub fn func_27082_h(self: *StatBase) *StatBase {
    self.field_27088_g = true;
    return self;
}

/// java: StatBase.registerStat()LStatBase;
pub fn registerStat(self: *StatBase) *StatBase {
    if (StatList.field_25169_C.get(self.stat_id)) |other| {
        std.debug.panic("Duplicate stat id: \"{s}\" and \"{s}\" at id {d}", .{ other.stat_name, self.stat_name, self.stat_id });
    }
    const gpa = StatList.allocator();
    StatList.field_25188_a.append(gpa, self) catch @panic("OOM");
    StatList.field_25169_C.put(gpa, self.stat_id, self) catch @panic("OOM");
    self.stat_guid = AchievementMap.getGuid(self.stat_id);
    return self;
}

/// java: StatBase.func_25067_a()Z
pub fn func_25067_a(_: *StatBase) bool {
    return false;
}

/// java: StatBase.func_27084_a(I)Ljava/lang/String;
pub fn func_27084_a(self: *StatBase, gpa: std.mem.Allocator, value: i32) std.mem.Allocator.Error![]u8 {
    return self.field_26902_a.func_27192_a(gpa, value);
}

/// java: StatBase.toString()Ljava/lang/String;
pub fn toString(self: *const StatBase) []const u8 {
    return self.stat_name;
}

/// java: StatBase.func_27083_i()Ljava/text/NumberFormat;
pub fn func_27083_i() NumberFormat {
    return .{};
}

/// java: StatBase.func_27081_j()Ljava/text/DecimalFormat;
pub fn func_27081_j() DecimalFormat {
    return .{};
}
