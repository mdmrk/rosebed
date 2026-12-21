const std = @import("std");

const java = @import("java");
const mc = @import("mc");
const Block = mc.Block;
const IBlockAccess = mc.IBlockAccess;
const Material = mc.Material;
const Vec3D = mc.Vec3D;

const fixture = @import("fixture.zig");

const VTable = IBlockAccess.VTable;

fn Ret(comptime field: []const u8) type {
    const fn_ptr = @typeInfo(@FieldType(VTable, field)).pointer.child;
    return @typeInfo(fn_ptr).@"fn".return_type.?;
}

const World = mc.World;
const EntityPlayer = mc.EntityPlayer;
const Entity = mc.Entity;

const Access = struct {
    mats: []const *Material,

    pub fn getBlockId(_: *Access, _: i32, _: i32, _: i32) i32 {
        return 0;
    }
    pub fn getBlockTileEntity(_: *Access, _: i32, _: i32, _: i32) Ret("getBlockTileEntity") {
        return null;
    }
    pub fn getBrightness(_: *Access, x: i32, y: i32, z: i32, min: i32) f32 {
        const spread: f32 = @floatFromInt((x +% y +% z) & 3);
        return @as(f32, @floatFromInt(min)) / 15.0 + spread * 0.125;
    }
    pub fn getLightBrightness(_: *Access, _: i32, _: i32, _: i32) f32 {
        return 0.0;
    }
    pub fn getBlockMetadata(_: *Access, x: i32, y: i32, z: i32) i32 {
        return ((x *% 31) +% (y *% 17) +% z) & 15;
    }
    pub fn getBlockMaterial(self: *Access, x: i32, y: i32, z: i32) *Material {
        const n: i32 = @intCast(self.mats.len);
        return self.mats[@intCast(@mod((x *% 3) +% (y *% 5) +% (z *% 7), n))];
    }
    pub fn isBlockOpaqueCube(_: *Access, x: i32, y: i32, z: i32) bool {
        return ((x ^ y ^ z) & 1) == 0;
    }
    pub fn isBlockNormalCube(_: *Access, _: i32, _: i32, _: i32) bool {
        return false;
    }
    pub fn getWorldChunkManager(_: *Access) Ret("getWorldChunkManager") {
        @panic("unused");
    }
};

const names = [_][]const u8{ "stone", "wood", "a b", "" };

fn expectState(r: *const fixture.Record, b: *Block) !void {
    try r.expect(i32, 0, b.block_index_in_texture);
    try r.expect(f32, 1, b.getHardness());
    try r.expect(f32, 2, b.block_resistance);
    var entity: Entity = .{};
    try r.expect(f32, 3, b.getExplosionResistance(&entity));
    try r.expect(bool, 4, b.getEnableStats());
    try r.expect(f64, 5, b.min_x);
    try r.expect(f64, 6, b.min_y);
    try r.expect(f64, 7, b.min_z);
    try r.expect(f64, 8, b.max_x);
    try r.expect(f64, 9, b.max_y);
    try r.expect(f64, 10, b.max_z);
    try r.expect(f32, 11, b.slipperiness);
    try r.expect(f32, 12, b.block_particle_gravity);
    try r.expect(i32, 13, b.getMobilityFlag());
    try r.expect(bool, 14, b.getBlockName() != null);
    try r.expect([]const u8, 15, b.getBlockName() orelse "");
}

fn expectBox(r: *const fixture.Record, i: usize, box: *mc.AxisAlignedBB) !void {
    try r.expect(f64, i, box.min_x);
    try r.expect(f64, i + 1, box.min_y);
    try r.expect(f64, i + 2, box.min_z);
    try r.expect(f64, i + 3, box.max_x);
    try r.expect(f64, i + 4, box.max_y);
    try r.expect(f64, i + 5, box.max_z);
}

test "plain blocks register, configure and answer queries like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    Material.clinit();
    const mats = [_]*Material{ Material.rock, Material.wood, Material.glass, Material.water, Material.plants, Material.circuits, Material.snow, Material.ground, Material.air, Material.leaves };
    var access: Access = .{ .mats = &mats };
    var world: World = .{ .rand = .init(0), .access = .from(Access, &access) };
    var player: EntityPlayer = .{};
    var blocks: [56]Block = undefined;
    var it = fixture.iter(@embedFile("fixtures/Block.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        const id = r.arg(i32, 0);
        const b: *Block = if (id >= 200 and id < 256) &blocks[@intCast(id - 200)] else undefined;
        if (r.is("new")) {
            b.init(.plain, id, mats[@intCast(r.arg(i32, 1))]);
        } else if (r.is("newTex")) {
            b.initWithTexture(.plain, id, r.arg(i32, 1), mats[@intCast(r.arg(i32, 2))]);
        } else if (r.is("hardness")) {
            _ = b.setHardness(r.arg(f32, 1));
        } else if (r.is("resistance")) {
            _ = b.setResistance(r.arg(f32, 1));
        } else if (r.is("unbreakable")) {
            _ = b.setBlockUnbreakable();
        } else if (r.is("opacity")) {
            _ = b.setLightOpacity(r.arg(i32, 1));
        } else if (r.is("light")) {
            _ = b.setLightValue(r.arg(f32, 1));
        } else if (r.is("tick")) {
            _ = b.setTickOnLoad(r.arg(bool, 1));
        } else if (r.is("noStats")) {
            _ = b.disableStats();
        } else if (r.is("notifyOff")) {
            _ = b.disableNeighborNotifyOnMetadataChange();
        } else if (r.is("name")) {
            const n = r.arg(i32, 1);
            inline for (names, 0..) |name, i| {
                if (n == i) _ = b.setBlockName(name);
            }
        } else if (r.is("bounds")) {
            b.setBlockBounds(r.arg(f32, 1), r.arg(f32, 2), r.arg(f32, 3), r.arg(f32, 4), r.arg(f32, 5), r.arg(f32, 6));
        } else if (r.is("state")) {
            try std.testing.expectEqual(id, b.block_id);
            try expectState(r, b);
        } else if (r.is("statics")) {
            const i: usize = @intCast(id);
            try r.expect(bool, 0, Block.tickOnLoad[i]);
            try r.expect(bool, 1, Block.opaqueCubeLookup[i]);
            try r.expect(bool, 2, Block.isBlockContainer[i]);
            try r.expect(i32, 3, Block.lightOpacity[i]);
            try r.expect(bool, 4, Block.canBlockGrass[i]);
            try r.expect(i32, 5, Block.lightValue[i]);
            try r.expect(bool, 6, Block.requiresSelfNotify[i]);
        } else if (r.is("query")) {
            const face = r.arg(i32, 1);
            const meta = r.arg(i32, 2);
            var rand: java.Random = .init(0);
            try r.expect(i32, 0, b.tickRate());
            try r.expect(bool, 1, b.isOpaqueCube());
            try r.expect(bool, 2, b.isCollidable());
            try r.expect(bool, 3, b.canCollideCheck(meta, true));
            try r.expect(bool, 4, b.renderAsNormalBlock());
            try r.expect(i32, 5, b.getRenderType());
            try r.expect(i32, 6, b.getRenderBlockPass());
            try r.expect(i32, 7, b.getBlockTextureFromSide(face));
            try r.expect(i32, 8, b.getBlockTextureFromSideAndMetadata(face, meta));
            try r.expect(i32, 9, b.idDropped(meta, &rand));
            try r.expect(i32, 10, b.quantityDropped(&rand));
            try r.expect(i32, 11, b.damageDropped(meta));
            try r.expect(i32, 12, b.getRenderColor(meta));
            try r.expect(bool, 13, b.canProvidePower());
            try r.expect(bool, 14, b.blockActivated(&world, 0, 0, 0, &player));
            try r.expect(bool, 15, b.canBlockStay(&world, 0, 0, 0));
            try r.expect(bool, 16, b.isIndirectlyPoweringTo(&world, 0, 0, 0, face));
        } else if (r.is("access")) {
            const x = r.arg(i32, 1);
            const y = r.arg(i32, 2);
            const z = r.arg(i32, 3);
            const face = r.arg(i32, 4);
            const a = world.access.?;
            try r.expect(bool, 0, b.shouldSideBeRendered(a, x, y, z, face));
            try r.expect(bool, 1, b.getIsBlockSolid(a, x, y, z, face));
            try r.expect(i32, 2, b.getBlockTexture(a, x, y, z, face));
            try r.expect(f32, 3, b.getBlockBrightness(a, x, y, z));
            try r.expect(i32, 4, b.colorMultiplier(a, x, y, z));
            try r.expect(bool, 5, b.isPoweringTo(a, x, y, z, face));
        } else if (r.is("boxes")) {
            const x = r.arg(i32, 1);
            const y = r.arg(i32, 2);
            const z = r.arg(i32, 3);
            try expectBox(r, 0, b.getSelectedBoundingBoxFromPool(&world, x, y, z));
            const collision = b.getCollisionBoundingBoxFromPool(&world, x, y, z).?;
            try expectBox(r, 6, collision);
            const mask = mc.AxisAlignedBB.getBoundingBoxFromPool(r.arg(f64, 4), r.arg(f64, 5), r.arg(f64, 6), r.arg(f64, 7), r.arg(f64, 8), r.arg(f64, 9));
            var list: std.ArrayList(*mc.AxisAlignedBB) = .empty;
            defer list.deinit(gpa);
            b.getCollidingBoundingBoxes(gpa, &world, x, y, z, mask, &list);
            try r.expect(i32, 12, @intCast(list.items.len));
        } else if (r.is("ray")) {
            const from: Vec3D = .createVector(r.arg(f64, 4), r.arg(f64, 5), r.arg(f64, 6));
            const to: Vec3D = .createVector(r.arg(f64, 7), r.arg(f64, 8), r.arg(f64, 9));
            const hit = b.collisionRayTrace(&world, r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), from, to);
            try r.expect(bool, 0, hit != null);
            if (hit) |h| {
                try r.expect(i32, 1, h.block_x);
                try r.expect(i32, 2, h.block_y);
                try r.expect(i32, 3, h.block_z);
                try r.expect(i32, 4, h.side_hit);
                try r.expect(f64, 5, h.hit_vec.x_coord);
                try r.expect(f64, 6, h.hit_vec.y_coord);
                try r.expect(f64, 7, h.hit_vec.z_coord);
            }
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
