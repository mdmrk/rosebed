const std = @import("std");

const java = @import("java");

const Block = @import("../block/Block.zig");
const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Container = @import("../item/Container.zig");
const ItemStack = @import("../item/ItemStack.zig");
const Packet = @import("../net/Packet.zig");
const Packet103SetSlot = @import("../net/Packet103SetSlot.zig");
const Packet104WindowItems = @import("../net/Packet104WindowItems.zig");
const Packet53BlockChange = @import("../net/Packet53BlockChange.zig");
const ChunkCoordIntPair = @import("../util/ChunkCoordIntPair.zig");
const World = @import("World.zig");

const oop = java.oop;

const ItemInWorldManager = @This();

/// What the world's classes ask of a player's handler: NetServerHandler.handle() fills it, a test stands in.
pub const NetServerHandler = struct {
    ptr: *anyopaque,
    sendPacketFn: *const fn (*anyopaque, *Packet) anyerror!void,
    kickPlayerFn: ?*const fn (*anyopaque, []const u8) anyerror!void = null,
    teleportToFn: ?*const fn (*anyopaque, f64, f64, f64, f32, f32) anyerror!void = null,

    pub fn kickPlayer(self: NetServerHandler, reason: []const u8) !void {
        try self.kickPlayerFn.?(self.ptr, reason);
    }

    pub fn teleportTo(self: NetServerHandler, x: f64, y: f64, z: f64, yaw: f32, pitch: f32) !void {
        try self.teleportToFn.?(self.ptr, x, y, z, yaw, pitch);
    }

    pub fn sendPacket(self: NetServerHandler, packet: *Packet) !void {
        try self.sendPacketFn(self.ptr, packet);
    }
};

// TODO(port: EntityPlayerMP)
pub const EntityPlayerMP = struct {
    base: EntityPlayer = .{},
    player_net_server_handler: NetServerHandler,
    field_9155_d: f64 = 0,
    field_9154_e: f64 = 0,
    loaded_chunks: std.ArrayList(ChunkCoordIntPair) = .empty,
    field_420_ah: java.HashSet(ChunkCoordIntPair, ChunkContext) = .empty,
    item_in_world_manager: ?ItemInWorldManager = null,
    hooks: ?*const Hooks = null,
    // TODO(port: EntityPlayerMP) what getInventory returns.
    player_inventory: [5]?ItemStack = @splat(null),
    is_changing_quantity_only: bool = false,

    pub const Hooks = struct {
        func_20057_k: *const fn (*EntityPlayerMP) anyerror!void,
        func_22068_s: *const fn (*EntityPlayerMP) anyerror!void,
        func_28017_a: *const fn (*EntityPlayerMP, *Container) anyerror!void,
        func_30001_B: *const fn (*EntityPlayerMP) anyerror!void,
        onUpdateEntity: ?*const fn (*EntityPlayerMP, bool) anyerror!void = null,
        handleFalling: ?*const fn (*EntityPlayerMP, f64, bool) anyerror!void = null,
    };

    // TODO(port: EntityPlayerMP) from here to setWorldHandler.
    pub fn func_30002_A(self: *EntityPlayerMP) !void {
        const entity = oop.cast(Entity, &self.base);
        if (entity.ridingEntity()) |mount| oop.virtual(Entity, "mountEntity", entity, .{mount});
        if (entity.riddenByEntity()) |rider| oop.virtual(Entity, "mountEntity", rider, .{entity});
        if (self.base.sleeping) oop.virtual(EntityPlayer, "wakeUpPlayer", &self.base, .{ true, false, false });
    }

    pub fn onUpdateEntity(self: *EntityPlayerMP, full: bool) !void {
        if (self.hooks) |h| if (h.onUpdateEntity) |f| return f(self, full);
        oop.virtual(Entity, "onUpdate", oop.cast(Entity, &self.base), .{});
    }

    pub fn handleFalling(self: *EntityPlayerMP, dy: f64, on_ground: bool) !void {
        if (self.hooks) |h| if (h.handleFalling) |f| return f(self, dy, on_ground);
        oop.virtual(Entity, "updateFallState", oop.cast(Entity, &self.base), .{ dy, on_ground });
    }

    pub fn setMovementType(self: *EntityPlayerMP, strafe: f32, forward: f32, jumping: bool, sneaking: bool, pitch: f32, yaw: f32) void {
        const entity = oop.cast(Entity, &self.base);
        self.base.base.move_strafing = strafe;
        self.base.base.move_forward = forward;
        self.base.base.is_jumping = jumping;
        entity.setSneaking(sneaking);
        entity.rotation_pitch = pitch;
        entity.rotation_yaw = yaw;
    }

    pub fn closeCraftingGui(self: *EntityPlayerMP) void {
        oop.virtual(Container, "onCraftGuiClosed", self.base.crafting_inventory.?, .{&self.base});
        self.base.crafting_inventory = self.base.inventory_slots;
    }

    pub fn updateHeldItem(self: *EntityPlayerMP) !void {
        if (!self.is_changing_quantity_only) try self.sendHeldItem();
    }

    pub fn updateCraftingInventory(self: *EntityPlayerMP, container: *Container, items: []const ?*ItemStack) !void {
        const packet = try Packet104WindowItems.initItems(container.gpa, container.window_id, items);
        defer packet.base.release();
        try self.player_net_server_handler.sendPacket(&packet.base);
        try self.sendHeldItem();
    }

    fn sendHeldItem(self: *EntityPlayerMP) !void {
        const packet = try Packet103SetSlot.initSlot(self.base.crafting_inventory.?.gpa, -1, -1, self.base.inventory.getItemStack());
        defer packet.base.release();
        try self.player_net_server_handler.sendPacket(&packet.base);
    }

    pub fn func_20057_k(self: *EntityPlayerMP) !void {
        try self.hooks.?.func_20057_k(self);
    }

    pub fn func_22068_s(self: *EntityPlayerMP) !void {
        try self.hooks.?.func_22068_s(self);
    }

    pub fn func_28017_a(self: *EntityPlayerMP, container: *Container) !void {
        try self.hooks.?.func_28017_a(self, container);
    }

    pub fn func_30001_B(self: *EntityPlayerMP) !void {
        try self.hooks.?.func_30001_B(self);
    }

    pub fn setWorldHandler(self: *EntityPlayerMP, world: *World) void {
        oop.cast(Entity, &self.base).setWorld(world);
        self.item_in_world_manager = .init(world);
        self.item_in_world_manager.?.this_player = &self.base;
    }
};

pub const ChunkContext = struct {
    pub fn hashCode(k: ChunkCoordIntPair) i32 {
        return k.hashCode();
    }

    pub fn equals(a: ChunkCoordIntPair, b: ChunkCoordIntPair) bool {
        return a.equals(b);
    }
};

this_world: *World,
/// Set by the owning EntityPlayerMP.
this_player: *EntityPlayer = undefined,
field_672_d: f32 = 0.0,
field_22055_d: i32 = 0,
field_22054_g: i32 = 0,
field_22053_h: i32 = 0,
field_22052_i: i32 = 0,
field_22051_j: i32 = 0,
field_22050_k: bool = false,
field_22049_l: i32 = 0,
field_22048_m: i32 = 0,
field_22047_n: i32 = 0,
field_22046_o: i32 = 0,

/// java: ItemInWorldManager.<init>(LWorldServer;)V
pub fn init(world: *World) ItemInWorldManager {
    return .{ .this_world = world };
}

fn blockAt(id: i32) *Block {
    return Block.blocksList[@intCast(id)].?;
}

fn strength(self: *ItemInWorldManager, id: i32) f32 {
    return oop.virtual(Block, "blockStrength", blockAt(id), .{self.this_player});
}

/// java: ItemInWorldManager.func_328_a()V
pub fn func_328_a(self: *ItemInWorldManager) !void {
    self.field_22051_j +%= 1;
    if (self.field_22050_k) {
        const elapsed = self.field_22051_j -% self.field_22046_o;
        const id = self.this_world.getBlockId(self.field_22049_l, self.field_22048_m, self.field_22047_n);
        if (id != 0) {
            const damage = self.strength(id) * @as(f32, @floatFromInt(elapsed +% 1));
            if (damage >= 1.0) {
                self.field_22050_k = false;
                _ = try self.func_325_c(self.field_22049_l, self.field_22048_m, self.field_22047_n);
            }
        } else {
            self.field_22050_k = false;
        }
    }
}

/// java: ItemInWorldManager.func_324_a(IIII)V
pub fn func_324_a(self: *ItemInWorldManager, x: i32, y: i32, z: i32, face: i32) !void {
    self.this_world.onBlockHit(null, x, y, z, face);
    self.field_22055_d = self.field_22051_j;
    const id = self.this_world.getBlockId(x, y, z);
    if (id > 0) {
        oop.virtual(Block, "onBlockClicked", blockAt(id), .{ self.this_world, x, y, z, self.this_player });
    }

    if (id > 0 and self.strength(id) >= 1.0) {
        _ = try self.func_325_c(x, y, z);
    } else {
        self.field_22054_g = x;
        self.field_22053_h = y;
        self.field_22052_i = z;
    }
}

/// java: ItemInWorldManager.func_22045_b(III)V
pub fn func_22045_b(self: *ItemInWorldManager, x: i32, y: i32, z: i32) !void {
    if (x == self.field_22054_g and y == self.field_22053_h and z == self.field_22052_i) {
        const elapsed = self.field_22051_j -% self.field_22055_d;
        const id = self.this_world.getBlockId(x, y, z);
        if (id != 0) {
            const damage = self.strength(id) * @as(f32, @floatFromInt(elapsed +% 1));
            if (damage >= 0.7) {
                _ = try self.func_325_c(x, y, z);
            } else if (!self.field_22050_k) {
                self.field_22050_k = true;
                self.field_22049_l = x;
                self.field_22048_m = y;
                self.field_22047_n = z;
                self.field_22046_o = self.field_22055_d;
            }
        }
    }

    self.field_672_d = 0.0;
}

/// java: ItemInWorldManager.removeBlock(III)Z
pub fn removeBlock(self: *ItemInWorldManager, x: i32, y: i32, z: i32) bool {
    const block = Block.blocksList[@intCast(self.this_world.getBlockId(x, y, z))];
    const meta = self.this_world.getBlockMetadata(x, y, z);
    const removed = self.this_world.setBlockWithNotify(x, y, z, 0);
    if (block) |b| {
        if (removed) oop.virtual(Block, "onBlockDestroyedByPlayer", b, .{ self.this_world, x, y, z, meta });
    }

    return removed;
}

/// java: ItemInWorldManager.func_325_c(III)Z
pub fn func_325_c(self: *ItemInWorldManager, x: i32, y: i32, z: i32) !bool {
    const id = self.this_world.getBlockId(x, y, z);
    const meta = self.this_world.getBlockMetadata(x, y, z);
    const effect = id +% self.this_world.getBlockMetadata(x, y, z) *% 256;
    self.this_world.playAuxSFXFrom(self.this_player, 2001, x, y, z, effect);
    const removed = self.removeBlock(x, y, z);
    if (self.this_player.getCurrentEquippedItem()) |stack| {
        stack.onDestroyBlock(id, x, y, z, self.this_player);
        if (stack.stack_size == 0) {
            stack.func_1097_a(self.this_player);
            self.this_player.destroyCurrentEquippedItem();
        }
    }

    if (removed and self.this_player.canHarvestBlock(blockAt(id))) {
        oop.virtual(Block, "harvestBlock", blockAt(id), .{ self.this_world, self.this_player, x, y, z, meta });
        const player_mp: *EntityPlayerMP = @alignCast(@fieldParentPtr("base", self.this_player));
        const change = try Packet53BlockChange.initBlock(self.this_world.gpa, x, y, z, self.this_world);
        defer change.base.release();
        try player_mp.player_net_server_handler.sendPacket(&change.base);
    }

    return removed;
}

/// java: ItemInWorldManager.func_6154_a(LEntityPlayer;LWorld;LItemStack;)Z
pub fn func_6154_a(_: *ItemInWorldManager, player: *EntityPlayer, world: *World, stack: *ItemStack) bool {
    const size = stack.stack_size;
    const result = stack.useItemRightClick(world, player);
    if (result != stack or result.stack_size != size) {
        const current: usize = @intCast(player.inventory.current_item);
        player.inventory.main_inventory[current] = result;
        if (result.stack_size == 0) {
            player.inventory.main_inventory[current] = null;
        }

        return true;
    } else {
        return false;
    }
}

/// java: ItemInWorldManager.activeBlockOrUseItem(LEntityPlayer;LWorld;LItemStack;IIII)Z
pub fn activeBlockOrUseItem(_: *ItemInWorldManager, player: *EntityPlayer, world: *World, stack: ?*ItemStack, x: i32, y: i32, z: i32, face: i32) bool {
    const id = world.getBlockId(x, y, z);
    return if (id > 0 and oop.virtual(Block, "blockActivated", blockAt(id), .{ world, x, y, z, player }))
        true
    else if (stack) |s| s.useItem(player, world, x, y, z, face) else false;
}
