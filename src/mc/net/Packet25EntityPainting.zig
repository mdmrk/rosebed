const std = @import("std");

const EntityPainting = @import("../entity/EntityPainting.zig");
const EnumArt = @import("../util/EnumArt.zig").EnumArt;
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet25EntityPainting = @This();

pub const Base = Packet;
pub const packet_id: i32 = 25;

base: Packet = undefined,
entity_id: i32 = 0,
x_position: i32 = 0,
y_position: i32 = 0,
z_position: i32 = 0,
direction: i32 = 0,
title: ?[]const u8 = null,

/// java: Packet25EntityPainting.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet25EntityPainting {
    return Packet.create(Packet25EntityPainting, gpa, .{});
}

/// java: Packet25EntityPainting.<init>(LEntityPainting;)V
pub fn initPainting(gpa: std.mem.Allocator, painting: *const EntityPainting) !*Packet25EntityPainting {
    var value: Packet25EntityPainting = .{ .entity_id = painting.base.entity_id };
    value.x_position = painting.x_position;
    value.y_position = painting.y_position;
    value.z_position = painting.z_position;
    value.direction = painting.direction;
    const title = try gpa.dupe(u8, painting.art.?.fields().title);
    errdefer gpa.free(title);
    value.title = title;
    return Packet.create(Packet25EntityPainting, gpa, value);
}

pub fn deinit(self: *Packet25EntityPainting, gpa: std.mem.Allocator) void {
    if (self.title) |title| gpa.free(title);
}

/// java: Packet25EntityPainting.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet25EntityPainting, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
    const gpa = self.base.gpa;
    const title = try Packet.readString(gpa, r, EnumArt.max_art_title_length);
    if (self.title) |old| gpa.free(old);
    self.title = title;
    self.x_position = try r.takeInt(i32, .big);
    self.y_position = try r.takeInt(i32, .big);
    self.z_position = try r.takeInt(i32, .big);
    self.direction = try r.takeInt(i32, .big);
}

/// java: Packet25EntityPainting.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet25EntityPainting, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
    try Packet.writeString(self.title.?, w);
    try w.writeInt(i32, self.x_position, .big);
    try w.writeInt(i32, self.y_position, .big);
    try w.writeInt(i32, self.z_position, .big);
    try w.writeInt(i32, self.direction, .big);
}

/// java: Packet25EntityPainting.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet25EntityPainting, handler: NetHandler) void {
    handler.handlePainting(self);
}

/// java: Packet25EntityPainting.getPacketSize()I
pub fn getPacketSize(_: *Packet25EntityPainting) i32 {
    return 24;
}
