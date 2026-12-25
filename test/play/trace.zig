//! What both players write: Java's names of things, and the state of a world tick by tick.

const std = @import("std");

const java = @import("java");
const mc = @import("mc");
const oop = java.oop;

const Entity = mc.Entity;
const EntityLiving = mc.EntityLiving;
const IInventory = mc.IInventory;
const ItemStack = mc.ItemStack;
const TileEntity = mc.TileEntity;
const World = mc.World;

const gpa = std.heap.smp_allocator;

pub var log: std.ArrayList(u8) = .empty;

// Java's names, where the port's differ or have none.
fn className(comptime T: type) []const u8 {
    const full = @typeName(T);
    return full[if (std.mem.lastIndexOfScalar(u8, full, '.')) |dot| dot + 1 else 0..];
}

pub fn entityName(e: *const Entity) []const u8 {
    return switch (e.kind) {
        inline else => |k| comptime className(k.Type()),
    };
}

pub fn tileName(t: *const TileEntity) []const u8 {
    return switch (t.kind) {
        inline else => |k| comptime className(k.Type()),
    };
}

pub fn line(tag: []const u8, values: anytype) void {
    text("{s}", .{tag});
    inline for (values) |v| switch (@typeInfo(@TypeOf(v))) {
        .float => |f| {
            const U = @Int(.unsigned, f.bits);
            const nan: U = if (f.bits == 32) 0x7fc00000 else 0x7ff8000000000000;
            text(" {x}", .{if (std.math.isNan(v)) nan else @as(U, @bitCast(v))});
        },
        .bool => text(" {d}", .{@intFromBool(v)}),
        .int, .comptime_int => text(" {d}", .{v}),
        else => text(" {s}", .{v}),
    };
    text("\n", .{});
}

pub fn text(comptime format: []const u8, args: anytype) void {
    log.print(gpa, format, args) catch @panic("OOM");
}

pub fn newStack(id: i32, count: i32, damage: i32) !*ItemStack {
    const s = try gpa.create(ItemStack);
    s.* = .init(id, count, damage);
    return s;
}

pub fn stackText(buffer: []u8, stack: ?*const ItemStack) []const u8 {
    const s = stack orelse return "-";
    return std.fmt.bufPrint(buffer, "{d}:{d}:{d}", .{ s.item_id, s.stack_size, s.getItemDamage() }) catch unreachable;
}

pub fn inventory(t: *TileEntity) ?IInventory {
    return switch (t.kind) {
        .chest => .from(mc.TileEntityChest, oop.cast(mc.TileEntityChest, t)),
        .dispenser => .from(mc.TileEntityDispenser, oop.cast(mc.TileEntityDispenser, t)),
        .furnace => .from(mc.TileEntityFurnace, oop.cast(mc.TileEntityFurnace, t)),
        else => null,
    };
}

pub fn header(world: *World) void {
    line("t", .{ world.getWorldTime(), world.rand.seed, world.scheduled_tick_set.count(), world.lighting_to_update.items.len });
}

pub fn entity(e: *Entity) void {
    var buffer: [64]u8 = undefined;
    line("e", .{ e.entity_id, entityName(e), e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z, e.rotation_yaw, e.rotation_pitch, e.on_ground, e.is_dead, e.fire, e.air, e.rand.seed });
    if (oop.instanceOf(EntityLiving, e)) line(" health", .{oop.cast(EntityLiving, e).health});
    if (e.kind == .item) {
        const item = oop.cast(mc.EntityItem, e);
        line(" item", .{ stackText(&buffer, &item.item), item.age });
    }
}

pub fn state(world: *World) void {
    var buffer: [64]u8 = undefined;
    header(world);
    for (world.loaded_entity_list.items) |e| entity(e);
    for (world.loaded_tile_entity_list.items) |t| {
        line("b", .{ t.x_coord, t.y_coord, t.z_coord, tileName(t) });
        const slots = inventory(t) orelse continue;
        text(" slots", .{});
        var k: i32 = 0;
        while (k < slots.getSizeInventory()) : (k += 1) {
            if (slots.getStackInSlot(k)) |s| text(" {d}={s}", .{ k, stackText(&buffer, s) });
        }
        text("\n", .{});
    }
}

pub fn contents(slots: IInventory) void {
    var buffer: [64]u8 = undefined;
    text(" [", .{});
    var k: i32 = 0;
    while (k < slots.getSizeInventory()) : (k += 1) {
        if (slots.getStackInSlot(k)) |s| text("{d}={s},", .{ k, stackText(&buffer, s) });
    }
    text("]", .{});
}

/// `state` as the whole client and server write it.
pub fn worldState(world: *World) void {
    header(world);
    for (world.loaded_entity_list.items) |e| entity(e);
    for (world.loaded_tile_entity_list.items) |t| {
        text("b {d} {d} {d} {s}", .{ t.x_coord, t.y_coord, t.z_coord, tileName(t) });
        if (inventory(t)) |slots| contents(slots) else text(" ", .{});
        text("\n", .{});
    }
}
