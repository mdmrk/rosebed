const std = @import("std");

const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const Blocks = @import("Blocks.zig");
const Entity = @import("../entity/Entity.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const PistonBlockTextures = @import("../util/PistonBlockTextures.zig");
const World = @import("../world/World.zig");

const TileEntityPiston = @This();

/// java: TileEntityPiston.<clinit>()V
pub var field_31018_m: std.ArrayList(*Entity) = .empty;

// TODO(port: TileEntity) the superclass fields this class needs (worldObj, xCoord, yCoord, zCoord);
// the superclass is not ported yet so they live here until it is.
world: *World = undefined,
x_coord: i32 = 0,
y_coord: i32 = 0,
z_coord: i32 = 0,
stored_block_id: i32 = 0,
stored_metadata: i32 = 0,
field_31025_c: i32 = 0,
field_31024_i: bool = false,
field_31023_j: bool = false,
field_31022_k: f32 = 0,
field_31020_l: f32 = 0,

/// java: TileEntityPiston.<init>()V
pub fn init() TileEntityPiston {
    return .{};
}

/// java: TileEntityPiston.<init>(IIIZZ)V
pub fn initExtended(
    stored_block_id: i32,
    stored_metadata: i32,
    facing: i32,
    extending: bool,
    field_31023_j: bool,
) TileEntityPiston {
    return .{
        .stored_block_id = stored_block_id,
        .stored_metadata = stored_metadata,
        .field_31025_c = facing,
        .field_31024_i = extending,
        .field_31023_j = field_31023_j,
    };
}

/// java: TileEntityPiston.getStoredBlockID()I
pub fn getStoredBlockID(self: *const TileEntityPiston) i32 {
    return self.stored_block_id;
}

/// java: TileEntityPiston.getBlockMetadata()I
pub fn getBlockMetadata(self: *const TileEntityPiston) i32 {
    return self.stored_metadata;
}

/// java: TileEntityPiston.func_31015_b()Z
pub fn func_31015_b(self: *const TileEntityPiston) bool {
    return self.field_31024_i;
}

/// java: TileEntityPiston.func_31009_d()I
pub fn func_31009_d(self: *const TileEntityPiston) i32 {
    return self.field_31025_c;
}

/// java: TileEntityPiston.func_31012_k()Z (client only)
pub fn func_31012_k(self: *const TileEntityPiston) bool {
    return self.field_31023_j;
}

/// java: TileEntityPiston.func_31008_a(F)F
pub fn func_31008_a(self: *const TileEntityPiston, var1: f32) f32 {
    var partial = var1;
    if (partial > 1.0) partial = 1.0;
    return self.field_31020_l + (self.field_31022_k - self.field_31020_l) * partial;
}

/// java: TileEntityPiston.func_31017_b(F)F (client only)
pub fn func_31017_b(self: *const TileEntityPiston, var1: f32) f32 {
    const dir: usize = @intCast(self.field_31025_c);
    const tex: f32 = @floatFromInt(PistonBlockTextures.field_31056_b[dir]);
    return if (self.field_31024_i)
        (self.func_31008_a(var1) - 1.0) * tex
    else
        (1.0 - self.func_31008_a(var1)) * tex;
}

/// java: TileEntityPiston.func_31014_c(F)F (client only)
pub fn func_31014_c(self: *const TileEntityPiston, var1: f32) f32 {
    const dir: usize = @intCast(self.field_31025_c);
    const tex: f32 = @floatFromInt(PistonBlockTextures.field_31059_c[dir]);
    return if (self.field_31024_i)
        (self.func_31008_a(var1) - 1.0) * tex
    else
        (1.0 - self.func_31008_a(var1)) * tex;
}

/// java: TileEntityPiston.func_31013_d(F)F (client only)
pub fn func_31013_d(self: *const TileEntityPiston, var1: f32) f32 {
    const dir: usize = @intCast(self.field_31025_c);
    const tex: f32 = @floatFromInt(PistonBlockTextures.field_31058_d[dir]);
    return if (self.field_31024_i)
        (self.func_31008_a(var1) - 1.0) * tex
    else
        (1.0 - self.func_31008_a(var1)) * tex;
}

/// java: TileEntityPiston.func_31010_a(FF)V
pub fn func_31010_a(self: *TileEntityPiston, var1: f32, var2: f32) void {
    var partial = var1;
    const step = var2;
    if (!self.field_31024_i) {
        partial -= 1.0;
    } else {
        partial = 1.0 - partial;
    }

    const dir: usize = @intCast(self.field_31025_c);
    const var3: ?*AxisAlignedBB = blockPistonMovingAabb(self, partial);
    if (var3 != null) {
        const var4 = self.world.getEntitiesWithinAABBExcludingEntity(null, var3.?);
        if (var4.len != 0) {
            field_31018_m.appendSlice(std.heap.page_allocator, var4) catch @panic("OOM");
            for (field_31018_m.items) |var6| {
                moveEntity(
                    var6,
                    @as(f64, step * @as(f32, @floatFromInt(PistonBlockTextures.field_31056_b[dir]))),
                    @as(f64, step * @as(f32, @floatFromInt(PistonBlockTextures.field_31059_c[dir]))),
                    @as(f64, step * @as(f32, @floatFromInt(PistonBlockTextures.field_31058_d[dir]))),
                );
            }

            field_31018_m.clearRetainingCapacity();
        }
    }
}

/// java: TileEntityPiston.func_31011_l()V
pub fn func_31011_l(self: *TileEntityPiston) void {
    if (self.field_31020_l < 1.0) {
        self.field_31020_l = 1.0;
        self.field_31022_k = 1.0;
        removeBlockTileEntity(self);
        invalidate(self);
        if (self.world.getBlockId(self.x_coord, self.y_coord, self.z_coord) == Blocks.id.pistonMoving) {
            _ = self.world.setBlockAndMetadataWithNotify(self.x_coord, self.y_coord, self.z_coord, self.stored_block_id, self.stored_metadata);
        }
    }
}

/// java: TileEntityPiston.updateEntity()V
pub fn updateEntity(self: *TileEntityPiston) void {
    self.field_31020_l = self.field_31022_k;
    if (self.field_31020_l >= 1.0) {
        self.func_31010_a(1.0, 0.25);
        removeBlockTileEntity(self);
        invalidate(self);
        if (self.world.getBlockId(self.x_coord, self.y_coord, self.z_coord) == Blocks.id.pistonMoving) {
            _ = self.world.setBlockAndMetadataWithNotify(self.x_coord, self.y_coord, self.z_coord, self.stored_block_id, self.stored_metadata);
        }
    } else {
        self.field_31022_k += 0.5;
        if (self.field_31022_k >= 1.0) {
            self.field_31022_k = 1.0;
        }

        if (self.field_31024_i) {
            self.func_31010_a(self.field_31022_k, self.field_31022_k - self.field_31020_l + (1.0 / 16.0));
        }
    }
}

/// java: TileEntityPiston.readFromNBT(LNBTTagCompound;)V
pub fn readFromNBT(self: *TileEntityPiston, var1: *NBTTagCompound) void {
    readFromNBTBase(self, var1);
    self.stored_block_id = var1.getInteger("blockId");
    self.stored_metadata = var1.getInteger("blockData");
    self.field_31025_c = var1.getInteger("facing");
    const progress = var1.getFloat("progress");
    self.field_31020_l = progress;
    self.field_31022_k = progress;
    self.field_31024_i = var1.getBoolean("extending");
}

/// java: TileEntityPiston.writeToNBT(LNBTTagCompound;)V
pub fn writeToNBT(self: *const TileEntityPiston, var1: *NBTTagCompound) void {
    writeToNBTBase(self, var1);
    var1.setInteger("blockId", self.stored_block_id) catch @panic("OOM");
    var1.setInteger("blockData", self.stored_metadata) catch @panic("OOM");
    var1.setInteger("facing", self.field_31025_c) catch @panic("OOM");
    var1.setFloat("progress", self.field_31020_l) catch @panic("OOM");
    var1.setBoolean("extending", self.field_31024_i) catch @panic("OOM");
}

// TODO(port: BlockPistonMoving) Block.pistonMoving.func_31035_a is not ported yet.
fn blockPistonMovingAabb(self: *const TileEntityPiston, partial: f32) ?*AxisAlignedBB {
    _ = self;
    _ = partial;
    @panic("TODO(port: BlockPistonMoving)");
}

// TODO(port: World) World.removeBlockTileEntity is not ported yet.
fn removeBlockTileEntity(self: *TileEntityPiston) void {
    _ = self;
    @panic("TODO(port: World)");
}

// TODO(port: TileEntity) TileEntity.func_31005_i is not ported yet.
fn invalidate(self: *TileEntityPiston) void {
    _ = self;
    @panic("TODO(port: TileEntity)");
}

// TODO(port: Entity) Entity.moveEntity is not ported yet.
fn moveEntity(entity: *Entity, dx: f64, dy: f64, dz: f64) void {
    _ = entity;
    _ = dx;
    _ = dy;
    _ = dz;
    @panic("TODO(port: Entity)");
}

// TODO(port: TileEntity) TileEntity.readFromNBT is not ported yet.
fn readFromNBTBase(self: *TileEntityPiston, tag: *NBTTagCompound) void {
    _ = self;
    _ = tag;
    @panic("TODO(port: TileEntity)");
}

// TODO(port: TileEntity) TileEntity.writeToNBT is not ported yet.
fn writeToNBTBase(self: *const TileEntityPiston, tag: *NBTTagCompound) void {
    _ = self;
    _ = tag;
    @panic("TODO(port: TileEntity)");
}
