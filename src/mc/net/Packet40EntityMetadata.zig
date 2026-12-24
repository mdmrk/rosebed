const std = @import("std");

const DataWatcher = @import("../util/DataWatcher.zig");
const WatchableObject = @import("../util/WatchableObject.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet40EntityMetadata = @This();

pub const Base = Packet;
pub const packet_id: i32 = 40;

base: Packet = undefined,
entity_id: i32 = 0,
field_21048_b: ?DataWatcher.List = null,

/// java: Packet40EntityMetadata.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet40EntityMetadata {
    return Packet.create(Packet40EntityMetadata, gpa, .{});
}

/// java: Packet40EntityMetadata.<init>(ILDataWatcher;)V (server only)
pub fn initWatcher(gpa: std.mem.Allocator, entity_id: i32, watcher: *DataWatcher) !*Packet40EntityMetadata {
    var list = try watcher.getChangedObjects(gpa);
    errdefer if (list) |*l| DataWatcher.deinitList(gpa, l);
    return Packet.create(Packet40EntityMetadata, gpa, .{ .entity_id = entity_id, .field_21048_b = list });
}

pub fn deinit(self: *Packet40EntityMetadata, gpa: std.mem.Allocator) void {
    if (self.field_21048_b) |*list| DataWatcher.deinitList(gpa, list);
}

/// java: Packet40EntityMetadata.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet40EntityMetadata, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
    const gpa = self.base.gpa;
    const list = try DataWatcher.readWatchableObjects(gpa, r);
    if (self.field_21048_b) |*old| DataWatcher.deinitList(gpa, old);
    self.field_21048_b = list;
}

/// java: Packet40EntityMetadata.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet40EntityMetadata, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
    try DataWatcher.writeObjectsInListToStream(self.func_21047_b(), w);
}

/// java: Packet40EntityMetadata.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet40EntityMetadata, handler: NetHandler) void {
    handler.handleEntityMetadata(self);
}

/// java: Packet40EntityMetadata.getPacketSize()I
pub fn getPacketSize(_: *Packet40EntityMetadata) i32 {
    return 5;
}

/// java: Packet40EntityMetadata.func_21047_b()Ljava/util/List; (client only)
pub fn func_21047_b(self: *const Packet40EntityMetadata) ?[]const ?WatchableObject {
    return if (self.field_21048_b) |list| list.items else null;
}
