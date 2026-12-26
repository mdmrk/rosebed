const std = @import("std");

const ItemStack = @import("../item/ItemStack.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet15Place = @This();

pub const Base = Packet;
pub const packet_id: i32 = 15;

base: Packet = undefined,
x_position: i32 = 0,
y_position: i32 = 0,
z_position: i32 = 0,
direction: i32 = 0,
item_stack: ?ItemStack = null,
// The player's own stack: placing the block takes one from it before this packet is written.
held: ?*const ItemStack = null,

/// java: Packet15Place.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet15Place {
    return Packet.create(Packet15Place, gpa, .{});
}

/// java: Packet15Place.<init>(IIIILItemStack;)V
pub fn initPlace(gpa: std.mem.Allocator, x: i32, y: i32, z: i32, direction: i32, item_stack: ?ItemStack) !*Packet15Place {
    return Packet.create(Packet15Place, gpa, .{ .x_position = x, .y_position = y, .z_position = z, .direction = direction, .item_stack = item_stack });
}

/// java: Packet15Place.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet15Place, r: *std.Io.Reader) !void {
    self.x_position = try r.takeInt(i32, .big);
    self.y_position = try Packet.stream.read(r);
    self.z_position = try r.takeInt(i32, .big);
    self.direction = try Packet.stream.read(r);
    const id = try r.takeInt(i16, .big);
    if (id >= 0) {
        const count = try r.takeInt(i8, .big);
        const damage = try r.takeInt(i16, .big);
        self.item_stack = ItemStack.init(id, count, damage);
    } else {
        self.item_stack = null;
    }
}

/// java: Packet15Place.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet15Place, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.x_position, .big);
    try Packet.stream.write(w, self.y_position);
    try w.writeInt(i32, self.z_position, .big);
    try Packet.stream.write(w, self.direction);
    if (if (self.held) |held| held.* else self.item_stack) |stack| {
        try Packet.stream.writeShort(w, stack.item_id);
        try Packet.stream.write(w, stack.stack_size);
        try Packet.stream.writeShort(w, stack.getItemDamage());
    } else {
        try Packet.stream.writeShort(w, -1);
    }
}

/// java: Packet15Place.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet15Place, handler: NetHandler) void {
    handler.handlePlace(self);
}

/// java: Packet15Place.getPacketSize()I
pub fn getPacketSize(_: *Packet15Place) i32 {
    return 15;
}
