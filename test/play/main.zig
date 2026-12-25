//! Plays again a scene that the real game played (../oracle/play.sh), in a whole World, and stops
//! at the first line that differs. The blocks, entities, light, sounds and random numbers working
//! together, which the parity fixtures only see apart.
//!
//!     play <file> [--all]     --all writes the whole Zig trace to stdout instead of comparing
//!
//! Lines starting with '>' are the script; the ones after each are what it caused.

const std = @import("std");

const java = @import("java");
const mc = @import("mc");
const oop = java.oop;

const Block = mc.Block;
const Chunk = mc.Chunk;
const Entity = mc.Entity;
const EntityLiving = mc.EntityLiving;
const EntityPlayer = mc.EntityPlayer;
const IInventory = mc.IInventory;
const ItemStack = mc.ItemStack;
const TileEntity = mc.TileEntity;
const World = mc.World;

const gpa = std.heap.smp_allocator;
const ground = 64;

var log: std.ArrayList(u8) = .empty;
var flat: Flat = .{};
var save_handler: mc.SaveHandlerMP = .init();
var world: *World = undefined;
var player: *EntityPlayer = undefined;

// Java's names, where the port's differ or have none.
fn className(comptime T: type) []const u8 {
    const full = @typeName(T);
    return full[if (std.mem.lastIndexOfScalar(u8, full, '.')) |dot| dot + 1 else 0..];
}

fn entityName(e: *const Entity) []const u8 {
    return switch (e.kind) {
        inline else => |k| comptime className(k.Type()),
    };
}

fn tileName(t: *const TileEntity) []const u8 {
    return switch (t.kind) {
        inline else => |k| comptime className(k.Type()),
    };
}

fn line(tag: []const u8, values: anytype) void {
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

fn text(comptime format: []const u8, args: anytype) void {
    log.print(gpa, format, args) catch @panic("OOM");
}

const Flat = struct {
    chunks: std.ArrayList(*Chunk) = .empty, // sorted by x, then z
    nether: bool = false,

    fn find(self: *Flat, x: i32, z: i32) struct { usize, bool } {
        var low: usize = 0;
        var high = self.chunks.items.len;
        while (low < high) {
            const mid = (low + high) / 2;
            const c = self.chunks.items[mid];
            if (c.x_position == x and c.z_position == z) return .{ mid, true };
            // Java's key is (x << 32) + (z & 0xffffffff), so a negative z comes after the others.
            const before = c.x_position < x or (c.x_position == x and @as(u32, @bitCast(c.z_position)) < @as(u32, @bitCast(z)));
            if (before) low = mid + 1 else high = mid;
        }
        return .{ low, false };
    }

    pub fn chunkExists(self: *Flat, x: i32, z: i32) bool {
        return self.find(x, z)[1];
    }
    pub fn provideChunk(self: *Flat, _: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
        const at, const found = self.find(x, z);
        if (found) return self.chunks.items[at];
        const blocks = try gpa.alloc(i8, 32768);
        for (blocks, 0..) |*b, i| {
            const y = i & 127;
            b.* = if (y >= ground) 0 else if (y == 0) 7 else if (self.nether) 87 else if (y < 60) 1 else if (y < 63) 3 else 2;
        }
        const c = try Chunk.initBlocks(gpa, world, blocks, x, z);
        c.generateSkylightMap();
        c.is_terrain_populated = true;
        // Lighting may have made other chunks.
        try self.chunks.insert(gpa, self.find(x, z)[0], c);
        try c.onChunkLoad();
        return c;
    }
    pub fn prepareChunk(self: *Flat, a: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
        return self.provideChunk(a, x, z);
    }
    pub fn populate(_: *Flat, _: mc.IChunkProvider, _: i32, _: i32) anyerror!void {}
    pub fn saveChunks(_: *Flat, _: bool, _: ?mc.IProgressUpdate) anyerror!bool {
        return true;
    }
    pub fn unload100OldestChunks(_: *Flat) anyerror!bool {
        return false;
    }
    pub fn canSave(_: *Flat) bool {
        return false;
    }
    pub fn makeString(_: *Flat) []const u8 {
        return "flat";
    }
};

const Listener = struct {
    unused: u8 = 0,

    pub fn markBlockAndNeighborsNeedsUpdate(_: *Listener, x: i32, y: i32, z: i32) void {
        line("m", .{ x, y, z });
    }
    pub fn markBlockRangeNeedsUpdate(_: *Listener, a: i32, b: i32, c: i32, d: i32, e: i32, f: i32) void {
        line("r", .{ a, b, c, d, e, f });
    }
    pub fn playSound(_: *Listener, name: []const u8, x: f64, y: f64, z: f64, volume: f32, pitch: f32) void {
        line("s", .{ name, x, y, z, volume, pitch });
    }
    pub fn spawnParticle(_: *Listener, name: []const u8, x: f64, y: f64, z: f64, a: f64, b: f64, c: f64) void {
        line("p", .{ name, x, y, z, a, b, c });
    }
    pub fn obtainEntitySkin(_: *Listener, e: *Entity) void {
        line("e+", .{ e.entity_id, entityName(e) });
    }
    pub fn releaseEntitySkin(_: *Listener, e: *Entity) void {
        line("e-", .{ e.entity_id, entityName(e) });
    }
    pub fn updateAllRenderers(_: *Listener) void {
        line("light", .{});
    }
    pub fn playRecord(_: *Listener, name: ?[]const u8, x: i32, y: i32, z: i32) void {
        line("record", .{ name orelse "-", x, y, z });
    }
    pub fn doNothingWithTileEntity(_: *Listener, x: i32, y: i32, z: i32, _: *TileEntity) void {
        line("te", .{ x, y, z });
    }
    pub fn playAuxSFX(_: *Listener, _: ?*EntityPlayer, a: i32, x: i32, y: i32, z: i32, d: i32) void {
        line("fx", .{ a, x, y, z, d });
    }
};
var listener: Listener = .{};

fn stackText(buffer: []u8, stack: ?*const ItemStack) []const u8 {
    const s = stack orelse return "-";
    return std.fmt.bufPrint(buffer, "{d}:{d}:{d}", .{ s.item_id, s.stack_size, s.getItemDamage() }) catch unreachable;
}

fn inventory(t: *TileEntity) ?IInventory {
    return switch (t.kind) {
        .chest => .from(mc.TileEntityChest, oop.cast(mc.TileEntityChest, t)),
        .dispenser => .from(mc.TileEntityDispenser, oop.cast(mc.TileEntityDispenser, t)),
        .furnace => .from(mc.TileEntityFurnace, oop.cast(mc.TileEntityFurnace, t)),
        else => null,
    };
}

fn state() void {
    var buffer: [64]u8 = undefined;
    line("t", .{ world.getWorldTime(), world.rand.seed, world.scheduled_tick_set.count(), world.lighting_to_update.items.len });
    for (world.loaded_entity_list.items) |e| {
        line("e", .{ e.entity_id, entityName(e), e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z, e.rotation_yaw, e.rotation_pitch, e.on_ground, e.is_dead, e.fire, e.air, e.rand.seed });
        if (oop.instanceOf(EntityLiving, e)) line(" health", .{oop.cast(EntityLiving, e).health});
        if (e.kind == .item) {
            const item = oop.cast(mc.EntityItem, e);
            line(" item", .{ stackText(&buffer, &item.item), item.age });
        }
    }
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

const Part = enum { blocks, data, skylight, blocklight, heights };

fn hash(comptime part: Part) [40]u8 {
    var sha: std.crypto.hash.Sha1 = .init(.{});
    // Java's order: a TreeMap of signed keys, whose low half reads as unsigned.
    for (flat.chunks.items) |c| sha.update(@ptrCast(switch (part) {
        .blocks => c.blocks,
        .data => c.data.data,
        .skylight => c.skylight_map.data,
        .blocklight => c.blocklight_map.data,
        .heights => c.height_map,
    }));
    var digest: [20]u8 = undefined;
    sha.final(&digest);
    return std.fmt.bytesToHex(digest, .lower);
}

fn blocksLine() void {
    line("blocks", .{ flat.chunks.items.len, &hash(.blocks), &hash(.data) });
    line("skylight", .{&hash(.skylight)});
    line("blocklight", .{&hash(.blocklight)});
    line("heights", .{&hash(.heights)});
}

const Words = struct {
    it: std.mem.TokenIterator(u8, .scalar),

    fn word(self: *Words) []const u8 {
        return self.it.next().?;
    }
    fn int(self: *Words) i32 {
        return std.fmt.parseInt(i32, self.word(), 10) catch unreachable;
    }
    fn long(self: *Words) i64 {
        return std.fmt.parseInt(i64, self.word(), 10) catch unreachable;
    }
    fn float(self: *Words) f32 {
        return @bitCast(std.fmt.parseInt(u32, self.word(), 16) catch unreachable);
    }
    fn double(self: *Words) f64 {
        return @bitCast(std.fmt.parseInt(u64, self.word(), 16) catch unreachable);
    }
};

fn heldSlot() *?*ItemStack {
    return &player.inventory.main_inventory[0];
}

fn heldLine() void {
    var buffer: [64]u8 = undefined;
    const s = heldSlot().*;
    if (s != null and s.?.stack_size <= 0) heldSlot().* = null;
    line("held", .{stackText(&buffer, s)});
}

fn newStack(id: i32, count: i32, damage: i32) !*ItemStack {
    const s = try gpa.create(ItemStack);
    s.* = .init(id, count, damage);
    return s;
}

const Op = enum { world, put, tick, dig, hold, click, use, look, join, spawn, hit, touch, fill, time, rain, explode };

fn run(io: std.Io, script: []const u8) !void {
    var w: Words = .{ .it = std.mem.tokenizeScalar(u8, script, ' ') };
    switch (std.meta.stringToEnum(Op, w.word()).?) {
        .world => {
            const dimension = w.int();
            flat.nether = dimension == -1;
            const provider = (try mc.WorldProvider.getProviderForDimension(gpa, dimension)).?;
            world = try World.initWithProvider(gpa, io, .from(mc.SaveHandlerMP, &save_handler), "w", provider, w.long());
            world.chunk_provider = .from(Flat, &flat);
            world.difficulty_setting = 2;
            world.setSpawnPoint(.init(0, ground, 0));
            world.addWorldAccess(.from(Listener, &listener));
            var x: i32 = -2;
            while (x < 2) : (x += 1) {
                var z: i32 = -2;
                while (z < 2) : (z += 1) _ = try flat.provideChunk(gpa, x, z);
            }
            player = oop.cast(EntityPlayer, try mc.EntityOtherPlayerMP.init(world, "p"));
            oop.cast(Entity, player).setPositionAndRotation(0.5, ground + 1.62, -6.5, 0, 0);
        },
        .put => line("=", .{world.setBlockAndMetadataWithNotify(w.int(), w.int(), w.int(), w.int(), w.int())}),
        .tick => {
            const count = w.int();
            var k: i32 = 0;
            while (k < count) : (k += 1) {
                try world.tick();
                world.updateEntities();
                while (world.updatingLighting()) {}
                state();
            }
            blocksLine();
        },
        .dig => {
            const x, const y, const z = .{ w.int(), w.int(), w.int() };
            const id = world.getBlockId(x, y, z);
            const meta = world.getBlockMetadata(x, y, z);
            if (id == 0) return;
            const b = Block.blocksList[@intCast(id)].?;
            oop.virtual(Block, "onBlockClicked", b, .{ world, x, y, z, player });
            world.playAuxSFX(2001, x, y, z, id + meta * 256);
            const gone = world.setBlockWithNotify(x, y, z, 0);
            if (gone) {
                oop.virtual(Block, "onBlockDestroyedByPlayer", b, .{ world, x, y, z, meta });
                oop.virtual(Block, "harvestBlock", b, .{ world, player, x, y, z, meta });
            }
            line("=", .{gone});
        },
        .hold => {
            const id = w.int();
            heldSlot().* = if (id == 0) null else try newStack(id, w.int(), w.int());
        },
        .click => {
            const x, const y, const z, const face = .{ w.int(), w.int(), w.int(), w.int() };
            const id = world.getBlockId(x, y, z);
            var used = id > 0 and oop.virtual(Block, "blockActivated", Block.blocksList[@intCast(id)].?, .{ world, x, y, z, player });
            // Java took the stack before the block had its turn.
            if (!used) if (heldSlot().*) |s| {
                used = s.useItem(player, world, x, y, z, face);
            };
            line("=", .{used});
            heldLine();
        },
        .use => {
            if (heldSlot().*) |s| heldSlot().* = s.useItemRightClick(world, player);
            heldLine();
        },
        .look => oop.cast(Entity, player).setPositionAndRotation(w.double(), w.double(), w.double(), w.float(), w.float()),
        .join => line("=", .{world.entityJoinedWorld(oop.cast(Entity, player))}),
        .spawn => {
            const e = mc.EntityList.createEntityInWorld(w.word(), world).?;
            const x: f64, const y: f64, const z: f64 = .{ @floatFromInt(w.int()), @floatFromInt(w.int()), @floatFromInt(w.int()) };
            e.setLocationAndAngles(x + 0.5, y, z + 0.5, 0, 0);
            line("=", .{world.entityJoinedWorld(e)});
        },
        .hit, .touch => |how| {
            const list = world.loaded_entity_list.items;
            if (list.len == 0) return;
            const e = list[@as(usize, @intCast(w.int())) % list.len];
            line("=", .{if (how == .hit)
                oop.virtual(Entity, "attackEntityFrom", e, .{ oop.cast(Entity, player), w.int() })
            else
                oop.virtual(Entity, "interact", e, .{player})});
            heldLine();
        },
        .fill => {
            const t = world.getBlockTileEntity(w.int(), w.int(), w.int()) orelse return;
            const slots = inventory(t) orelse return;
            const slot = w.int();
            if (slot < slots.getSizeInventory()) slots.setInventorySlotContents(slot, try newStack(w.int(), w.int(), w.int()));
        },
        .time => world.setWorldTime(w.long()),
        .rain => {
            const info = world.worldInfo();
            info.setRaining(w.int() == 1);
            info.setRainTime(100000);
            info.setThundering(w.int() == 1);
            info.setThunderTime(100000);
        },
        .explode => {
            const x: f64, const y: f64, const z: f64 = .{ @floatFromInt(w.int()), @floatFromInt(w.int()), @floatFromInt(w.int()) };
            world.newExplosion(null, x + 0.5, y + 0.5, z + 0.5, w.float(), w.int() == 1);
        },
    }
}

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len < 2) std.process.fatal("usage: play <file of ../oracle/out/play> [--all]", .{});
    const all = args.len > 2;
    const file = try std.Io.Dir.cwd().readFileAlloc(init.io, args[1], gpa, .unlimited);
    mc.Items.clinit();
    mc.BiomeGenBase.clinit();
    mc.ChunkBlockMap.clinit();
    mc.StatList.init();
    java.Random.unseeded_count.store(1, .monotonic);

    var expected = std.mem.splitScalar(u8, file, '\n');
    var number: usize = 0;
    var script = expected.first();
    while (true) {
        number += 1;
        if (std.mem.eql(u8, script, "> end")) break;
        const op_line = number;
        log.clearRetainingCapacity();
        // A crash in the port shows which operation it was in.
        if (!all) current = .{ .file = args[1], .line = op_line, .script = script };
        try run(init.io, script[2..]);
        if (all) {
            var buffer: [4096]u8 = undefined;
            var out = std.Io.File.stdout().writerStreaming(init.io, &buffer);
            try out.interface.print("{s}\n{s}", .{ script, log.items });
            try out.interface.flush();
        }
        var got = std.mem.splitScalar(u8, log.items, '\n');
        var tick: []const u8 = "";
        while (true) {
            const theirs = expected.next() orelse "> end";
            const ours = got.next() orelse "";
            if (std.mem.startsWith(u8, theirs, ">")) {
                if (ours.len > 0 and !all) different(args[1], op_line, script, tick, number + 1, "(nothing)", ours);
                script = theirs;
                break;
            }
            number += 1;
            if (all) continue;
            if (!std.mem.eql(u8, theirs, ours)) different(args[1], op_line, script, tick, number, theirs, ours);
            if (std.mem.startsWith(u8, theirs, "t ")) tick = theirs;
        }
    }
    if (!all) std.debug.print("{s}: same, {d} lines\n", .{ std.fs.path.stem(args[1]), number });
}

var current: ?struct { file: []const u8, line: usize, script: []const u8 } = null;

pub const panic = std.debug.FullPanic(struct {
    fn panic(message: []const u8, address: ?usize) noreturn {
        if (current) |c| {
            current = null;
            std.debug.print("{s}: PANIC in '{s}' (line {d})\n", .{ std.fs.path.stem(c.file), c.script, c.line });
        }
        std.debug.defaultPanic(message, address);
    }
}.panic);

fn different(file: []const u8, op_line: usize, script: []const u8, tick: []const u8, number: usize, theirs: []const u8, ours: []const u8) noreturn {
    std.debug.print("{s}: DIFFERENT at line {d}, in '{s}' (line {d}) after '{s}'\n  java {s}\n  zig  {s}\n", .{ std.fs.path.stem(file), number, script, op_line, tick, theirs, ours });
    std.process.exit(1);
}
