//! The GL calls of the ported renderers written as ModelsGL writes those of the game.

const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const Tessellator = mc.Tessellator;

pub var text: std.ArrayList(u8) = .empty;
pub var lists: i32 = 0;
var vertices: []const u8 = &.{};
var kept: usize = 0;

fn print(comptime fmt: []const u8, args: anytype) void {
    text.print(std.testing.allocator, fmt, args) catch @panic("out of memory");
}

fn floats(name: []const u8, values: []const f32) void {
    print("{s}", .{name});
    for (values) |v| print(" {x:0>8}", .{@as(u32, if (std.math.isNan(v)) 0x7fc00000 else @bitCast(v))});
    print("\n", .{});
}

fn renderer(call: mc.ModelRenderer.GL11.Call) void {
    switch (call) {
        .new_list => |l| print("newlist {d} {d}\n", .{ l.list, l.mode }),
        .end_list => print("endlist\n", .{}),
        .call_list => |l| print("call {d}\n", .{l}),
        .push_matrix => print("push\n", .{}),
        .pop_matrix => print("pop\n", .{}),
        .translatef => |v| floats("translate", &v),
        .rotatef => |v| floats("rotate", &v),
        .color3f => |v| floats("color", &v),
    }
}

fn font(call: mc.FontRenderer.GL11.Call) void {
    switch (call) {
        .new_list => |l| print("newlist {d} {d}\n", .{ l.list, l.mode }),
        .end_list => print("endlist\n", .{}),
        .call_lists => |l| {
            print("calllists", .{});
            for (l) |v| print(" {d}", .{v});
            print("\n", .{});
        },
        .push_matrix => print("push\n", .{}),
        .pop_matrix => print("pop\n", .{}),
        .translatef => |v| floats("translate", &v),
        .color3f => |v| floats("color", &v),
        .color4f => |v| floats("color4", &v),
        .bind_texture => |b| print("bind {d} {d}\n", .{ b.target, b.texture }),
    }
}

fn map(call: mc.MapItemRenderer.GL11.Call) void {
    switch (call) {
        .enable => |c| print("enable {d}\n", .{c}),
        .disable => |c| print("disable {d}\n", .{c}),
        .push_matrix => print("push\n", .{}),
        .pop_matrix => print("pop\n", .{}),
        .translatef => |v| floats("translate", &v),
        .rotatef => |v| floats("rotate", &v),
        .scalef => |v| floats("scale", &v),
        .bind_texture => |b| print("bind {d} {d}\n", .{ b.target, b.texture }),
    }
}

fn tessellator(call: Tessellator.GL11.Call) void {
    switch (call) {
        .vertex_pointer => |p| vertices = p.data,
        .draw_arrays => |d| {
            print("draw {d} {d}", .{ d.mode, d.count });
            for (0..@intCast(d.count)) |v| {
                for ([_]usize{ 0, 1, 2, 3, 4, 6 }) |slot| {
                    print(" {x:0>8}", .{std.mem.readInt(u32, vertices[(v * 8 + slot) * 4 ..][0..4], .little)});
                }
            }
            print("\n", .{});
        },
        else => {},
    }
}

fn allocateTexture(_: *mc.RenderEngine, _: java.ImageIO.Image) i32 {
    return 0;
}
fn bindTexture(_: *mc.RenderEngine, _: i32) void {}
fn getTexture(_: *mc.RenderEngine, _: []const u8) i32 {
    return 0;
}
fn subTexture(_: *mc.RenderEngine, _: []const i32, _: i32, _: i32, _: i32) void {}

// The engine of the fixtures, which override these methods and upload nothing.
pub const engine_hooks: mc.RenderEngine.Hooks = .{
    .allocateAndSetupTexture = allocateTexture,
    .bindTexture = bindTexture,
    .getTexture = getTexture,
    .func_28150_a = subTexture,
};

fn genLists(_: i32) i32 {
    lists += 1;
    return lists;
}

pub fn start() void {
    lists = 0;
    text.clearRetainingCapacity();
    kept = mc.GLAllocation.display_lists.items.len;
    mc.ModelRenderer.GL11.sink = renderer;
    mc.FontRenderer.GL11.sink = font;
    mc.MapItemRenderer.GL11.sink = map;
    Tessellator.GL11.sink = tessellator;
    mc.GLAllocation.GL11.gen_lists = genLists;
}

pub fn stop() void {
    mc.ModelRenderer.GL11.sink = null;
    mc.FontRenderer.GL11.sink = null;
    mc.MapItemRenderer.GL11.sink = null;
    Tessellator.GL11.sink = null;
    mc.GLAllocation.GL11.gen_lists = null;
    // The list names GLAllocation keeps are the game's to free.
    mc.GLAllocation.display_lists.shrinkRetainingCapacity(kept);
    if (kept == 0) mc.GLAllocation.display_lists.clearAndFree(std.testing.allocator);
    text.clearAndFree(std.testing.allocator);
}
