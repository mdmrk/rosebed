const std = @import("std");

const ItemStack = @import("../item/ItemStack.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet104WindowItems = @This();

pub const Base = Packet;
pub const packet_id: i32 = 104;

base: Packet = undefined,
window_id: i32 = 0,
item_stack: ?[]?ItemStack = null,

/// java: Packet104WindowItems.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet104WindowItems {
    return Packet.create(Packet104WindowItems, gpa, .{});
}

/// java: Packet104WindowItems.<init>(ILjava/util/List;)V (server only)
pub fn initItems(gpa: std.mem.Allocator, window_id: i32, list: []const ?*const ItemStack) !*Packet104WindowItems {
    const stacks = try gpa.alloc(?ItemStack, list.len);
    errdefer gpa.free(stacks);
    for (stacks, list) |*stack, item| stack.* = if (item) |s| s.copy() else null;
    return Packet.create(Packet104WindowItems, gpa, .{ .window_id = window_id, .item_stack = stacks });
}

pub fn deinit(self: *Packet104WindowItems, gpa: std.mem.Allocator) void {
    if (self.item_stack) |stacks| gpa.free(stacks);
}

/// java: Packet104WindowItems.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet104WindowItems, r: *std.Io.Reader) !void {
    self.window_id = try r.takeInt(i8, .big);
    const count = try r.takeInt(i16, .big);
    if (count < 0) return error.NegativeArraySize;
    const gpa = self.base.gpa;
    const stacks = try gpa.alloc(?ItemStack, @intCast(count));
    @memset(stacks, null);
    if (self.item_stack) |old| gpa.free(old);
    self.item_stack = stacks;

    for (stacks) |*stack| {
        const id = try r.takeInt(i16, .big);
        if (id >= 0) {
            const size = try r.takeInt(i8, .big);
            const damage = try r.takeInt(i16, .big);
            stack.* = ItemStack.init(id, size, damage);
        }
    }
}

/// java: Packet104WindowItems.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet104WindowItems, w: *std.Io.Writer) !void {
    try Packet.stream.write(w, self.window_id);
    const stacks = self.item_stack orelse return error.NullPointer;
    try Packet.stream.writeShort(w, @truncate(@as(i64, @intCast(stacks.len))));

    for (stacks) |maybe| {
        if (maybe) |stack| {
            try Packet.stream.writeShort(w, stack.item_id);
            try Packet.stream.write(w, stack.stack_size);
            try Packet.stream.writeShort(w, stack.getItemDamage());
        } else {
            try Packet.stream.writeShort(w, -1);
        }
    }
}

/// java: Packet104WindowItems.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet104WindowItems, handler: NetHandler) void {
    handler.handleWindowItems(self);
}

/// java: Packet104WindowItems.getPacketSize()I
pub fn getPacketSize(self: *Packet104WindowItems) i32 {
    return 3 +% @as(i32, @intCast(self.item_stack.?.len)) *% 5;
}
