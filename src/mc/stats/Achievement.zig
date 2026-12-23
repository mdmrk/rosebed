const std = @import("std");

const java = @import("java");

const Block = @import("../block/Block.zig");
const Item = @import("../item/Item.zig");
const ItemStack = @import("../item/ItemStack.zig");
const StatCollector = @import("../misc/StatCollector.zig");
const AchievementList = @import("AchievementList.zig");
const IStatStringFormat = @import("IStatStringFormat.zig");
const StatBase = @import("StatBase.zig");
const StatList = @import("StatList.zig");

const oop = java.oop;
const Achievement = @This();

pub const Base = StatBase;

base: StatBase,
display_column: i32,
display_row: i32,
parent_achievement: ?*Achievement,
achievement_description: []const u8,
stat_string_formatter: ?IStatStringFormat = null,
the_item_stack: ItemStack,
is_special: bool = false,

/// java: Achievement.<init>(ILjava/lang/String;IILItem;LAchievement;)V
pub fn initItem(id: i32, name: []const u8, column: i32, row: i32, item: *Item, parent: ?*Achievement) *Achievement {
    return init(id, name, column, row, .initItem(item), parent);
}

/// java: Achievement.<init>(ILjava/lang/String;IILBlock;LAchievement;)V
pub fn initBlock(id: i32, name: []const u8, column: i32, row: i32, block: *Block, parent: ?*Achievement) *Achievement {
    return init(id, name, column, row, .initBlock(block), parent);
}

/// java: Achievement.<init>(ILjava/lang/String;IILItemStack;LAchievement;)V
pub fn init(id: i32, name: []const u8, column: i32, row: i32, stack: ItemStack, parent: ?*Achievement) *Achievement {
    const gpa = StatList.allocator();
    const self = gpa.create(Achievement) catch @panic("OOM");
    const key = std.fmt.allocPrint(gpa, "achievement.{s}", .{name}) catch @panic("OOM");
    const base: StatBase = .init(.achievement, 5242880 +% id, StatCollector.translateToLocal(key));
    const desc_key = std.fmt.allocPrint(gpa, "achievement.{s}.desc", .{name}) catch @panic("OOM");
    self.* = .{
        .base = base,
        .the_item_stack = stack,
        .achievement_description = StatCollector.translateToLocal(desc_key),
        .display_column = column,
        .display_row = row,
        .parent_achievement = parent,
    };
    if (column < AchievementList.minDisplayColumn) AchievementList.minDisplayColumn = column;
    if (row < AchievementList.minDisplayRow) AchievementList.minDisplayRow = row;
    if (column > AchievementList.maxDisplayColumn) AchievementList.maxDisplayColumn = column;
    if (row > AchievementList.maxDisplayRow) AchievementList.maxDisplayRow = row;
    return self;
}

/// java: Achievement.func_27089_a()LAchievement;
pub fn func_27089_a(self: *Achievement) *Achievement {
    self.base.field_27088_g = true;
    return self;
}

/// java: Achievement.setSpecial()LAchievement;
pub fn setSpecial(self: *Achievement) *Achievement {
    self.is_special = true;
    return self;
}

/// java: Achievement.registerAchievement()LAchievement;
pub fn registerAchievement(self: *Achievement) *Achievement {
    _ = oop.super(Achievement, "registerStat", self, .{});
    AchievementList.achievementList.append(StatList.allocator(), self) catch @panic("OOM");
    return self;
}

/// java: Achievement.func_25067_a()Z
pub fn func_25067_a(_: *Achievement) bool {
    return true;
}

/// java: Achievement.getDescription()Ljava/lang/String;
pub fn getDescription(self: *const Achievement, gpa: std.mem.Allocator) java.Format.Error![]u8 {
    if (self.stat_string_formatter) |f| return f.formatString(gpa, self.achievement_description);
    return gpa.dupe(u8, self.achievement_description);
}

/// java: Achievement.setStatStringFormatter(LIStatStringFormat;)LAchievement;
pub fn setStatStringFormatter(self: *Achievement, formatter: IStatStringFormat) *Achievement {
    self.stat_string_formatter = formatter;
    return self;
}

/// java: Achievement.getSpecial()Z
pub fn getSpecial(self: *const Achievement) bool {
    return self.is_special;
}

/// java: Achievement.registerStat()LStatBase;
pub fn registerStat(self: *Achievement) *StatBase {
    return &self.registerAchievement().base;
}

/// java: Achievement.func_27082_h()LStatBase;
pub fn func_27082_h(self: *Achievement) *StatBase {
    return &self.func_27089_a().base;
}
