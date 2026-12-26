const std = @import("std");

const oop = @import("java").oop;

const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const Packet = @import("../net/Packet.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const TileEntityChest = @import("TileEntityChest.zig");
const TileEntityDispenser = @import("TileEntityDispenser.zig");
const TileEntityFurnace = @import("TileEntityFurnace.zig");
const TileEntityMobSpawner = @import("TileEntityMobSpawner.zig");
const TileEntityNote = @import("TileEntityNote.zig");
const TileEntityPiston = @import("TileEntityPiston.zig");
const TileEntityRecordPlayer = @import("TileEntityRecordPlayer.zig");
const TileEntitySign = @import("TileEntitySign.zig");

const TileEntity = @This();

pub const Kind = enum {
    tile_entity,
    furnace,
    chest,
    record_player,
    dispenser,
    sign,
    mob_spawner,
    note,
    piston,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .tile_entity => TileEntity,
            .furnace => TileEntityFurnace,
            .chest => TileEntityChest,
            .record_player => TileEntityRecordPlayer,
            .dispenser => TileEntityDispenser,
            .sign => TileEntitySign,
            .mob_spawner => TileEntityMobSpawner,
            .note => TileEntityNote,
            .piston => TileEntityPiston,
        };
    }
};

const Mapping = struct { kind: Kind, name: []const u8 };

// nameToClassMap and classToNameMap, both filled once by the static initializer.
const mappings = clinit();

kind: Kind,
world_obj: ?*World = null,
x_coord: i32 = 0,
y_coord: i32 = 0,
z_coord: i32 = 0,
field_31007_h: bool = false,

/// java: TileEntity.<clinit>()V
fn clinit() []const Mapping {
    var map: []const Mapping = &.{};
    map = addMapping(map, .furnace, "Furnace");
    map = addMapping(map, .chest, "Chest");
    map = addMapping(map, .record_player, "RecordPlayer");
    map = addMapping(map, .dispenser, "Trap");
    map = addMapping(map, .sign, "Sign");
    map = addMapping(map, .mob_spawner, "MobSpawner");
    map = addMapping(map, .note, "Music");
    map = addMapping(map, .piston, "Piston");
    return map;
}

/// java: TileEntity.addMapping(Ljava/lang/Class;Ljava/lang/String;)V
fn addMapping(comptime map: []const Mapping, comptime kind: Kind, comptime name: []const u8) []const Mapping {
    // Java's duplicate check looks a name up in the class-keyed map, so it never throws.
    return map ++ [_]Mapping{.{ .kind = kind, .name = name }};
}

/// java: TileEntity.<init>()V
pub fn init() TileEntity {
    return .{ .kind = .tile_entity };
}

// Stands in for the garbage collector.
pub fn destroy(self: *TileEntity, gpa: std.mem.Allocator) void {
    switch (self.kind) {
        inline else => |k| gpa.destroy(oop.cast(k.Type(), self)),
    }
}

/// java: TileEntity.readFromNBT(LNBTTagCompound;)V
pub fn readFromNBT(self: *TileEntity, var1: *NBTTagCompound) void {
    self.x_coord = var1.getInteger("x");
    self.y_coord = var1.getInteger("y");
    self.z_coord = var1.getInteger("z");
}

/// java: TileEntity.writeToNBT(LNBTTagCompound;)V
pub fn writeToNBT(self: *TileEntity, var1: *NBTTagCompound) void {
    const var2: ?[]const u8 = for (mappings) |m| {
        if (m.kind == self.kind) break m.name;
    } else null;
    if (var2 == null) {
        @panic("RuntimeException: TileEntity is missing a mapping! This is a bug!");
    } else {
        var1.setString("id", var2.?) catch @panic("OOM");
        var1.setInteger("x", self.x_coord) catch @panic("OOM");
        var1.setInteger("y", self.y_coord) catch @panic("OOM");
        var1.setInteger("z", self.z_coord) catch @panic("OOM");
    }
}

/// java: TileEntity.updateEntity()V
pub fn updateEntity(_: *TileEntity) void {}

// Class.newInstance() of a mapped class.
fn newInstance(gpa: std.mem.Allocator, kind: Kind) std.mem.Allocator.Error!*TileEntity {
    switch (kind) {
        .tile_entity => unreachable, // not in the maps
        .piston => {
            const piston = try gpa.create(TileEntityPiston);
            piston.* = .init();
            return &piston.base;
        },
        inline else => |k| return &(try k.Type().init(gpa)).base,
    }
}

/// java: TileEntity.createAndLoadEntity(LNBTTagCompound;)LTileEntity;
pub fn createAndLoadEntity(gpa: std.mem.Allocator, var0: *NBTTagCompound) ?*TileEntity {
    var var1: ?*TileEntity = null;

    const id = var0.getString("id");
    for (mappings) |m| {
        if (std.mem.eql(u8, m.name, id)) {
            var1 = newInstance(gpa, m.kind) catch @panic("OOM");
            break;
        }
    }

    if (var1 != null) {
        oop.virtual(TileEntity, "readFromNBT", var1.?, .{var0});
    } else {
        std.log.scoped(.stdout).info("Skipping TileEntity with id {s}", .{var0.getString("id")});
    }

    return var1;
}

/// java: TileEntity.getBlockMetadata()I
pub fn getBlockMetadata(self: *TileEntity) i32 {
    return self.world_obj.?.getBlockMetadata(self.x_coord, self.y_coord, self.z_coord);
}

/// java: TileEntity.onInventoryChanged()V
pub fn onInventoryChanged(self: *TileEntity) void {
    if (self.world_obj != null) {
        self.world_obj.?.func_698_b(self.x_coord, self.y_coord, self.z_coord, self);
    }
}

/// java: TileEntity.getDistanceFrom(DDD)D (client only)
pub fn getDistanceFrom(self: *const TileEntity, var1: f64, var3: f64, var5: f64) f64 {
    const var7 = @as(f64, @floatFromInt(self.x_coord)) + 0.5 - var1;
    const var9 = @as(f64, @floatFromInt(self.y_coord)) + 0.5 - var3;
    const var11 = @as(f64, @floatFromInt(self.z_coord)) + 0.5 - var5;
    return var7 * var7 + var9 * var9 + var11 * var11;
}

/// java: TileEntity.getBlockType()LBlock; (client only)
pub fn getBlockType(self: *TileEntity) ?*Block {
    return Block.blocksList[@intCast(self.world_obj.?.getBlockId(self.x_coord, self.y_coord, self.z_coord))];
}

/// java: TileEntity.getDescriptionPacket()LPacket; (server only)
pub fn getDescriptionPacket(_: *TileEntity) ?*Packet {
    return null;
}

/// java: TileEntity.func_31006_g()Z
pub fn func_31006_g(self: *const TileEntity) bool {
    return self.field_31007_h;
}

/// java: TileEntity.func_31005_i()V
pub fn func_31005_i(self: *TileEntity) void {
    self.field_31007_h = true;
}

/// java: TileEntity.func_31004_j()V
pub fn func_31004_j(self: *TileEntity) void {
    self.field_31007_h = false;
}
