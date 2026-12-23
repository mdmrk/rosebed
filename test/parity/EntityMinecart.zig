const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Entity = mc.Entity;
const World = mc.World;
const Block = mc.Block;
const Cart = mc.EntityMinecart;
const Player = mc.EntityPlayer;
const Living = mc.EntityLiving;
const Item = mc.EntityItem;
const ItemStack = mc.ItemStack;

const gpa = std.testing.allocator;

fn noise(x: i32, y: i32, z: i32, salt: i32) i32 {
    var h: i32 = (x *% 73428767) ^ (y *% 9122713) ^ (z *% 42317861) ^ (salt *% 1234577);
    h ^= java.int.iushr(h, 13);
    h *%= 0x5bd1e995;
    h ^= java.int.iushr(h, 15);
    return h;
}

fn bits(v: f64) u64 {
    return @bitCast(v);
}

fn bits32(v: f32) u32 {
    return @bitCast(v);
}

const Fake = struct {
    world: World,
    salt: i32 = 0,
    log: std.ArrayList(u8) = .empty,
    near: [1]*Entity = undefined,
    near_len: usize = 0,
    found: [1]*Entity = undefined,

    fn from(p: *anyopaque) *Fake {
        return @ptrCast(@alignCast(p));
    }

    fn print(self: *Fake, comptime format: []const u8, args: anytype) void {
        self.log.print(gpa, format, args) catch @panic("OOM");
    }

    fn hash(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return noise(x, y, z, from(p).salt);
    }

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        if (y < 63) return if (y < 0) 0 else 1;
        if (y > 65) return 0;
        const h = @mod(hash(p, x, y, z), 100);
        const rail: i32 = if (y == 64) 65 else if (y == 65) 12 else 10;
        const solid: i32 = if (y == 64) 15 else if (y == 65) 8 else 65;
        if (h < rail) {
            const k = @mod(hash(p, x, y, z) >> 8, 5);
            return if (k < 3) 66 else if (k == 3) 27 else 28;
        }
        return if (h < rail + solid) 1 else if (h < rail + solid + 3) 44 else 0;
    }
    fn getBlockMetadata(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const id = getBlockId(p, x, y, z);
        const h = java.int.iushr(hash(p, x, y, z), 16);
        if (id == 66) return @mod(h, 10);
        if (id == 27) return @mod(h, 6) | (@mod(@divTrunc(h, 6), 2) * 8);
        if (id == 28) return @mod(h, 6) | 8;
        return 0;
    }
    fn checkChunksExist(p: *anyopaque, x: i32, y: i32, z: i32, _: i32, _: i32, _: i32) bool {
        return @mod(hash(p, x, y, z), 23) != 0;
    }
    fn canBlockBeRainedOn(p: *anyopaque, x: i32, y: i32, z: i32) bool {
        return @mod(hash(p, x, y, z) >> 3, 9) == 0;
    }
    fn spawnParticle(p: *anyopaque, name: []const u8, x: f64, y: f64, z: f64, dx: f64, dy: f64, dz: f64) void {
        from(p).print("p {s} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ name, bits(x), bits(y), bits(z), bits(dx), bits(dy), bits(dz) });
    }
    fn playSoundAtEntity(p: *anyopaque, _: *Entity, name: []const u8, volume: f32, pitch: f32) void {
        from(p).print("a {s} {x:0>8} {x:0>8};", .{ name, bits32(volume), bits32(pitch) });
    }
    fn entityJoinedWorld(p: *anyopaque, e: *Entity) bool {
        const item = oop.cast(Item, e);
        from(p).print("j {d} {d} {d} {d} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>8} {x:0>8};", .{ item.item.item_id, item.item.stack_size, item.item.item_damage, item.delay_before_can_pickup, bits(e.pos_x), bits(e.pos_y), bits(e.pos_z), bits(e.motion_x), bits(e.motion_y), bits(e.motion_z), bits32(e.rotation_yaw), bits32(item.field_804_d) });
        item.destroy();
        return true;
    }
    fn getEntities(p: *anyopaque, skip: ?*Entity, b: *mc.AxisAlignedBB) []const *Entity {
        const w = from(p);
        w.print("q {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ bits(b.min_x), bits(b.min_y), bits(b.min_z), bits(b.max_x), bits(b.max_y), bits(b.max_z) });
        var n: usize = 0;
        for (w.near[0..w.near_len]) |e| {
            if (e != skip) {
                w.found[n] = e;
                n += 1;
            }
        }
        return w.found[0..n];
    }
    fn chunkExists(_: *anyopaque, _: i32, _: i32) bool {
        return true;
    }
};

var fake: Fake = undefined;
var opened: *Cart = undefined;

fn displayChest(_: *Player, inventory: ?mc.IInventory) void {
    const i = inventory.?;
    fake.print("g {} {s} {d};", .{ i.ptr == @as(*anyopaque, opened), i.getInvName(), i.getSizeInventory() });
}

const Scene = struct {
    cart: *Cart,
    other: *Cart,
    rider: Entity,
    mob: Living,
    players: [2]Player,
    held: ItemStack,

    fn mobs(s: *Scene) [4]*Entity {
        return .{ &s.rider, &s.mob.base, oop.cast(Entity, &s.players[0]), oop.cast(Entity, &s.players[1]) };
    }

    fn who(s: *Scene, e: ?*Entity) i32 {
        const found = e orelse return -1;
        for (s.mobs(), 0..) |m, i| {
            if (m == found) return @intCast(i);
        }
        return if (found == &s.other.base) 4 else if (found == &s.cart.base) 5 else 6;
    }

    fn stack(to: []i32, s: ?*const ItemStack) void {
        to[0] = if (s) |v| v.item_id else -1;
        to[1] = if (s) |v| v.stack_size else -1;
        to[2] = if (s) |v| v.item_damage else -1;
    }

    fn expectInts(r: *const fixture.Record, i: usize, actual: []const i32) !void {
        var buf: [128]i32 = undefined;
        try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[i], &buf), actual);
    }

    fn state(s: *Scene, r: *const fixture.Record, first: usize) !void {
        var i = first;
        for ([_]*Cart{ s.cart, s.other }) |c| {
            const e = &c.base;
            const b = e.bounding_box;
            try r.expectHashDoubles(i, &.{ e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z, e.prev_pos_x, e.prev_pos_y, e.prev_pos_z, b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z, c.push_x, c.push_z, e.rotation_yaw, e.rotation_pitch, e.fall_distance, e.y_size });
            try expectInts(r, i + 1, &.{ c.minecart_type, c.fuel, c.minecart_current_damage, c.minecart_time_since_hit, c.minecart_rock_direction, @intFromBool(c.field_856_i), c.field_9415_k, @intFromBool(e.is_dead), @intFromBool(e.on_ground), s.who(e.ridden_by_entity), @intFromBool(e.been_attacked), @intCast(c.length) });
            var stacks: [108]i32 = undefined;
            for (0..c.length) |slot| stack(stacks[slot * 3 ..], c.cargo_items[slot]);
            try expectInts(r, i + 2, stacks[0 .. c.length * 3]);
            i += 3;
        }
        var d: [24]f64 = undefined;
        var riding: [7]i32 = undefined;
        for (s.mobs(), 0..) |m, n| {
            d[n * 6 ..][0..6].* = .{ m.pos_x, m.pos_y, m.pos_z, m.motion_x, m.motion_y, m.motion_z };
            riding[n] = s.who(m.riding_entity);
        }
        stack(riding[4..], s.players[0].inventory.main_inventory[0]);
        try r.expectHashDoubles(i, &d);
        try expectInts(r, i + 1, &riding);
        try r.expectHashBytes(i + 2, fake.log.items);
        fake.log.clearRetainingCapacity();
    }
};

fn expectVec(r: *const fixture.Record, v: ?mc.Vec3D) !void {
    try r.expect(bool, 0, v != null);
    if (v) |found| {
        try r.expect(f64, 1, found.x_coord);
        try r.expect(f64, 2, found.y_coord);
        try r.expect(f64, 3, found.z_coord);
    }
}

test "minecarts behave as in b1.7.3" {
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();
    const saved_random = java.Math.random_source;
    defer java.Math.random_source = saved_random;

    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = Fake.getBlockId;
    vtable.getBlockMetadata = Fake.getBlockMetadata;
    vtable.checkChunksExist = Fake.checkChunksExist;
    vtable.canBlockBeRainedOn = Fake.canBlockBeRainedOn;
    vtable.spawnParticle = Fake.spawnParticle;
    vtable.playSoundAtEntity = Fake.playSoundAtEntity;
    vtable.entityJoinedWorld = Fake.entityJoinedWorld;
    vtable.getEntitiesWithinAABBExcludingEntity = Fake.getEntities;
    var chunks: mc.IChunkProvider.VTable = undefined;
    chunks.chunkExists = Fake.chunkExists;

    // Stands in for the garbage collector: the stacks and entities of one scene.
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();

    fake = .{ .world = .{ .rand = .init(0), .gpa = arena.allocator() } };
    defer fake.log.deinit(gpa);
    fake.world.hooks = .{ .ptr = &fake, .vtable = &vtable };
    fake.world.chunk_provider = .{ .ptr = &fake, .vtable = &chunks };

    var s: Scene = undefined;

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/EntityMinecart.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        mc.AxisAlignedBB.clearBoundingBoxPool();
        if (r.is("new")) {
            _ = arena.reset(.retain_capacity);
            fake.world.colliding_bounding_boxes = .empty;
            fake.log.clearRetainingCapacity();
            fake.salt = r.arg(i32, 0);
            fake.world.multiplayer_world = r.arg(bool, 1);
            fake.world.singleplayer_world = r.arg(bool, 1);
            Entity.init(&s.rider, .plain, &fake.world);
            s.mob = .{};
            s.mob.init(.living, &fake.world);
            s.players = .{ .{}, .{} };
            for (&s.players) |*p| {
                oop.cast(Entity, p).world_obj = &fake.world;
                p.chest_gui_hook = displayChest;
            }
            java.Math.random_source = .init(r.arg(i64, 2));
            const x = r.arg(f64, 8);
            const y = r.arg(f64, 9);
            const z = r.arg(f64, 10);
            s.cart = if (r.arg(bool, 7)) Cart.initWorld(&fake.world) else Cart.init(&fake.world, x, y, z, r.arg(i32, 5));
            s.other = Cart.init(&fake.world, r.arg(f64, 11), y, r.arg(f64, 12), r.arg(i32, 6));
            s.cart.base.rand = .init(r.arg(i64, 3));
            s.other.base.rand = .init(r.arg(i64, 4));
            fake.near = .{&s.other.base};
            fake.near_len = @intFromBool(r.arg(bool, 13));
            continue;
        }

        const c = s.cart;
        const e = &c.base;
        opened = c;
        if (r.is("state")) {
            try s.state(r, 0);
        } else if (r.is("onUpdate")) {
            oop.virtual(Entity, "onUpdate", e, .{});
            try s.state(r, 0);
        } else if (r.is("place")) {
            e.setPosition(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            e.motion_x = r.arg(f64, 3);
            e.motion_y = r.arg(f64, 4);
            e.motion_z = r.arg(f64, 5);
            e.rotation_yaw = r.arg(f32, 6);
            e.prev_rotation_yaw = r.arg(f32, 7);
            c.push_x = r.arg(f64, 8);
            c.push_z = r.arg(f64, 9);
            c.fuel = r.arg(i32, 10);
            e.on_ground = r.arg(bool, 11);
            try s.state(r, 0);
        } else if (r.is("other")) {
            const o = &s.other.base;
            o.setPosition(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            o.motion_x = r.arg(f64, 3);
            o.motion_z = r.arg(f64, 4);
            o.prev_pos_x = r.arg(f64, 5);
            fake.near_len = @intFromBool(r.arg(bool, 6));
            try s.state(r, 0);
        } else if (r.is("collideCart")) {
            oop.virtual(Entity, "applyEntityCollision", e, .{&s.other.base});
            try s.state(r, 0);
        } else if (r.is("collide")) {
            const m = s.mobs()[@intCast(r.arg(i32, 0))];
            m.setPosition(r.arg(f64, 1), e.pos_y, r.arg(f64, 2));
            oop.virtual(Entity, "applyEntityCollision", e, .{m});
            try s.state(r, 0);
        } else if (r.is("rider")) {
            const i = r.arg(i32, 0);
            if (i >= 0) {
                const m = s.mobs()[@intCast(i)];
                if (m.riding_entity != e) oop.virtual(Entity, "mountEntity", m, .{e});
                m.is_dead = r.arg(bool, 1);
            } else if (e.ridden_by_entity) |m| {
                oop.virtual(Entity, "mountEntity", m, .{null});
            }
            try s.state(r, 0);
        } else if (r.is("interact")) {
            const i: usize = @intCast(r.arg(i32, 0));
            const p = &s.players[i - 2];
            const what = r.arg(i32, 1);
            oop.cast(Entity, p).pos_x = r.arg(f64, 3);
            oop.cast(Entity, p).pos_z = r.arg(f64, 4);
            const held = try arena.allocator().create(ItemStack);
            held.* = .init(if (what == 1) mc.Items.id.stick else mc.Items.id.coal, r.arg(i32, 2), 0);
            p.inventory.main_inventory[0] = if (what == 0) null else held;
            try r.expect(bool, 0, oop.virtual(Entity, "interact", e, .{p}));
            try s.state(r, 1);
        } else if (r.is("attackEntityFrom")) {
            try r.expect(bool, 0, oop.virtual(Entity, "attackEntityFrom", e, .{ null, r.arg(i32, 0) }));
            try s.state(r, 1);
        } else if (r.is("setInventorySlotContents")) {
            const made = try arena.allocator().create(ItemStack);
            made.* = .init(r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4));
            c.setInventorySlotContents(r.arg(i32, 0), if (r.arg(bool, 1)) null else made);
            try s.state(r, 0);
        } else if (r.is("decrStackSize")) {
            var got: [3]i32 = undefined;
            Scene.stack(&got, c.decrStackSize(r.arg(i32, 0), r.arg(i32, 1)));
            try Scene.expectInts(r, 0, &got);
            try s.state(r, 1);
        } else if (r.is("writeEntityToNBT")) {
            const tag = try mc.NBTTagCompound.init(arena.allocator());
            oop.virtual(Entity, "writeEntityToNBT", e, .{tag});
            var bytes: std.Io.Writer.Allocating = .init(gpa);
            defer bytes.deinit();
            try mc.NBTBase.writeTag(&tag.base, &bytes.writer);
            try r.expectHashBytes(0, bytes.written());
        } else if (r.is("readEntityFromNBT")) {
            const a = arena.allocator();
            const tag = try mc.NBTTagCompound.init(a);
            try tag.setInteger("Type", r.arg(i32, 0));
            try tag.setDouble("PushX", r.arg(f64, 5));
            try tag.setDouble("PushZ", r.arg(f64, 6));
            try tag.setShort("Fuel", @truncate(r.arg(i32, 1)));
            const list = try mc.NBTTagList.init(a);
            const item = try mc.NBTTagCompound.init(a);
            try item.setByte("Slot", @truncate(r.arg(i32, 2)));
            _ = try ItemStack.init(r.arg(i32, 3), r.arg(i32, 4), 2).writeToNBT(item);
            try list.setTag(&item.base);
            try tag.setTag("Items", &list.base);
            oop.virtual(Entity, "readEntityFromNBT", e, .{tag});
            try s.state(r, 0);
        } else if (r.is("setVelocity")) {
            oop.virtual(Entity, "setVelocity", e, .{ r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2) });
            try s.state(r, 0);
        } else if (r.is("setPositionAndRotation2")) {
            oop.virtual(Entity, "setPositionAndRotation2", e, .{ r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f32, 3), r.arg(f32, 4), r.arg(i32, 5) });
            try s.state(r, 0);
        } else if (r.is("performHurtAnimation")) {
            oop.virtual(Entity, "performHurtAnimation", e, .{});
            try s.state(r, 0);
        } else if (r.is("setEntityDead")) {
            oop.virtual(Entity, "setEntityDead", e, .{});
            try s.state(r, 0);
        } else if (r.is("dead")) {
            e.is_dead = r.arg(bool, 0);
            try s.state(r, 0);
        } else if (r.is("func_514_g")) {
            try expectVec(r, c.func_514_g(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2)));
        } else if (r.is("func_515_a")) {
            try expectVec(r, c.func_515_a(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f64, 3)));
        } else if (r.is("canInteractWith")) {
            const p = &s.players[@intCast(r.arg(i32, 0) - 2)];
            oop.cast(Entity, p).pos_x = r.arg(f64, 1);
            try r.expect(bool, 0, c.canInteractWith(p));
        } else if (r.is("getters")) {
            try r.expect(bool, 0, oop.virtual(Entity, "canBeCollidedWith", e, .{}));
            try r.expect(bool, 1, oop.virtual(Entity, "canBePushed", e, .{}));
            try r.expect(bool, 2, oop.virtual(Entity, "getBoundingBox", e, .{}) == null);
            try r.expect(bool, 3, oop.virtual(Entity, "getCollisionBox", e, .{&s.other.base}) == &s.other.base.bounding_box);
            try r.expect(f64, 4, oop.virtual(Entity, "getMountedYOffset", e, .{}));
            try r.expect(f32, 5, oop.virtual(Entity, "getShadowSize", e, .{}));
            try r.expect(i32, 6, c.getSizeInventory());
            try r.expect(i32, 7, c.getInventoryStackLimit());
            try std.testing.expectEqualStrings(r.rets[8][2..], c.getInvName());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
