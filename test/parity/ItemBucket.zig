const std = @import("std");

const oop = @import("java").oop;
const mc = @import("mc");
const Item = mc.Item;
const World = mc.World;

const fixture = @import("fixture.zig");

const Pond = struct {
    hit: ?mc.MovingObjectPosition,
    can_mine: bool,
    salt: i32,
    world: World,
    log: [1024]u8 = undefined,
    length: usize = 0,

    fn of(p: *anyopaque) *Pond {
        return @ptrCast(@alignCast(p));
    }

    fn print(self: *Pond, comptime fmt: []const u8, args: anytype) void {
        const s = std.fmt.bufPrint(self.log[self.length..], fmt, args) catch unreachable;
        self.length += s.len;
    }

    fn hex(v: f64) u64 {
        return @bitCast(v);
    }

    fn trace(p: *anyopaque, a: mc.Vec3D, b: mc.Vec3D, liquids: bool) ?mc.MovingObjectPosition {
        const self = of(p);
        self.print("ray(", .{});
        for ([_]f64{ a.x_coord, a.y_coord, a.z_coord, b.x_coord, b.y_coord, b.z_coord }) |d| self.print("{x:0>16},", .{hex(d)});
        self.print("{});", .{liquids});
        return self.hit;
    }

    fn mine(world: *World, x: i32, y: i32, z: i32) bool {
        const self: *Pond = @fieldParentPtr("world", world);
        self.print("mine({d},{d},{d});", .{ x, y, z });
        return self.can_mine;
    }

    fn noise(self: *Pond, x: i32, y: i32, z: i32, n: i32) i32 {
        return @mod(x *% 7 +% y *% 3 +% z *% 5 +% self.salt *% (x +% 2 *% z +% y +% 1), n);
    }

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const ids = [_]i32{ 0, 1, 8, 9, 10, 11, 20, 37, 78 };
        return ids[@intCast(of(p).noise(x, y, z, ids.len))];
    }

    fn getBlockMetadata(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return if (of(p).noise(x, y + 1, z, 4) == 0) 3 else 0;
    }

    fn set(p: *anyopaque, x: i32, y: i32, z: i32, id: i32) bool {
        of(p).print("set({d},{d},{d},{d});", .{ x, y, z, id });
        return true;
    }

    fn setBoth(p: *anyopaque, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
        of(p).print("setm({d},{d},{d},{d},{d});", .{ x, y, z, id, meta });
        return true;
    }

    fn sound(p: *anyopaque, x: f64, y: f64, z: f64, name: []const u8, volume: f32, pitch: f32) void {
        const v: i32 = @bitCast(volume);
        const q: i32 = @bitCast(pitch);
        of(p).print("sound({x:0>16},{x:0>16},{x:0>16},{s},{d},{d});", .{ hex(x), hex(y), hex(z), name, v, q });
    }

    fn particle(p: *anyopaque, name: []const u8, x: f64, y: f64, z: f64, _: f64, _: f64, _: f64) void {
        const bx: i32 = @intFromFloat(@floor(x));
        const by: i32 = @intFromFloat(@floor(y));
        const bz: i32 = @intFromFloat(@floor(z));
        of(p).print("particle({s},{d},{d},{d});", .{ name, bx, by, bz });
    }
};

test "a bucket fills and empties like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    const Block = mc.Block;
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    mc.Material.clinit();
    mc.Blocks.clinit();
    var vtable: World.Hooks.VTable = undefined;
    vtable.rayTraceBlocks_do = Pond.trace;
    vtable.getBlockId = Pond.getBlockId;
    vtable.getBlockMetadata = Pond.getBlockMetadata;
    vtable.setBlockWithNotify = Pond.set;
    vtable.setBlockAndMetadataWithNotify = Pond.setBoth;
    vtable.playSoundEffect = Pond.sound;
    vtable.spawnParticle = Pond.particle;
    var buckets: [4]mc.ItemBucket = undefined;
    defer @memset(Item.itemsList[1256..1260], null);
    var it = fixture.iter(@embedFile("fixtures/ItemBucket.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            const bucket = &buckets[@intCast(r.arg(i32, 0) - 1000)];
            bucket.init(r.arg(i32, 0), r.arg(i32, 1));
            try r.expect(i32, 0, bucket.base.getItemStackLimit());
        } else if (r.is("use")) {
            const kind = r.arg(i32, 12);
            var pond: Pond = .{ .hit = null, .can_mine = r.arg(bool, 18), .salt = r.arg(i32, 17), .world = .{ .rand = .init(r.arg(i64, 20)) } };
            if (kind != 0) {
                pond.hit = .initTile(r.arg(i32, 13), r.arg(i32, 14), r.arg(i32, 15), r.arg(i32, 16), .createVector(0, 0, 0));
                if (kind == 1) pond.hit.?.type_of_hit = .entity;
            }
            pond.world.hooks = .{ .ptr = &pond, .vtable = &vtable };
            pond.world.mine_check = Pond.mine;
            pond.world.hell_world = r.arg(bool, 19);
            var player: mc.EntityPlayer = .{};
            const e = &player.base.base;
            e.prev_rotation_pitch = r.arg(f32, 0);
            e.rotation_pitch = r.arg(f32, 1);
            e.prev_rotation_yaw = r.arg(f32, 2);
            e.rotation_yaw = r.arg(f32, 3);
            e.prev_pos_x = r.arg(f64, 4);
            e.pos_x = r.arg(f64, 5);
            e.prev_pos_y = r.arg(f64, 6);
            e.pos_y = r.arg(f64, 7);
            e.prev_pos_z = r.arg(f64, 8);
            e.pos_z = r.arg(f64, 9);
            e.y_offset = r.arg(f32, 10);
            const bucket = &buckets[@intCast(r.arg(i32, 11))];
            var stack: mc.ItemStack = .init(bucket.base.shifted_index, 1, 0);
            const result = oop.virtual(Item, "onItemRightClick", &bucket.base, .{ &stack, &pond.world, &player });
            defer if (result != &stack) std.heap.smp_allocator.destroy(result);
            try r.expect(bool, 0, result == &stack);
            try r.expect(i32, 1, result.item_id);
            try r.expect(i32, 2, result.stack_size);
            try r.expect(i32, 3, result.getItemDamage());
            try r.expect(i32, 4, stack.stack_size);
            try r.expect([]const u8, 5, pond.log[0..pond.length]);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
