const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const ModelBase = mc.ModelBase;
const Renderer = mc.ModelRenderer;
const Tessellator = mc.Tessellator;
const Quad = mc.TexturedQuad;
const Vertex = mc.PositionTextureVertex;

// The text the Java side builds: the GL calls, poses and geometry.
var log: std.ArrayList(u8) = .empty;
var lists: i32 = 0;
// The vertex data of the draw in progress.
var vertices: []const u8 = &.{};

fn print(comptime format: []const u8, args: anytype) void {
    log.print(std.testing.allocator, format, args) catch @panic("OOM");
}

fn printFloat(v: f32) void {
    print("{x:0>8}", .{@as(u32, if (std.math.isNan(v)) 0x7fc00000 else @bitCast(v))});
}

fn printDouble(v: f64) void {
    print("{x:0>16} ", .{@as(u64, if (std.math.isNan(v)) 0x7ff8000000000000 else @bitCast(v))});
}

fn printFloats(name: []const u8, values: []const f32) void {
    print("{s}", .{name});
    for (values) |v| {
        print(" ", .{});
        printFloat(v);
    }
    print("\n", .{});
}

fn rendererSink(call: Renderer.GL11.Call) void {
    switch (call) {
        .new_list => |l| print("newlist {d} {d}\n", .{ l.list, l.mode }),
        .end_list => print("endlist\n", .{}),
        .call_list => |l| print("call {d}\n", .{l}),
        .push_matrix => print("push\n", .{}),
        .pop_matrix => print("pop\n", .{}),
        .translatef => |v| printFloats("translate", &v),
        .rotatef => |v| printFloats("rotate", &v),
        .color3f => |v| printFloats("color", &v),
    }
}

fn tessellatorSink(call: Tessellator.GL11.Call) void {
    switch (call) {
        .vertex_pointer => |p| vertices = p.data,
        .draw_arrays => |d| {
            print("draw {d} {d}", .{ d.mode, d.count });
            for (0..@intCast(d.count)) |v| {
                for ([_]usize{ 0, 1, 2, 3, 4, 6 }) |slot| {
                    const at = (v * 8 + slot) * 4;
                    print(" {x:0>8}", .{std.mem.readInt(u32, vertices[at..][0..4], .little)});
                }
            }
            print("\n", .{});
        },
        else => {},
    }
}

fn genLists(count: i32) i32 {
    std.debug.assert(count == 1);
    lists += 1;
    return lists;
}

fn vertex(v: Vertex) void {
    printDouble(v.vector3d.x_coord);
    printDouble(v.vector3d.y_coord);
    printDouble(v.vector3d.z_coord);
    printFloat(v.texture_position_x);
    print(" ", .{});
    printFloat(v.texture_position_y);
    print(" ", .{});
}

fn quad(q: *const Quad) void {
    for (q.vertex_positions) |v| vertex(v);
}

fn geometry(r: *const Renderer) void {
    print("{d} {d} {} ", .{ r.texture_offset_x, r.texture_offset_y, r.mirror });
    for (r.corners.?) |v| vertex(v);
    for (&r.faces.?) |*q| quad(q);
    print("\n", .{});
}

fn pose(r: *const Renderer) void {
    for ([_]f32{ r.rotation_point_x, r.rotation_point_y, r.rotation_point_z, r.rotate_angle_x, r.rotate_angle_y, r.rotate_angle_z }) |v| {
        printFloat(v);
        print(" ", .{});
    }
    print("\n", .{});
}

// The renderers of a model in the order of the Java fields, superclass first.
fn each(model: anytype, comptime f: fn (*const Renderer) void) usize {
    const T = std.meta.Child(@TypeOf(model));
    var count: usize = 0;
    if (@hasDecl(T, "Base") and T.Base != ModelBase) count += each(&model.base, f);
    const info = @typeInfo(T).@"struct";
    inline for (info.field_names, info.field_types) |name, Field| {
        if (Field == Renderer) {
            f(&@field(model, name));
            count += 1;
        } else if (Field == ?Renderer) {
            if (@field(model, name)) |*r| {
                f(r);
                count += 1;
            }
        } else switch (@typeInfo(Field)) {
            .array => |a| if (a.child == Renderer) {
                for (&@field(model, name)) |*r| {
                    f(r);
                    count += 1;
                }
            },
            else => {},
        }
    }
    return count;
}

const Model = union(enum) {
    biped: mc.ModelBiped,
    boat: mc.ModelBoat,
    chicken: mc.ModelChicken,
    cow: mc.ModelCow,
    creeper: mc.ModelCreeper,
    ghast: mc.ModelGhast,
    minecart: mc.ModelMinecart,
    pig: mc.ModelPig,
    quadruped: mc.ModelQuadruped,
    sheep1: mc.ModelSheep1,
    sheep2: mc.ModelSheep2,
    skeleton: mc.ModelSkeleton,
    slime: mc.ModelSlime,
    spider: mc.ModelSpider,
    squid: mc.ModelSquid,
    wolf: mc.ModelWolf,
    zombie: mc.ModelZombie,

    fn make(gpa: std.mem.Allocator, id: i32, a: f32, b: f32, n: i32) Model {
        return switch (id) {
            0 => .{ .biped = .init(gpa) },
            1 => .{ .biped = .initExpanded(gpa, a) },
            2 => .{ .biped = .initOffset(gpa, a, b) },
            3 => .{ .boat = .init(gpa) },
            4 => .{ .chicken = .init(gpa) },
            5 => .{ .cow = .init(gpa) },
            6 => .{ .creeper = .init(gpa) },
            7 => .{ .creeper = .initExpanded(gpa, a) },
            8 => .{ .ghast = .init(gpa) },
            9 => .{ .minecart = .init(gpa) },
            10 => .{ .pig = .init(gpa) },
            11 => .{ .pig = .initExpanded(gpa, a) },
            12 => .{ .quadruped = .init(gpa, n, a) },
            13 => .{ .sheep1 = .init(gpa) },
            14 => .{ .sheep2 = .init(gpa) },
            15 => .{ .skeleton = .init(gpa) },
            16, 17 => .{ .slime = .init(gpa, n) },
            18 => .{ .spider = .init(gpa) },
            19 => .{ .squid = .init(gpa) },
            20 => .{ .wolf = .init(gpa) },
            21 => .{ .zombie = .init(gpa) },
            else => unreachable,
        };
    }

    fn base(self: *Model) *ModelBase {
        return switch (self.*) {
            inline else => |*m| oop.cast(ModelBase, m),
        };
    }

    fn asBiped(self: *Model) ?*mc.ModelBiped {
        return switch (self.*) {
            .biped => |*m| m,
            .zombie => |*m| &m.base,
            .skeleton => |*m| &m.base.base,
            else => null,
        };
    }

    fn visit(self: *Model, comptime f: fn (*const Renderer) void) usize {
        return switch (self.*) {
            inline else => |*m| each(m, f),
        };
    }
};

fn expectLog(r: *const fixture.Record, i: usize) !void {
    try r.expectHashBytes(i, log.items);
    log.clearRetainingCapacity();
}

fn expectPosesAndCalls(r: *const fixture.Record, model: *Model) !void {
    // The calls are in the log already; the poses go after them and are compared first.
    const calls = log.items.len;
    _ = model.visit(pose);
    try r.expectHashBytes(0, log.items[calls..]);
    try r.expectHashBytes(1, log.items[0..calls]);
    log.clearRetainingCapacity();
}

const FakeWorld = struct {
    brightness: f32 = 0,

    fn exist(_: *anyopaque, _: i32, _: i32, _: i32, _: i32, _: i32, _: i32) bool {
        return true;
    }

    fn light(ptr: *anyopaque, _: i32, _: i32, _: i32) f32 {
        const self: *FakeWorld = @ptrCast(@alignCast(ptr));
        return self.brightness;
    }
};

test "models pose and draw as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    defer log.clearAndFree(gpa);

    Renderer.GL11.sink = rendererSink;
    defer Renderer.GL11.sink = null;
    Tessellator.GL11.sink = tessellatorSink;
    defer Tessellator.GL11.sink = null;
    mc.GLAllocation.GL11.gen_lists = genLists;
    defer mc.GLAllocation.GL11.gen_lists = null;
    lists = 0;
    // The list names GLAllocation keeps are the game's to free.
    const kept = mc.GLAllocation.display_lists.items.len;
    defer {
        mc.GLAllocation.display_lists.shrinkRetainingCapacity(kept);
        if (kept == 0) mc.GLAllocation.display_lists.clearAndFree(gpa);
    }

    var fake: FakeWorld = .{};
    var vtable: mc.World.Hooks.VTable = undefined;
    vtable.checkChunksExist = FakeWorld.exist;
    vtable.getLightBrightness = FakeWorld.light;
    var world: mc.World = .{ .rand = .init(0), .gpa = gpa };
    world.hooks = .{ .ptr = &fake, .vtable = &vtable };
    const wolf = mc.EntityWolf.init(&world);
    defer wolf.destroy();

    var model: Model = undefined;
    var box: Renderer = undefined;
    var bed_row: usize = 0;

    var it = fixture.iter(@embedFile("fixtures/Models.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            model = .make(gpa, r.arg(i32, 0), r.arg(f32, 1), r.arg(f32, 2), r.arg(i32, 3));
        } else if (r.is("render") or r.is("angles")) {
            const base = model.base();
            base.on_ground = r.arg(f32, 6);
            base.is_riding = r.arg(bool, 7);
            if (model.asBiped()) |biped| {
                biped.field_1279_h = r.arg(bool, 8);
                biped.field_1278_i = r.arg(bool, 9);
                biped.is_sneak = r.arg(bool, 10);
            }
            const args = .{ r.arg(f32, 0), r.arg(f32, 1), r.arg(f32, 2), r.arg(f32, 3), r.arg(f32, 4), r.arg(f32, 5) };
            if (r.is("render")) {
                oop.virtual(ModelBase, "render", base, args);
            } else {
                oop.virtual(ModelBase, "setRotationAngles", base, args);
            }
            try expectPosesAndCalls(r, &model);
        } else if (r.is("renderEars")) {
            model.asBiped().?.renderEars(r.arg(f32, 0));
            try expectPosesAndCalls(r, &model);
        } else if (r.is("renderCloak")) {
            model.asBiped().?.renderCloak(r.arg(f32, 0));
            try expectPosesAndCalls(r, &model);
        } else if (r.is("living")) {
            var state: [4]f32 = undefined;
            _ = fixture.parseArray(f32, r.args[3], &state);
            wolf.setWolfAngry(r.arg(bool, 0));
            wolf.setWolfSitting(r.arg(bool, 1));
            wolf.is_wolf_shaking = r.arg(bool, 2);
            wolf.time_wolf_is_shaking = state[0];
            wolf.prev_time_wolf_is_shaking = state[1];
            wolf.field_25048_b = state[2];
            wolf.field_25054_c = state[3];
            fake.brightness = r.arg(f32, 4);
            const living = oop.cast(mc.EntityLiving, wolf);
            oop.virtual(ModelBase, "setLivingAnimations", model.base(), .{ living, r.arg(f32, 5), r.arg(f32, 6), r.arg(f32, 7) });
            try expectPosesAndCalls(r, &model);
        } else if (r.is("geometry")) {
            try std.testing.expectEqual(r.arg(i32, 0), @as(i32, @intCast(model.visit(geometry))));
            try expectLog(r, 0);
        } else if (r.is("box")) {
            box = .init(gpa, r.arg(i32, 0), r.arg(i32, 1));
            box.mirror = r.arg(bool, 2);
            const x = r.arg(f32, 4);
            const y = r.arg(f32, 5);
            const z = r.arg(f32, 6);
            if (r.arg(bool, 3)) {
                box.addBox(x, y, z, r.arg(i32, 7), r.arg(i32, 8), r.arg(i32, 9));
            } else {
                box.addBoxExpanded(x, y, z, r.arg(i32, 7), r.arg(i32, 8), r.arg(i32, 9), r.arg(f32, 10));
            }
            geometry(&box);
            try expectLog(r, 0);
        } else if (r.is("part")) {
            const scale = r.arg(f32, 1);
            box.setRotationPoint(r.arg(f32, 2), r.arg(f32, 3), r.arg(f32, 4));
            box.rotate_angle_x = r.arg(f32, 5);
            box.rotate_angle_y = r.arg(f32, 6);
            box.rotate_angle_z = r.arg(f32, 7);
            box.show_model = r.arg(bool, 8);
            box.field_1402_i = r.arg(bool, 9);
            switch (r.arg(i32, 0)) {
                0 => box.render(scale),
                1 => box.renderWithRotation(scale),
                else => box.postRender(scale),
            }
            try expectLog(r, 0);
        } else if (r.is("quad")) {
            var in: [20]f32 = undefined;
            _ = fixture.parseArray(f32, r.args[0], &in);
            var points: [4]Vertex = undefined;
            for (&points, 0..) |*p, i| p.* = .init(in[i * 5], in[i * 5 + 1], in[i * 5 + 2], in[i * 5 + 3], in[i * 5 + 4]);
            var uv: [4]i32 = undefined;
            _ = fixture.parseArray(i32, r.args[2], &uv);
            var q: Quad = if (r.arg(bool, 1)) .initMapped(points, uv[0], uv[1], uv[2], uv[3]) else .init(points);
            if (r.arg(bool, 3)) q.flipFace();
            q.invert_normal = r.arg(bool, 4);
            q.draw(&Tessellator.instance, r.arg(f32, 5));
            const calls = log.items.len;
            quad(&q);
            try r.expect(i32, 0, q.n_vertices);
            try r.expectHashBytes(1, log.items[calls..]);
            try r.expectHashBytes(2, log.items[0..calls]);
            log.clearRetainingCapacity();
        } else if (r.is("field_22280_a")) {
            var row: [4]i32 = undefined;
            try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &row), &mc.ModelBed.field_22280_a);
        } else if (r.is("field_22279_b")) {
            var row: [4]i32 = undefined;
            try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &row), &mc.ModelBed.field_22279_b);
        } else if (r.is("bedDirection")) {
            var row: [6]i32 = undefined;
            try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &row), &mc.ModelBed.bed_direction[bed_row]);
            bed_row += 1;
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
