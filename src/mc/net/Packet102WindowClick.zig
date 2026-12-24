const std = @import("std");

const ItemStack = @import("../item/ItemStack.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet102WindowClick = @This();

pub const Base = Packet;
pub const packet_id: i32 = 102;

base: Packet = undefined,
window_id: i32 = 0,
inventory_slot: i32 = 0,
mouse_click: i32 = 0,
action: i16 = 0,
item_stack: ?ItemStack = null,
field_27050_f: bool = false,

/// java: Packet102WindowClick.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet102WindowClick {
    return Packet.create(Packet102WindowClick, gpa, .{});
}

/// java: Packet102WindowClick.<init>(IIIZLItemStack;S)V (client only)
pub fn initClick(gpa: std.mem.Allocator, window_id: i32, inventory_slot: i32, mouse_click: i32, shift: bool, item_stack: ?ItemStack, action: i16) !*Packet102WindowClick {
    return Packet.create(Packet102WindowClick, gpa, .{
        .window_id = window_id,
        .inventory_slot = inventory_slot,
        .mouse_click = mouse_click,
        .item_stack = item_stack,
        .action = action,
        .field_27050_f = shift,
    });
}

/// java: Packet102WindowClick.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet102WindowClick, r: *std.Io.Reader) !void {
    self.window_id = try r.takeInt(i8, .big);
    self.inventory_slot = try r.takeInt(i16, .big);
    self.mouse_click = try r.takeInt(i8, .big);
    self.action = try r.takeInt(i16, .big);
    self.field_27050_f = try r.takeByte() != 0;
    const id = try r.takeInt(i16, .big);
    if (id >= 0) {
        const count = try r.takeInt(i8, .big);
        const damage = try r.takeInt(i16, .big);
        self.item_stack = ItemStack.init(id, count, damage);
    } else {
        self.item_stack = null;
    }
}

/// java: Packet102WindowClick.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet102WindowClick, w: *std.Io.Writer) !void {
    try Packet.stream.write(w, self.window_id);
    try Packet.stream.writeShort(w, self.inventory_slot);
    try Packet.stream.write(w, self.mouse_click);
    try w.writeInt(i16, self.action, .big);
    try w.writeByte(@intFromBool(self.field_27050_f));
    if (self.item_stack) |stack| {
        try Packet.stream.writeShort(w, stack.item_id);
        try Packet.stream.write(w, stack.stack_size);
        try Packet.stream.writeShort(w, stack.getItemDamage());
    } else {
        try Packet.stream.writeShort(w, -1);
    }
}

/// java: Packet102WindowClick.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet102WindowClick, handler: NetHandler) void {
    handler.handleWindowClick(self);
}

/// java: Packet102WindowClick.getPacketSize()I
pub fn getPacketSize(_: *Packet102WindowClick) i32 {
    return 11;
}
