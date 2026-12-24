const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const Entity = @import("../entity/Entity.zig");
const EntityCow = @import("../entity/EntityCow.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Vec3D = @import("../util/Vec3D.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");
const Items = @import("Items.zig");

const ItemBucket = @This();

pub const Base = Item;

base: Item,
is_full: i32,

/// java: ItemBucket.<init>(II)V
pub fn init(self: *ItemBucket, id: i32, is_full: i32) void {
    self.base.init(.bucket, id);
    self.base.max_stack_size = 1;
    self.is_full = is_full;
}

/// java: ItemBucket.onItemRightClick(LItemStack;LWorld;LEntityPlayer;)LItemStack;
pub fn onItemRightClick(self: *ItemBucket, stack: *ItemStack, world: *World, player: *EntityPlayer) *ItemStack {
    const entity = &player.base.base;
    const partial: f32 = 1.0;
    const pitch = entity.prev_rotation_pitch + (entity.rotation_pitch - entity.prev_rotation_pitch) * partial;
    const yaw = entity.prev_rotation_yaw + (entity.rotation_yaw - entity.prev_rotation_yaw) * partial;
    const x = entity.prev_pos_x + (entity.pos_x - entity.prev_pos_x) * @as(f64, partial);
    const y = entity.prev_pos_y + (entity.pos_y - entity.prev_pos_y) * @as(f64, partial) + 1.62 - @as(f64, entity.y_offset);
    const z = entity.prev_pos_z + (entity.pos_z - entity.prev_pos_z) * @as(f64, partial);
    const from = Vec3D.createVector(x, y, z);
    const pi: f32 = std.math.pi;
    const yaw_cos = MathHelper.cos(-yaw * (pi / 180.0) - pi);
    const yaw_sin = MathHelper.sin(-yaw * (pi / 180.0) - pi);
    const pitch_cos = -MathHelper.cos(-pitch * (pi / 180.0));
    const pitch_sin = MathHelper.sin(-pitch * (pi / 180.0));
    const look_x = yaw_sin * pitch_cos;
    const look_z = yaw_cos * pitch_cos;
    const reach: f64 = 5.0;
    const to = from.addVector(@as(f64, look_x) * reach, @as(f64, pitch_sin) * reach, @as(f64, look_z) * reach);
    const found = world.rayTraceBlocks_do(from, to, self.is_full == 0);
    if (found) |hit| {
        if (hit.type_of_hit == .tile) {
            var bx = hit.block_x;
            var by = hit.block_y;
            var bz = hit.block_z;
            if (!oop.virtual(World, "func_6466_a", world, .{ player, bx, by, bz })) {
                return stack;
            }

            if (self.is_full == 0) {
                if (world.getBlockMaterial(bx, by, bz) == Material.water and world.getBlockMetadata(bx, by, bz) == 0) {
                    _ = world.setBlockWithNotify(bx, by, bz, 0);
                    return newStack(Items.id.bucketWater);
                }

                if (world.getBlockMaterial(bx, by, bz) == Material.lava and world.getBlockMetadata(bx, by, bz) == 0) {
                    _ = world.setBlockWithNotify(bx, by, bz, 0);
                    return newStack(Items.id.bucketLava);
                }
            } else {
                if (self.is_full < 0) {
                    return newStack(Items.id.bucketEmpty);
                }

                if (hit.side_hit == 0) {
                    by -%= 1;
                }

                if (hit.side_hit == 1) {
                    by +%= 1;
                }

                if (hit.side_hit == 2) {
                    bz -%= 1;
                }

                if (hit.side_hit == 3) {
                    bz +%= 1;
                }

                if (hit.side_hit == 4) {
                    bx -%= 1;
                }

                if (hit.side_hit == 5) {
                    bx +%= 1;
                }

                if (world.isAirBlock(bx, by, bz) or !oop.virtual(Material, "isSolid", world.getBlockMaterial(bx, by, bz), .{})) {
                    if (world.isHellWorld() and self.is_full == Blocks.id.waterMoving) {
                        const first = world.rand.nextFloat();
                        const second = world.rand.nextFloat();
                        world.playSoundEffect(x + 0.5, y + 0.5, z + 0.5, "random.fizz", 0.5, 2.6 + (first - second) * 0.8);

                        for (0..8) |_| {
                            const px = @as(f64, @floatFromInt(bx)) + java.Math.random();
                            const py = @as(f64, @floatFromInt(by)) + java.Math.random();
                            const pz = @as(f64, @floatFromInt(bz)) + java.Math.random();
                            world.spawnParticle("largesmoke", px, py, pz, 0.0, 0.0, 0.0);
                        }
                    } else {
                        _ = world.setBlockAndMetadataWithNotify(bx, by, bz, self.is_full, 0);
                    }

                    return newStack(Items.id.bucketEmpty);
                }
            }
        } else if (self.is_full == 0 and (if (hit.entity_hit) |target| isCow(target) else false)) {
            return newStack(Items.id.bucketMilk);
        }

        return stack;
    } else {
        return stack;
    }
}

// Java's `new ItemStack(item)`: the caller tells it apart from the used stack by identity.
fn newStack(item_id: i32) *ItemStack {
    const stack = std.heap.smp_allocator.create(ItemStack) catch @panic("OOM");
    stack.* = .init(item_id, 1, 0);
    return stack;
}

fn isCow(entity: *Entity) bool {
    return oop.instanceOf(EntityCow, entity);
}
