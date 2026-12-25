const std = @import("std");

const java = @import("java");

const StringTranslate = @import("../misc/StringTranslate.zig");
const MathHelper = @import("../util/MathHelper.zig");
const SaveFormatComparator = @import("../world/SaveFormatComparator.zig");
const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");
const GuiWorldSlot = @import("GuiWorldSlot.zig");
const Minecraft = @import("Minecraft.zig");
const PlayerControllerSP = @import("PlayerControllerSP.zig");

const int = java.int;
const oop = java.oop;

const GuiSelectWorld = @This();

pub const Base = GuiScreen;

// new SimpleDateFormat() of the en_US locale: "M/d/yy h:mm a".
pub const DateFormat = struct {
    pub fn format(_: DateFormat, out: *[32]u8, millis: i64) []const u8 {
        const seconds = @divFloor(millis, 1000) + Minecraft.utc_offset_seconds;
        const of_day = @mod(seconds, 86400);
        // Days since 1970 to the proleptic Gregorian date.
        const z = @divFloor(seconds, 86400) + 719468;
        const era = @divFloor(z, 146097);
        const doe = z - era * 146097;
        const yoe = @divTrunc(doe - @divTrunc(doe, 1460) + @divTrunc(doe, 36524) - @divTrunc(doe, 146096), 365);
        const doy = doe - (365 * yoe + @divTrunc(yoe, 4) - @divTrunc(yoe, 100));
        const mp = @divTrunc(5 * doy + 2, 153);
        const day = doy - @divTrunc(153 * mp + 2, 5) + 1;
        const month = if (mp < 10) mp + 3 else mp - 9;
        const year = yoe + era * 400 + @intFromBool(month <= 2);
        const hour = @divTrunc(of_day, 3600);
        return std.fmt.bufPrint(out, "{d}/{d}/{d:0>2} {d}:{d:0>2} {s}", .{
            @as(u64, @intCast(month)),
            @as(u64, @intCast(day)),
            @as(u64, @intCast(@mod(year, 100))),
            @as(u64, @intCast(@mod(hour + 11, 12) + 1)),
            @as(u64, @intCast(@mod(@divTrunc(of_day, 60), 60))),
            if (hour < 12) "AM" else "PM",
        }) catch unreachable;
    }
};

base: GuiScreen,
date_formatter: DateFormat = .{},
parent_screen: *GuiScreen,
screen_title: []const u8 = "Select world",
selected: bool = false,
selected_world: i32 = 0,
save_list: []const *SaveFormatComparator = &.{},
// The list loadSaves allocated, which the next one frees.
loaded: []*SaveFormatComparator = &.{},
world_slot_container: ?GuiWorldSlot = null,
field_22098_o: []const u8 = "",
field_22097_p: []const u8 = "",
deleting: bool = false,
button_rename: *GuiButton = undefined,
button_select: *GuiButton = undefined,
button_delete: *GuiButton = undefined,
buttons: [5]GuiButton = undefined,
// What the confirmation screen borrows.
delete_warning: []u8 = &.{},
/// What a Java subclass's selectWorld does (a test's).
select_world_override: ?*const fn (*GuiSelectWorld, i32) anyerror!void = null,

/// java: GuiSelectWorld.<init>(LGuiScreen;)V
pub fn init(parent: *GuiScreen) GuiSelectWorld {
    var base: GuiScreen = .init();
    base.base.kind = .select_world;
    return .{ .base = base, .parent_screen = parent };
}

pub fn deinit(self: *GuiSelectWorld, gpa: std.mem.Allocator) void {
    self.freeSaves(gpa);
    gpa.free(self.delete_warning);
    self.base.deinit(gpa);
}

fn freeSaves(self: *GuiSelectWorld, gpa: std.mem.Allocator) void {
    for (self.loaded) |save| save.destroy(gpa);
    gpa.free(self.loaded);
    self.loaded = &.{};
    self.save_list = &.{};
}

/// java: GuiSelectWorld.initGui()V
pub fn initGui(self: *GuiSelectWorld) anyerror!void {
    const var1 = StringTranslate.getInstance();
    self.screen_title = var1.translateKey("selectWorld.title");
    self.field_22098_o = var1.translateKey("selectWorld.world");
    self.field_22097_p = var1.translateKey("selectWorld.conversion");
    try self.loadSaves();
    self.world_slot_container = .init(self);
    self.world_slot_container.?.base.registerScrollButtons(null, 4, 5);
    try self.initButtons();
}

/// java: GuiSelectWorld.loadSaves()V
fn loadSaves(self: *GuiSelectWorld) anyerror!void {
    const gpa = self.base.mc.gpa;
    const var1 = self.base.mc.getSaveLoader().?;
    const list = try var1.getSaveList(gpa);
    self.freeSaves(gpa);
    self.loaded = list;
    self.save_list = list;
    std.mem.sort(*SaveFormatComparator, list, {}, lessThan);
    self.selected_world = -1;
}

fn lessThan(_: void, a: *SaveFormatComparator, b: *SaveFormatComparator) bool {
    return a.compareTo(b) < 0;
}

/// java: GuiSelectWorld.getSaveFileName(I)Ljava/lang/String;
pub fn getSaveFileName(self: *GuiSelectWorld, index: i32) []const u8 {
    return self.save_list[@intCast(index)].getFileName();
}

/// java: GuiSelectWorld.getSaveName(I)Ljava/lang/String;
// The caller owns the result.
pub fn getSaveName(self: *GuiSelectWorld, gpa: std.mem.Allocator, index: i32) std.mem.Allocator.Error![]u8 {
    const var2 = self.save_list[@intCast(index)].getDisplayName();
    if (MathHelper.stringNullOrLengthZero(var2)) {
        const var3 = StringTranslate.getInstance();
        return std.fmt.allocPrint(gpa, "{s} {d}", .{ var3.translateKey("selectWorld.world"), index +% 1 });
    }

    return gpa.dupe(u8, var2);
}

/// java: GuiSelectWorld.initButtons()V
pub fn initButtons(self: *GuiSelectWorld) std.mem.Allocator.Error!void {
    const gpa = self.base.mc.gpa;
    const var1 = StringTranslate.getInstance();
    const half = int.idiv(self.base.width, 2);
    const height = self.base.height;
    self.button_select = &self.buttons[0];
    self.buttons[0] = .initSized(1, half -% 154, height -% 52, 150, 20, var1.translateKey("selectWorld.select"));
    try self.base.control_list.append(gpa, &self.buttons[0]);
    self.button_rename = &self.buttons[1];
    self.buttons[1] = .initSized(6, half -% 154, height -% 28, 70, 20, var1.translateKey("selectWorld.rename"));
    try self.base.control_list.append(gpa, &self.buttons[1]);
    self.button_delete = &self.buttons[2];
    self.buttons[2] = .initSized(2, half -% 74, height -% 28, 70, 20, var1.translateKey("selectWorld.delete"));
    try self.base.control_list.append(gpa, &self.buttons[2]);
    self.buttons[3] = .initSized(3, half +% 4, height -% 52, 150, 20, var1.translateKey("selectWorld.create"));
    try self.base.control_list.append(gpa, &self.buttons[3]);
    self.buttons[4] = .initSized(0, half +% 4, height -% 28, 150, 20, var1.translateKey("gui.cancel"));
    try self.base.control_list.append(gpa, &self.buttons[4]);
    self.button_select.enabled = false;
    self.button_rename.enabled = false;
    self.button_delete.enabled = false;
}

/// java: GuiSelectWorld.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiSelectWorld, var1: *GuiButton) anyerror!void {
    const mc = self.base.mc;
    if (var1.enabled) {
        if (var1.id == 2) {
            const var2 = try self.getSaveName(mc.gpa, self.selected_world);
            defer mc.gpa.free(var2);
            self.deleting = true;
            const var3 = StringTranslate.getInstance();
            const var4 = var3.translateKey("selectWorld.deleteQuestion");
            const var5 = try std.fmt.allocPrint(mc.gpa, "'{s}' {s}", .{ var2, var3.translateKey("selectWorld.deleteWarning") });
            mc.gpa.free(self.delete_warning);
            self.delete_warning = var5;
            const var6 = var3.translateKey("selectWorld.deleteButton");
            const var7 = var3.translateKey("gui.cancel");
            try mc.displayGuiScreen(mc.newYesNo(&self.base, var4, var5, var6, var7, self.selected_world));
        } else if (var1.id == 1) {
            try self.selectWorld(self.selected_world);
        } else if (var1.id == 3) {
            try mc.displayGuiScreen(mc.newCreateWorld(&self.base));
        } else if (var1.id == 6) {
            try mc.displayGuiScreen(mc.newRenameWorld(&self.base, self.getSaveFileName(self.selected_world)));
        } else if (var1.id == 0) {
            try mc.displayGuiScreen(self.parent_screen);
        } else {
            self.world_slot_container.?.base.actionPerformed(var1);
        }
    }
}

/// java: GuiSelectWorld.selectWorld(I)V
pub fn selectWorld(self: *GuiSelectWorld, index: i32) anyerror!void {
    if (self.select_world_override) |select| return select(self, index);
    const mc = self.base.mc;
    try mc.displayGuiScreen(null);
    if (!self.selected) {
        self.selected = true;
        const controller = try mc.gpa.create(PlayerControllerSP);
        controller.* = .init(mc);
        mc.player_controller = &controller.base;
        // Java's "World" + index stands in for a null folder, which no save has.
        const var2 = self.getSaveFileName(index);
        const name = try self.getSaveName(mc.gpa, index);
        defer mc.gpa.free(name);
        try mc.startWorld(var2, name, 0);
        try mc.displayGuiScreen(null);
    }
}

/// java: GuiSelectWorld.deleteWorld(ZI)V
pub fn deleteWorld(self: *GuiSelectWorld, yes: bool, index: i32) anyerror!void {
    const mc = self.base.mc;
    if (self.deleting) {
        self.deleting = false;
        if (yes) {
            const var3 = mc.getSaveLoader().?;
            var3.flushCache();
            try var3.deleteWorldDirectory(self.getSaveFileName(index));
            try self.loadSaves();
        }

        try mc.displayGuiScreen(&self.base);
    }
}

/// java: GuiSelectWorld.drawScreen(IIF)V
pub fn drawScreen(self: *GuiSelectWorld, var1: i32, var2: i32, var3: f32) anyerror!void {
    try self.world_slot_container.?.base.drawScreen(self.base.mc.io, var1, var2, var3);
    self.base.base.drawCenteredString(self.base.font_renderer, self.screen_title, int.idiv(self.base.width, 2), 20, 16777215);
    try oop.super(GuiSelectWorld, "drawScreen", self, .{ var1, var2, var3 });
}

/// java: GuiSelectWorld.getSize(LGuiSelectWorld;)Ljava/util/List;
pub fn getSize(self: *GuiSelectWorld) []const *SaveFormatComparator {
    return self.save_list;
}

/// java: GuiSelectWorld.onElementSelected(LGuiSelectWorld;I)I
pub fn onElementSelected(self: *GuiSelectWorld, index: i32) i32 {
    self.selected_world = index;
    return self.selected_world;
}

/// java: GuiSelectWorld.getSelectedWorld(LGuiSelectWorld;)I
pub fn getSelectedWorld(self: *GuiSelectWorld) i32 {
    return self.selected_world;
}

/// java: GuiSelectWorld.getSelectButton(LGuiSelectWorld;)LGuiButton;
pub fn getSelectButton(self: *GuiSelectWorld) *GuiButton {
    return self.button_select;
}

/// java: GuiSelectWorld.getRenameButton(LGuiSelectWorld;)LGuiButton;
pub fn getRenameButton(self: *GuiSelectWorld) *GuiButton {
    return self.button_rename;
}

/// java: GuiSelectWorld.getDeleteButton(LGuiSelectWorld;)LGuiButton;
pub fn getDeleteButton(self: *GuiSelectWorld) *GuiButton {
    return self.button_delete;
}

/// java: GuiSelectWorld.func_22087_f(LGuiSelectWorld;)Ljava/lang/String;
pub fn func_22087_f(self: *GuiSelectWorld) []const u8 {
    return self.field_22098_o;
}

/// java: GuiSelectWorld.getDateFormatter(LGuiSelectWorld;)Ljava/text/DateFormat;
pub fn getDateFormatter(self: *GuiSelectWorld) DateFormat {
    return self.date_formatter;
}

/// java: GuiSelectWorld.func_22088_h(LGuiSelectWorld;)Ljava/lang/String;
pub fn func_22088_h(self: *GuiSelectWorld) []const u8 {
    return self.field_22097_p;
}
