const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Entity = @import("../entity/Entity.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const ChunkPosition = @import("../util/ChunkPosition.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Vec3D = @import("../util/Vec3D.zig");
const World = @import("World.zig");

const Explosion = @This();

is_flaming: bool = false,
explosion_rng: java.Random,
world_obj: *World,
explosion_x: f64,
explosion_y: f64,
explosion_z: f64,
exploder: ?*Entity,
explosion_size: f32,
destroyed_block_positions: java.HashSet(ChunkPosition, ChunkPosition) = .empty,

/// java: Explosion.<init>(LWorld;LEntity;DDDF)V
pub fn init(world: *World, exploder: ?*Entity, x: f64, y: f64, z: f64, size: f32) Explosion {
    return .{
        .explosion_rng = .initUnseeded(),
        .world_obj = world,
        .exploder = exploder,
        .explosion_size = size,
        .explosion_x = x,
        .explosion_y = y,
        .explosion_z = z,
    };
}

pub fn deinit(self: *Explosion, gpa: std.mem.Allocator) void {
    self.destroyed_block_positions.deinit(gpa);
}

// `new ArrayList(); addAll(destroyedBlockPositions)`.
fn destroyedList(self: *Explosion, gpa: std.mem.Allocator) !std.ArrayList(ChunkPosition) {
    var list: std.ArrayList(ChunkPosition) = .empty;
    errdefer list.deinit(gpa);
    var it = self.destroyed_block_positions.iterator();
    while (it.next()) |node| try list.append(gpa, node.key);
    return list;
}

/// java: Explosion.doExplosionA()V
pub fn doExplosionA(self: *Explosion, gpa: std.mem.Allocator) !void {
    const size = self.explosion_size;
    const rays: i32 = 16;
    const last: f32 = @as(f32, @floatFromInt(rays)) - 1.0;

    var i: i32 = 0;
    while (i < rays) : (i += 1) {
        var j: i32 = 0;
        while (j < rays) : (j += 1) {
            var k: i32 = 0;
            while (k < rays) : (k += 1) {
                if (i == 0 or i == rays - 1 or j == 0 or j == rays - 1 or k == 0 or k == rays - 1) {
                    var dx: f64 = @as(f32, @floatFromInt(i)) / last * 2.0 - 1.0;
                    var dy: f64 = @as(f32, @floatFromInt(j)) / last * 2.0 - 1.0;
                    var dz: f64 = @as(f32, @floatFromInt(k)) / last * 2.0 - 1.0;
                    const length = java.Math.sqrt(dx * dx + dy * dy + dz * dz);
                    dx /= length;
                    dy /= length;
                    dz /= length;
                    var power: f32 = self.explosion_size * (@as(f32, 0.7) + self.world_obj.rand.nextFloat() * @as(f32, 0.6));
                    var x = self.explosion_x;
                    var y = self.explosion_y;
                    var z = self.explosion_z;

                    const step: f32 = 0.3;
                    while (power > 0.0) : (power -= step * @as(f32, 12.0 / 16.0)) {
                        const bx = MathHelper.floorDouble(x);
                        const by = MathHelper.floorDouble(y);
                        const bz = MathHelper.floorDouble(z);
                        const id = self.world_obj.getBlockId(bx, by, bz);
                        if (id > 0) {
                            const block = Block.blocksList[@intCast(id)].?;
                            power -= (oop.virtual(Block, "getExplosionResistance", block, .{self.exploder}) + @as(f32, 0.3)) * step;
                        }

                        if (power > 0.0) {
                            _ = try self.destroyed_block_positions.add(gpa, .init(bx, by, bz));
                        }

                        x += dx * @as(f64, step);
                        y += dy * @as(f64, step);
                        z += dz * @as(f64, step);
                    }
                }
            }
        }
    }

    self.explosion_size *= 2.0;
    const reach: f64 = self.explosion_size;
    const x0 = MathHelper.floorDouble(self.explosion_x - reach - 1.0);
    const x1 = MathHelper.floorDouble(self.explosion_x + reach + 1.0);
    const y0 = MathHelper.floorDouble(self.explosion_y - reach - 1.0);
    const y1 = MathHelper.floorDouble(self.explosion_y + reach + 1.0);
    const z0 = MathHelper.floorDouble(self.explosion_z - reach - 1.0);
    const z1 = MathHelper.floorDouble(self.explosion_z + reach + 1.0);
    const entities = self.world_obj.getEntitiesWithinAABBExcludingEntity(self.exploder, AxisAlignedBB.getBoundingBoxFromPool(@floatFromInt(x0), @floatFromInt(y0), @floatFromInt(z0), @floatFromInt(x1), @floatFromInt(y1), @floatFromInt(z1)));
    const center: Vec3D = .createVector(self.explosion_x, self.explosion_y, self.explosion_z);

    for (entities) |entity| {
        const distance = entity.getDistance(self.explosion_x, self.explosion_y, self.explosion_z) / @as(f64, self.explosion_size);
        if (distance <= 1.0) {
            var dx = entity.pos_x - self.explosion_x;
            var dy = entity.pos_y - self.explosion_y;
            var dz = entity.pos_z - self.explosion_z;
            const length: f64 = MathHelper.sqrtDouble(dx * dx + dy * dy + dz * dz);
            dx /= length;
            dy /= length;
            dz /= length;
            const density: f64 = self.world_obj.func_675_a(center, &entity.bounding_box);
            const force = (1.0 - distance) * density;
            _ = oop.virtual(Entity, "attackEntityFrom", entity, .{ self.exploder, java.int.d2i((force * force + force) / 2.0 * 8.0 * @as(f64, self.explosion_size) + 1.0) });
            entity.motion_x += dx * force;
            entity.motion_y += dy * force;
            entity.motion_z += dz * force;
        }
    }

    self.explosion_size = size;
    var positions = try self.destroyedList(gpa);
    defer positions.deinit(gpa);
    if (self.is_flaming) {
        var n = positions.items.len;
        while (n > 0) {
            n -= 1;
            const p = positions.items[n];
            const id = self.world_obj.getBlockId(p.x, p.y, p.z);
            const below = self.world_obj.getBlockId(p.x, p.y -% 1, p.z);
            if (id == 0 and Block.opaqueCubeLookup[@intCast(below)] and self.explosion_rng.nextIntBound(3) == 0) {
                _ = self.world_obj.setBlockWithNotify(p.x, p.y, p.z, Blocks.id.fire);
            }
        }
    }
}

/// java: Explosion.doExplosionB(Z)V
pub fn doExplosionB(self: *Explosion, gpa: std.mem.Allocator, particles: bool) !void {
    const world = self.world_obj;
    const first = world.rand.nextFloat();
    const second = world.rand.nextFloat();
    world.playSoundEffect(self.explosion_x, self.explosion_y, self.explosion_z, "random.explode", 4.0, (@as(f32, 1.0) + (first - second) * @as(f32, 0.2)) * @as(f32, 0.7));
    var positions = try self.destroyedList(gpa);
    defer positions.deinit(gpa);

    var n = positions.items.len;
    while (n > 0) {
        n -= 1;
        const p = positions.items[n];
        const id = world.getBlockId(p.x, p.y, p.z);
        if (particles) {
            const px: f64 = @as(f32, @floatFromInt(p.x)) + world.rand.nextFloat();
            const py: f64 = @as(f32, @floatFromInt(p.y)) + world.rand.nextFloat();
            const pz: f64 = @as(f32, @floatFromInt(p.z)) + world.rand.nextFloat();
            var dx = px - self.explosion_x;
            var dy = py - self.explosion_y;
            var dz = pz - self.explosion_z;
            const length: f64 = MathHelper.sqrtDouble(dx * dx + dy * dy + dz * dz);
            dx /= length;
            dy /= length;
            dz /= length;
            var speed: f64 = 0.5 / (length / @as(f64, self.explosion_size) + 0.1);
            const r0 = world.rand.nextFloat();
            const r1 = world.rand.nextFloat();
            speed *= @as(f64, r0 * r1 + @as(f32, 0.3));
            dx *= speed;
            dy *= speed;
            dz *= speed;
            world.spawnParticle("explode", (px + self.explosion_x * 1.0) / 2.0, (py + self.explosion_y * 1.0) / 2.0, (pz + self.explosion_z * 1.0) / 2.0, dx, dy, dz);
            world.spawnParticle("smoke", px, py, pz, dx, dy, dz);
        }

        if (id > 0) {
            const block = Block.blocksList[@intCast(id)].?;
            oop.virtual(Block, "dropBlockAsItemWithChance", block, .{ world, p.x, p.y, p.z, world.getBlockMetadata(p.x, p.y, p.z), @as(f32, 0.3) });
            _ = world.setBlockWithNotify(p.x, p.y, p.z, 0);
            oop.virtual(Block, "onBlockDestroyedByExplosion", block, .{ world, p.x, p.y, p.z });
        }
    }
}
