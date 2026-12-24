const std = @import("std");

const ItemStack = @import("../item/ItemStack.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet5PlayerInventory = @This();

pub const Base = Packet;
pub const packet_id: i32 = 5;

base: Packet = undefined,
entity_id: i32 = 0,
slot: i32 = 0,
item_id: i32 = 0,
item_damage: i32 = 0,

/// java: Packet5PlayerInventory.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet5PlayerInventory {
    return Packet.create(Packet5PlayerInventory, gpa, .{});
}

/// java: Packet5PlayerInventory.<init>(IILItemStack;)V
pub fn initItem(gpa: std.mem.Allocator, entity_id: i32, slot: i32, stack: ?*const ItemStack) !*Packet5PlayerInventory {
    var value: Packet5PlayerInventory = .{ .entity_id = entity_id, .slot = slot };
    if (stack) |s| {
        value.item_id = s.item_id;
        value.item_damage = s.getItemDamage();
    } else {
        value.item_id = -1;
        value.item_damage = 0;
    }
    return Packet.create(Packet5PlayerInventory, gpa, value);
}

/// java: Packet5PlayerInventory.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet5PlayerInventory, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
    self.slot = try r.takeInt(i16, .big);
    self.item_id = try r.takeInt(i16, .big);
    self.item_damage = try r.takeInt(i16, .big);
}

/// java: Packet5PlayerInventory.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet5PlayerInventory, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
    try Packet.stream.writeShort(w, self.slot);
    try Packet.stream.writeShort(w, self.item_id);
    try Packet.stream.writeShort(w, self.item_damage);
}

/// java: Packet5PlayerInventory.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet5PlayerInventory, handler: NetHandler) void {
    handler.handlePlayerInventory(self);
}

/// java: Packet5PlayerInventory.getPacketSize()I
pub fn getPacketSize(_: *Packet5PlayerInventory) i32 {
    return 8;
}
