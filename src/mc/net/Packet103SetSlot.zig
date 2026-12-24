const std = @import("std");

const ItemStack = @import("../item/ItemStack.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet103SetSlot = @This();

pub const Base = Packet;
pub const packet_id: i32 = 103;

base: Packet = undefined,
window_id: i32 = 0,
item_slot: i32 = 0,
my_item_stack: ?ItemStack = null,

/// java: Packet103SetSlot.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet103SetSlot {
    return Packet.create(Packet103SetSlot, gpa, .{});
}

/// java: Packet103SetSlot.<init>(IILItemStack;)V (server only)
pub fn initSlot(gpa: std.mem.Allocator, window_id: i32, item_slot: i32, stack: ?*const ItemStack) !*Packet103SetSlot {
    return Packet.create(Packet103SetSlot, gpa, .{ .window_id = window_id, .item_slot = item_slot, .my_item_stack = if (stack) |s| s.copy() else null });
}

/// java: Packet103SetSlot.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet103SetSlot, r: *std.Io.Reader) !void {
    self.window_id = try r.takeInt(i8, .big);
    self.item_slot = try r.takeInt(i16, .big);
    const id = try r.takeInt(i16, .big);
    if (id >= 0) {
        const count = try r.takeInt(i8, .big);
        const damage = try r.takeInt(i16, .big);
        self.my_item_stack = ItemStack.init(id, count, damage);
    } else {
        self.my_item_stack = null;
    }
}

/// java: Packet103SetSlot.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet103SetSlot, w: *std.Io.Writer) !void {
    try Packet.stream.write(w, self.window_id);
    try Packet.stream.writeShort(w, self.item_slot);
    if (self.my_item_stack) |stack| {
        try Packet.stream.writeShort(w, stack.item_id);
        try Packet.stream.write(w, stack.stack_size);
        try Packet.stream.writeShort(w, stack.getItemDamage());
    } else {
        try Packet.stream.writeShort(w, -1);
    }
}

/// java: Packet103SetSlot.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet103SetSlot, handler: NetHandler) void {
    handler.handleSetSlot(self);
}

/// java: Packet103SetSlot.getPacketSize()I
pub fn getPacketSize(_: *Packet103SetSlot) i32 {
    return 8;
}
