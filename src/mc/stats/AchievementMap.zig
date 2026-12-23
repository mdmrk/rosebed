const std = @import("std");

const assets = @import("assets");
const java = @import("java");

const AchievementMap = @This();

const Map = java.HashMap(i32, []const u8, java.IntegerContext);

var instance: ?AchievementMap = null;

guid_map: Map = .empty,

/// java: AchievementMap.<clinit>()V
fn clinit() void {
    instance = init();
}

/// java: AchievementMap.<init>()V
fn init() AchievementMap {
    var self: AchievementMap = .{};
    var lines = std.mem.splitScalar(u8, assets.achievement.map_txt.bytes, '\n');
    while (lines.next()) |raw| {
        // readLine returns no line after the last terminator.
        if (raw.len == 0 and lines.peek() == null) break;
        var fields = std.mem.splitScalar(u8, std.mem.trimEnd(u8, raw, "\r"), ',');
        const number = fields.first();
        // A bad line throws and ends the loading.
        if (std.mem.indexOfScalar(u8, number, '_') != null) break;
        const id = std.fmt.parseInt(i32, number, 10) catch break;
        const guid = fields.next() orelse break;
        _ = self.guid_map.put(std.heap.smp_allocator, id, guid) catch @panic("OOM");
    }
    return self;
}

/// java: AchievementMap.getGuid(I)Ljava/lang/String;
pub fn getGuid(id: i32) ?[]const u8 {
    if (instance == null) clinit();
    return instance.?.guid_map.get(id);
}
