const std = @import("std");

const Blocks = @import("../block/Blocks.zig");
const EntityBoat = @import("../entity/EntityBoat.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Vec3D = @import("../util/Vec3D.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemBoat = @This();

pub const Base = Item;

base: Item,

/// java: ItemBoat.<init>(I)V
pub fn init(self: *ItemBoat, id: i32) void {
    self.base.init(.boat, id);
    self.base.max_stack_size = 1;
}

/// java: ItemBoat.onItemRightClick(LItemStack;LWorld;LEntityPlayer;)LItemStack;
pub fn onItemRightClick(_: *ItemBoat, stack: *ItemStack, world: *World, player: *EntityPlayer) *ItemStack {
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
    const hit = world.rayTraceBlocks_do(from, to, true);
    if (hit == null) {
        return stack;
    } else {
        if (hit.?.type_of_hit == .tile) {
            const bx = hit.?.block_x;
            var by = hit.?.block_y;
            const bz = hit.?.block_z;
            if (!world.isMultiplayerWorld()) {
                if (world.getBlockId(bx, by, bz) == Blocks.id.snow) {
                    by -%= 1;
                }

                const boat = EntityBoat.init(
                    world,
                    @as(f32, @floatFromInt(bx)) + 0.5,
                    @as(f32, @floatFromInt(by)) + 1.0,
                    @as(f32, @floatFromInt(bz)) + 0.5,
                );
                _ = world.entityJoinedWorld(&boat.base);
            }

            stack.stack_size -%= 1;
        }

        return stack;
    }
}
