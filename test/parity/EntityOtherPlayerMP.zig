const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const World = mc.World;
const Entity = mc.Entity;
const Other = mc.EntityOtherPlayerMP;

fn air(_: *anyopaque, _: i32, _: i32, _: i32) i32 {
    return 0;
}

fn exist(_: *anyopaque, _: i32, _: i32, _: i32, _: i32, _: i32, _: i32) bool {
    return true;
}

fn light(_: *anyopaque, _: i32, _: i32, _: i32) f32 {
    return 1.0;
}

fn rained(_: *anyopaque, _: i32, _: i32, _: i32) bool {
    return false;
}

fn others(_: *anyopaque, _: ?*Entity, _: *mc.AxisAlignedBB) []const *Entity {
    return &.{};
}

fn chunkExists(_: *anyopaque, _: i32, _: i32) bool {
    return true;
}

fn stack(s: ?*mc.ItemStack) i32 {
    const found = s orelse return -1;
    return found.item_id * 1000 + found.item_damage * 10 + found.stack_size;
}

test "other players behave as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();

    mc.Material.clinit();
    const saved_blocks = mc.Block.blocksList;
    defer mc.Block.blocksList = saved_blocks;
    mc.Block.blocksList = @splat(null);
    mc.Blocks.clinit();
    const saved_items = mc.Item.itemsList;
    defer mc.Item.itemsList = saved_items;
    mc.Item.itemsList = @splat(null);
    mc.StatList.reset();
    defer mc.StatList.reset();
    mc.StatList.func_27360_a();

    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = air;
    vtable.getBlockMetadata = air;
    vtable.checkChunksExist = exist;
    vtable.getLightBrightness = light;
    vtable.canBlockBeRainedOn = rained;
    vtable.getEntitiesWithinAABBExcludingEntity = others;
    var chunks: mc.IChunkProvider.VTable = undefined;
    chunks.chunkExists = chunkExists;
    var nothing: u8 = 0;

    var info: mc.WorldInfo = undefined;
    var provider: mc.WorldProvider = undefined;
    var world: World = undefined;
    var player: *Other = undefined;

    var it = fixture.iter(@embedFile("fixtures/EntityOtherPlayerMP.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            _ = arena.reset(.retain_capacity);
            const a = arena.allocator();
            mc.AxisAlignedBB.clearBoundingBoxPool();
            provider = .{ .gpa = a };
            info.spawn_x = r.arg(i32, 1);
            info.spawn_y = r.arg(i32, 2);
            info.spawn_z = r.arg(i32, 3);
            world = .{ .rand = .init(1), .gpa = a, .multiplayer_world = true };
            world.world_info = &info;
            world.provider = &provider;
            world.hooks = .{ .ptr = &nothing, .vtable = &vtable };
            world.chunk_provider = .{ .ptr = &nothing, .vtable = &chunks };
            player = try Other.init(&world, r.arg([]const u8, 0));
            const e = oop.cast(Entity, player);
            try r.expect(f64, 0, e.pos_x);
            try r.expect(f64, 1, e.pos_y);
            try r.expect(f64, 2, e.pos_z);
            try r.expect(f32, 3, e.y_offset);
            try r.expect(f32, 4, e.step_height);
            try r.expect(bool, 5, e.no_clip);
            try r.expect(f32, 6, player.base.field_22062_y);
            try r.expect(f64, 7, e.render_distance_weight);
            try std.testing.expectEqualStrings(r.ret([]const u8, 8), e.skin_url orelse "-");
            try r.expect(f32, 9, oop.virtual(Entity, "getShadowSize", e, .{}));
            try r.expect(bool, 10, oop.virtual(Entity, "attackEntityFrom", e, .{ null, 100 }));
            try r.expect(i32, 11, player.base.base.health);
        } else if (r.is("reset")) {
            const e = oop.cast(Entity, player);
            e.y_offset = 1.5;
            oop.virtual(mc.EntityPlayer, "resetHeight", &player.base, .{});
            try r.expect(f32, 0, e.y_offset);
        } else if (r.is("goal")) {
            oop.virtual(Entity, "setPositionAndRotation2", oop.cast(Entity, player), .{ r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f32, 3), r.arg(f32, 4), r.arg(i32, 5) });
        } else if (r.is("tick")) {
            const e = oop.cast(Entity, player);
            const living = &player.base.base;
            e.motion_x = r.arg(f64, 1);
            e.motion_y = r.arg(f64, 2);
            e.motion_z = r.arg(f64, 3);
            e.on_ground = r.arg(bool, 4);
            living.health = r.arg(i32, 5);
            if (r.arg(bool, 6)) player.base.swingItem();
            if (r.arg(bool, 0)) {
                oop.virtual(Entity, "onUpdate", e, .{});
            } else {
                oop.virtual(mc.EntityLiving, "onLivingUpdate", living, .{});
            }
            try r.expect(f64, 0, e.pos_x);
            try r.expect(f64, 1, e.pos_y);
            try r.expect(f64, 2, e.pos_z);
            try r.expect(f64, 3, e.prev_pos_x);
            try r.expect(f64, 4, e.bounding_box.min_y);
            try r.expect(f32, 5, e.rotation_yaw);
            try r.expect(f32, 6, e.rotation_pitch);
            try r.expect(f32, 7, player.base.field_775_e);
            try r.expect(f32, 8, player.base.field_774_f);
            try r.expect(f32, 9, living.field_9328_r);
            try r.expect(f32, 10, living.field_705_q);
            try r.expect(f32, 11, living.field_704_r);
            try r.expect(f32, 12, living.field_703_s);
            try r.expect(f32, 13, living.swing_progress);
            try r.expect(f32, 14, player.base.field_22062_y);
            try r.expect(f32, 15, e.y_offset);
            try r.expect(i32, 16, player.field_785_bg);
        } else if (r.is("outfit")) {
            const slot = r.arg(i32, 0);
            player.base.inventory.current_item = r.arg(i32, 3);
            oop.virtual(Entity, "outfitWithItem", oop.cast(Entity, player), .{ slot, r.arg(i32, 1), r.arg(i32, 2) });
            const found = if (slot == 0)
                player.base.inventory.main_inventory[@intCast(player.base.inventory.current_item)]
            else
                player.base.inventory.armor_inventory[@intCast(slot - 1)];
            try r.expect(i32, 0, stack(found));
            player.func_6420_o();
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
