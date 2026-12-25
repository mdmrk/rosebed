const std = @import("std");

const java = @import("java");

const MathHelper = @import("../util/MathHelper.zig");
const SaveFormatComparator = @import("../world/SaveFormatComparator.zig");
const Gui = @import("Gui.zig");
const GuiSlot = @import("GuiSlot.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;

const GuiWorldSlot = @This();

pub const Base = GuiSlot;

// TODO(port: client-9)
pub const GuiSelectWorld = struct {
    gpa: std.mem.Allocator,
    mc: *Minecraft,
    width: i32,
    height: i32,
    font_renderer: *Gui.FontRenderer,
    gui: Gui = .{},
    save_list: []const *SaveFormatComparator = &.{},
    selected_world: i32 = 0,
    button_select: GuiSlot.GuiButton = .init(0, 0, 0, ""),
    button_rename: GuiSlot.GuiButton = .init(0, 0, 0, ""),
    button_delete: GuiSlot.GuiButton = .init(0, 0, 0, ""),
    world_label: []const u8 = "",
    conversion_label: []const u8 = "",
    date_formatter: DateFormat = .{},
    select_world_calls: i32 = 0,
    last_selected_world: i32 = -1,

    pub const DateFormat = struct {
        pub fn format(_: DateFormat, _: *[32]u8, _: i64) []const u8 {
            @panic("TODO(port: client-9)");
        }
    };

    pub fn selectWorld(self: *GuiSelectWorld, index: i32) !void {
        self.select_world_calls += 1;
        self.last_selected_world = index;
    }
    pub fn drawDefaultBackground(_: *GuiSelectWorld) void {
        @panic("TODO(port: client-9)");
    }
    pub fn drawString(self: *GuiSelectWorld, font: *Gui.FontRenderer, text: []const u8, x: i32, y: i32, color: i32) void {
        self.gui.drawString(font, text, x, y, color);
    }
};

base: GuiSlot,
parent_world_gui: *GuiSelectWorld,

/// java: GuiWorldSlot.<init>(LGuiSelectWorld;)V
pub fn init(gui: *GuiSelectWorld) GuiWorldSlot {
    return .{
        .base = .init(.world, gui.mc, gui.width, gui.height, 32, gui.height -% 64, 36),
        .parent_world_gui = gui,
    };
}

/// java: GuiWorldSlot.getSize()I
pub fn getSize(self: *GuiWorldSlot) i32 {
    return @intCast(self.parent_world_gui.save_list.len);
}

/// java: GuiWorldSlot.elementClicked(IZ)V
pub fn elementClicked(self: *GuiWorldSlot, var1: i32, var2: bool) anyerror!void {
    const gui = self.parent_world_gui;
    gui.selected_world = var1;
    const var3 = gui.selected_world >= 0 and gui.selected_world < self.getSize();
    gui.button_select.enabled = var3;
    gui.button_rename.enabled = var3;
    gui.button_delete.enabled = var3;
    if (var2 and var3) {
        try gui.selectWorld(var1);
    }
}

/// java: GuiWorldSlot.isSelected(I)Z
pub fn isSelected(self: *GuiWorldSlot, var1: i32) bool {
    return var1 == self.parent_world_gui.selected_world;
}

/// java: GuiWorldSlot.getContentHeight()I
pub fn getContentHeight(self: *GuiWorldSlot) i32 {
    return @as(i32, @intCast(self.parent_world_gui.save_list.len)) *% 36;
}

/// java: GuiWorldSlot.drawBackground()V
pub fn drawBackground(self: *GuiWorldSlot) void {
    self.parent_world_gui.drawDefaultBackground();
}

/// java: GuiWorldSlot.drawSlot(IIIILTessellator;)V
pub fn drawSlot(self: *GuiWorldSlot, var1: i32, var2: i32, var3: i32, _: i32, _: *GuiSlot.Tessellator) anyerror!void {
    const gui = self.parent_world_gui;
    const gpa = gui.gpa;
    const var6 = gui.save_list[@intCast(var1)];
    var var7: []const u8 = var6.getDisplayName();
    var fallback: ?[]u8 = null;
    defer if (fallback) |f| gpa.free(f);
    if (MathHelper.stringNullOrLengthZero(var7)) {
        fallback = try std.fmt.allocPrint(gpa, "{s} {d}", .{ gui.world_label, var1 +% 1 });
        var7 = fallback.?;
    }

    var date_buf: [32]u8 = undefined;
    const date = gui.date_formatter.format(&date_buf, var6.func_22163_e());
    const var9 = var6.func_22159_c();
    const megabytes = @as(f32, @floatFromInt(int.ldiv(int.ldiv(var9, 1024) *% 100, 1024))) / 100.0;
    const size = try java.FloatingDecimal.toString(gpa, megabytes);
    defer gpa.free(size);
    const var8 = try std.fmt.allocPrint(gpa, "{s} ({s}, {s} MB)", .{ var6.getFileName(), date, size });
    defer gpa.free(var8);
    var converted: ?[]u8 = null;
    defer if (converted) |c| gpa.free(c);
    var var11: []const u8 = "";
    if (var6.func_22161_d()) {
        converted = try std.fmt.allocPrint(gpa, "{s} {s}", .{ gui.conversion_label, var11 });
        var11 = converted.?;
    }

    gui.drawString(gui.font_renderer, var7, var2 +% 2, var3 +% 1, 16777215);
    gui.drawString(gui.font_renderer, var8, var2 +% 2, var3 +% 12, 8421504);
    gui.drawString(gui.font_renderer, var11, var2 +% 2, var3 +% 12 +% 10, 8421504);
}
