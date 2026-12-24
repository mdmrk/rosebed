const std = @import("std");

const java = @import("java");

const TileEntity = @import("../block/TileEntity.zig");
const TileEntityDispenser = @import("../block/TileEntityDispenser.zig");
const TileEntityFurnace = @import("../block/TileEntityFurnace.zig");
const Container = @import("../item/Container.zig");
const ContainerChest = @import("../item/ContainerChest.zig");
const ContainerDispenser = @import("../item/ContainerDispenser.zig");
const ContainerFurnace = @import("../item/ContainerFurnace.zig");
const ContainerWorkbench = @import("../item/ContainerWorkbench.zig");
const ICrafting = @import("../item/ICrafting.zig");
const IInventory = @import("../item/IInventory.zig");
const Item = @import("../item/Item.zig");
const ItemMapBase = @import("../item/ItemMapBase.zig");
const ItemStack = @import("../item/ItemStack.zig");
const SlotCrafting = @import("../item/SlotCrafting.zig");
const StringTranslate = @import("../misc/StringTranslate.zig");
const Packet = @import("../net/Packet.zig");
const Packet100OpenWindow = @import("../net/Packet100OpenWindow.zig");
const Packet101CloseWindow = @import("../net/Packet101CloseWindow.zig");
const Packet103SetSlot = @import("../net/Packet103SetSlot.zig");
const Packet104WindowItems = @import("../net/Packet104WindowItems.zig");
const Packet105UpdateProgressbar = @import("../net/Packet105UpdateProgressbar.zig");
const Packet17Sleep = @import("../net/Packet17Sleep.zig");
const Packet18Animation = @import("../net/Packet18Animation.zig");
const Packet200Statistic = @import("../net/Packet200Statistic.zig");
const Packet22Collect = @import("../net/Packet22Collect.zig");
const Packet39AttachEntity = @import("../net/Packet39AttachEntity.zig");
const Packet3Chat = @import("../net/Packet3Chat.zig");
const Packet51MapChunk = @import("../net/Packet51MapChunk.zig");
const Packet5PlayerInventory = @import("../net/Packet5PlayerInventory.zig");
const Packet8UpdateHealth = @import("../net/Packet8UpdateHealth.zig");
const MinecraftServer = @import("../server/MinecraftServer.zig");
const StatBase = @import("../stats/StatBase.zig");
const ChunkCoordIntPair = @import("../util/ChunkCoordIntPair.zig");
const EnumStatus = @import("../util/EnumStatus.zig").EnumStatus;
const ItemInWorldManager = @import("../world/ItemInWorldManager.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityArrow = @import("EntityArrow.zig");
const EntityItem = @import("EntityItem.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityPlayer = @import("EntityPlayer.zig");
const InventoryPlayer = @import("InventoryPlayer.zig");

const oop = java.oop;

const Class = @This();
pub const Base = EntityPlayer;
pub const NetServerHandler = ItemInWorldManager.NetServerHandler;

pub const ChunkContext = struct {
    pub fn hashCode(k: ChunkCoordIntPair) i32 {
        return k.hashCode();
    }

    pub fn equals(a: ChunkCoordIntPair, b: ChunkCoordIntPair) bool {
        return a.equals(b);
    }
};

/// What a test answers in place of the player's own methods.
pub const Hooks = struct {
    func_20057_k: ?*const fn (*Class) anyerror!void = null,
    func_22068_s: ?*const fn (*Class) anyerror!void = null,
    func_28017_a: ?*const fn (*Class, *Container) anyerror!void = null,
    func_30001_B: ?*const fn (*Class) anyerror!void = null,
    onUpdateEntity: ?*const fn (*Class, bool) anyerror!void = null,
    handleFalling: ?*const fn (*Class, f64, bool) anyerror!void = null,
};

base: EntityPlayer = .{ .base = .{ .base = .{ .kind = .player_mp } } },
player_net_server_handler: NetServerHandler = .none,
mc_server: *MinecraftServer = undefined,
item_in_world_manager: ?ItemInWorldManager = null,
field_9155_d: f64 = 0,
field_9154_e: f64 = 0,
loaded_chunks: std.ArrayList(ChunkCoordIntPair) = .empty,
field_420_ah: java.HashSet(ChunkCoordIntPair, ChunkContext) = .empty,
last_health: i32 = -99999999,
ticks_of_invuln: i32 = 60,
/// What was last sent as equipment; compared by identity.
player_inventory: [5]?*ItemStack = @splat(null),
current_window_id: i32 = 0,
is_changing_quantity_only: bool = false,
hooks: ?*const Hooks = null,

fn asEntity(self: *Class) *Entity {
    return &self.base.base.base;
}

fn theWorld(self: *Class) *World {
    return self.asEntity().world_obj.?;
}

/// java: EntityPlayerMP.<init>(LMinecraftServer;LWorld;Ljava/lang/String;LItemInWorldManager;)V
pub fn init(gpa: std.mem.Allocator, mc_server: *MinecraftServer, world: *World, username: []const u8, manager: ItemInWorldManager) !*Class {
    const self = try gpa.create(Class);
    errdefer gpa.destroy(self);
    const name = try gpa.dupe(u8, username);
    self.* = .{};
    EntityPlayer.init(&self.base, .player_mp, world);
    const e = self.asEntity();
    self.item_in_world_manager = manager;
    self.item_in_world_manager.?.this_player = &self.base;
    const spawn = world.getSpawnPoint();
    var x = spawn.x;
    var z = spawn.z;
    var y = spawn.y;
    if (!world.worldProvider().has_no_sky) {
        x +%= e.rand.nextIntBound(20) - 10;
        y = world.findTopSolidBlock(x, z);
        z +%= e.rand.nextIntBound(20) - 10;
    }

    e.setLocationAndAngles(@as(f64, @floatFromInt(x)) + 0.5, @floatFromInt(y), @as(f64, @floatFromInt(z)) + 0.5, 0.0, 0.0);
    self.mc_server = mc_server;
    e.step_height = 0.0;
    self.base.username = name;
    e.y_offset = 0.0;
    return self;
}

// The garbage collector's part, for a player made by init.
pub fn destroy(self: *Class, gpa: std.mem.Allocator) void {
    self.loaded_chunks.deinit(gpa);
    self.field_420_ah.deinit(gpa);
    gpa.free(self.base.username);
    self.base.deinit();
    gpa.destroy(self);
}

// Takes over the reference of a new packet.
fn send(self: *Class, packet: anytype) void {
    defer packet.base.release();
    self.sendShared(&packet.base);
}

fn sendShared(self: *Class, packet: *Packet) void {
    self.player_net_server_handler.sendPacket(packet) catch @panic("OOM");
}

// Takes over the reference of a new packet.
fn sendToTracked(self: *Class, entity: *Entity, packet: anytype) void {
    defer packet.base.release();
    const tracker = self.mc_server.getEntityTracker(self.base.dimension);
    tracker.sendPacketToTrackedPlayers(entity, &packet.base) catch @panic("OOM");
}

fn teleport(self: *Class) void {
    const e = self.asEntity();
    self.player_net_server_handler.teleportTo(e.pos_x, e.pos_y, e.pos_z, e.rotation_yaw, e.rotation_pitch) catch @panic("OOM");
}

/// java: EntityPlayerMP.setWorldHandler(LWorld;)V
pub fn setWorld(self: *Class, world: *World) void {
    oop.super(Class, "setWorld", self, .{world});
    self.item_in_world_manager = .init(world);
    self.item_in_world_manager.?.this_player = &self.base;
}

fn openListener(self: *Class) error{ListenerAlreadyListening}!void {
    try oop.virtual(Container, "onCraftGuiOpened", self.base.crafting_inventory.?, .{ICrafting.from(Class, self)});
}

/// java: EntityPlayerMP.func_20057_k()V
pub fn func_20057_k(self: *Class) !void {
    if (self.hooks) |h| if (h.func_20057_k) |f| return f(self);
    try self.openListener();
}

/// java: EntityPlayerMP.getInventory()[LItemStack;
pub fn getInventory(self: *Class) ?[]?*ItemStack {
    return &self.player_inventory;
}

/// java: EntityPlayerMP.resetHeight()V
pub fn resetHeight(self: *Class) void {
    self.asEntity().y_offset = 0.0;
}

/// java: EntityPlayerMP.getEyeHeight()F
pub fn getEyeHeight(_: *Class) f32 {
    return 1.62;
}

/// java: EntityPlayerMP.onUpdate()V
pub fn onUpdate(self: *Class) void {
    self.item_in_world_manager.?.func_328_a() catch @panic("OOM");
    self.ticks_of_invuln -%= 1;
    oop.virtual(Container, "updateCraftingResults", self.base.crafting_inventory.?, .{});

    var slot: i32 = 0;
    while (slot < 5) : (slot += 1) {
        const stack = self.getEquipmentInSlot(slot);
        const i: usize = @intCast(slot);
        if (stack != self.player_inventory[i]) {
            const e = self.asEntity();
            const packet = Packet5PlayerInventory.initItem(e.gpa, e.entity_id, slot, stack) catch @panic("OOM");
            self.sendToTracked(e, packet);
            self.player_inventory[i] = stack;
        }
    }
}

/// java: EntityPlayerMP.getEquipmentInSlot(I)LItemStack;
pub fn getEquipmentInSlot(self: *Class, slot: i32) ?*ItemStack {
    return if (slot == 0) self.base.inventory.getCurrentItem() else self.base.inventory.armor_inventory[@intCast(slot - 1)];
}

/// java: EntityPlayerMP.onDeath(LEntity;)V
pub fn onDeath(self: *Class, _: ?*Entity) void {
    self.base.inventory.dropAllItems();
}

/// java: EntityPlayerMP.attackEntityFrom(LEntity;I)Z
pub fn attackEntityFrom(self: *Class, attacker: ?*Entity, damage: i32) bool {
    if (self.ticks_of_invuln > 0) return false;
    if (!self.mc_server.pvp_on) {
        if (attacker) |a| {
            if (oop.instanceOf(EntityPlayer, a)) return false;

            if (oop.instanceOf(EntityArrow, a)) {
                const arrow = oop.cast(EntityArrow, a);
                if (arrow.owner) |owner| {
                    if (oop.instanceOf(EntityPlayer, owner)) return false;
                }
            }
        }
    }

    return oop.super(Class, "attackEntityFrom", self, .{ attacker, damage });
}

/// java: EntityPlayerMP.isPVPEnabled()Z
pub fn func_27025_G(self: *Class) bool {
    return self.mc_server.pvp_on;
}

/// java: EntityPlayerMP.heal(I)V
pub fn heal(self: *Class, amount: i32) void {
    oop.super(Class, "heal", self, .{amount});
}

/// java: EntityPlayerMP.onUpdateEntity(Z)V
pub fn onUpdateEntity(self: *Class, full: bool) !void {
    if (self.hooks) |h| if (h.onUpdateEntity) |f| return f(self, full);
    oop.super(Class, "onUpdate", self, .{});
    const e = self.asEntity();

    var slot: i32 = 0;
    while (slot < self.base.inventory.getSizeInventory()) : (slot += 1) {
        const found = self.base.inventory.getStackInSlot(slot);
        if (found) |stack| {
            const item = Item.itemsList[@intCast(stack.item_id)].?;
            if (oop.virtual(Item, "shouldRotateAroundWhenRendering", item, .{}) and self.player_net_server_handler.getNumChunkDataPackets() <= 2) {
                const map = oop.cast(ItemMapBase, item);
                if (oop.virtual(ItemMapBase, "func_28022_b", map, .{ stack, self.theWorld(), &self.base })) |packet| {
                    defer packet.release();
                    try self.player_net_server_handler.sendPacket(packet);
                }
            }
        }
    }

    if (full and self.loaded_chunks.items.len != 0) {
        const chunk = self.loaded_chunks.items[0];
        if (self.player_net_server_handler.getNumChunkDataPackets() < 4) {
            const world = self.mc_server.getWorldManager(self.base.dimension);
            _ = self.loaded_chunks.orderedRemove(0);
            const x = chunk.chunk_x_pos *% 16;
            const z = chunk.chunk_z_pos *% 16;
            const packet = try Packet51MapChunk.initRegion(e.gpa, x, 0, z, 16, 128, 16, &world.base);
            self.send(packet);
            var tiles = try world.getTileEntityList(e.gpa, x, 0, z, x +% 16, 128, z +% 16);
            defer tiles.deinit(e.gpa);

            var i: usize = 0;
            while (i < tiles.items.len) : (i += 1) {
                self.getTileEntityInfo(tiles.items[i]);
            }
        }
    }

    if (self.base.in_portal) {
        if (try self.mc_server.property_manager_obj.getBooleanProperty("allow-nether", true)) {
            if (self.base.crafting_inventory != self.base.inventory_slots) {
                oop.virtual(EntityPlayer, "closeScreen", &self.base, .{});
            }

            if (e.ridingEntity()) |mount| {
                oop.virtual(Entity, "mountEntity", e, .{mount});
            } else {
                self.base.time_in_portal += 0.0125;
                if (self.base.time_in_portal >= 1.0) {
                    self.base.time_in_portal = 1.0;
                    self.base.time_until_portal = 10;
                    try self.mc_server.config_manager.?.sendPlayerToOtherDimension(self);
                }
            }

            self.base.in_portal = false;
        }
    } else {
        if (self.base.time_in_portal > 0.0) {
            self.base.time_in_portal -= 0.05;
        }

        if (self.base.time_in_portal < 0.0) {
            self.base.time_in_portal = 0.0;
        }
    }

    if (self.base.time_until_portal > 0) {
        self.base.time_until_portal -= 1;
    }

    if (self.base.base.health != self.last_health) {
        self.send(try Packet8UpdateHealth.initHealth(e.gpa, self.base.base.health));
        self.last_health = self.base.base.health;
    }
}

/// java: EntityPlayerMP.getTileEntityInfo(LTileEntity;)V
fn getTileEntityInfo(self: *Class, tile: ?*TileEntity) void {
    if (tile) |found| {
        if (oop.virtual(TileEntity, "getDescriptionPacket", found, .{})) |packet| {
            defer packet.release();
            self.sendShared(packet);
        }
    }
}

/// java: EntityPlayerMP.onLivingUpdate()V
pub fn onLivingUpdate(self: *Class) void {
    oop.super(Class, "onLivingUpdate", self, .{});
}

/// java: EntityPlayerMP.onItemPickup(LEntity;I)V
pub fn onItemPickup(self: *Class, entity: *Entity, amount: i32) void {
    if (!entity.is_dead) {
        const e = self.asEntity();
        if (oop.instanceOf(EntityItem, entity)) {
            self.sendToTracked(entity, Packet22Collect.initCollect(e.gpa, entity.entity_id, e.entity_id) catch @panic("OOM"));
        }

        if (oop.instanceOf(EntityArrow, entity)) {
            self.sendToTracked(entity, Packet22Collect.initCollect(e.gpa, entity.entity_id, e.entity_id) catch @panic("OOM"));
        }
    }

    oop.super(Class, "onItemPickup", self, .{ entity, amount });
    oop.virtual(Container, "updateCraftingResults", self.base.crafting_inventory.?, .{});
}

/// java: EntityPlayerMP.swingItem()V
pub fn swingItem(self: *Class) void {
    if (!self.base.is_swinging) {
        self.base.swing_progress_int = -1;
        self.base.is_swinging = true;
        const e = self.asEntity();
        self.sendToTracked(e, Packet18Animation.initAnimation(e.gpa, e, 1) catch @panic("OOM"));
    }
}

/// java: EntityPlayerMP.func_22068_s()V
pub fn func_22068_s(self: *Class) !void {
    if (self.hooks) |h| if (h.func_22068_s) |f| return f(self);
}

/// java: EntityPlayerMP.goToSleep(III)LEnumStatus;
pub fn sleepInBedAt(self: *Class, x: i32, y: i32, z: i32) EnumStatus {
    const status = oop.super(Class, "sleepInBedAt", self, .{ x, y, z });
    if (status == .ok) {
        const e = self.asEntity();
        const tracker = self.mc_server.getEntityTracker(self.base.dimension);
        const packet = Packet17Sleep.initSleep(e.gpa, e, 0, x, y, z) catch @panic("OOM");
        defer packet.base.release();
        tracker.sendPacketToTrackedPlayers(e, &packet.base) catch @panic("OOM");
        self.teleport();
        self.sendShared(&packet.base);
    }

    return status;
}

/// java: EntityPlayerMP.wakeUpPlayer(ZZZ)V
pub fn wakeUpPlayer(self: *Class, reset_timer: bool, update_flag: bool, set_spawn: bool) void {
    if (oop.virtual(EntityLiving, "isPlayerSleeping", &self.base.base, .{})) {
        const e = self.asEntity();
        const tracker = self.mc_server.getEntityTracker(self.base.dimension);
        const packet = Packet18Animation.initAnimation(e.gpa, e, 3) catch @panic("OOM");
        defer packet.base.release();
        tracker.sendPacketToTrackedPlayersAndTrackedEntity(e, &packet.base) catch @panic("OOM");
    }

    oop.super(Class, "wakeUpPlayer", self, .{ reset_timer, update_flag, set_spawn });
    if (!self.player_net_server_handler.isNull()) {
        self.teleport();
    }
}

/// java: EntityPlayerMP.mountEntity(LEntity;)V
pub fn mountEntity(self: *Class, target: ?*Entity) void {
    oop.super(Class, "mountEntity", self, .{target});
    const e = self.asEntity();
    self.send(Packet39AttachEntity.initAttach(e.gpa, e, e.ridingEntity()) catch @panic("OOM"));
    self.teleport();
}

/// java: EntityPlayerMP.updateFallState(DZ)V
pub fn updateFallState(_: *Class, _: f64, _: bool) void {}

/// java: EntityPlayerMP.handleFalling(DZ)V
pub fn handleFalling(self: *Class, dy: f64, on_ground: bool) !void {
    if (self.hooks) |h| if (h.handleFalling) |f| return f(self, dy, on_ground);
    oop.super(Class, "updateFallState", self, .{ dy, on_ground });
}

/// java: EntityPlayerMP.getNextWidowId()V
fn getNextWidowId(self: *Class) void {
    self.current_window_id = java.int.irem(self.current_window_id, 100) +% 1;
}

fn sendOpenWindow(self: *Class, inventory_type: i32, title: []const u8, slots: i32) void {
    const gpa = self.asEntity().gpa;
    self.send(Packet100OpenWindow.initWindow(gpa, self.current_window_id, inventory_type, title, slots) catch @panic("OOM"));
}

fn showContainer(self: *Class, container: *Container) void {
    self.base.crafting_inventory = container;
    container.window_id = self.current_window_id;
    // A container made just now has no listeners.
    self.openListener() catch unreachable;
}

/// java: EntityPlayerMP.displayWorkbenchGUI(III)V
pub fn displayWorkbenchGUI(self: *Class, x: i32, y: i32, z: i32) void {
    self.getNextWidowId();
    self.sendOpenWindow(1, "Crafting", 9);
    const bench = ContainerWorkbench.init(self.asEntity().gpa, &self.base.inventory, self.theWorld(), x, y, z) catch @panic("OOM");
    self.showContainer(&bench.base);
}

/// java: EntityPlayerMP.displayGUIChest(LIInventory;)V
pub fn displayGUIChest(self: *Class, inventory: ?IInventory) void {
    const chest = inventory.?;
    self.getNextWidowId();
    self.sendOpenWindow(0, chest.getInvName(), chest.getSizeInventory());
    const container = ContainerChest.init(self.asEntity().gpa, IInventory.from(InventoryPlayer, &self.base.inventory), chest) catch @panic("OOM");
    self.showContainer(&container.base);
}

/// java: EntityPlayerMP.displayGUIFurnace(LTileEntityFurnace;)V
pub fn displayGUIFurnace(self: *Class, furnace: *TileEntityFurnace) void {
    self.getNextWidowId();
    self.sendOpenWindow(2, furnace.getInvName(), furnace.getSizeInventory());
    const container = ContainerFurnace.init(self.asEntity().gpa, &self.base.inventory, furnace) catch @panic("OOM");
    self.showContainer(&container.base);
}

/// java: EntityPlayerMP.displayGUIDispenser(LTileEntityDispenser;)V
pub fn displayGUIDispenser(self: *Class, dispenser: *TileEntityDispenser) void {
    self.getNextWidowId();
    self.sendOpenWindow(3, dispenser.getInvName(), dispenser.getSizeInventory());
    const container = ContainerDispenser.init(self.asEntity().gpa, IInventory.from(InventoryPlayer, &self.base.inventory), dispenser) catch @panic("OOM");
    self.showContainer(&container.base);
}

/// java: EntityPlayerMP.updateCraftingInventorySlot(LContainer;ILItemStack;)V
pub fn updateCraftingInventorySlot(self: *Class, container: *Container, slot: i32, stack: ?*ItemStack) void {
    if (!oop.instanceOf(SlotCrafting, container.getSlot(slot))) {
        if (!self.is_changing_quantity_only) {
            self.send(Packet103SetSlot.initSlot(container.gpa, container.window_id, slot, stack) catch @panic("OOM"));
        }
    }
}

/// java: EntityPlayerMP.func_28017_a(LContainer;)V
pub fn func_28017_a(self: *Class, container: *Container) !void {
    if (self.hooks) |h| if (h.func_28017_a) |f| return f(self, container);
    const items = try container.func_28127_b(container.gpa);
    defer container.gpa.free(items);
    self.updateCraftingInventory(container, items);
}

/// java: EntityPlayerMP.updateCraftingInventory(LContainer;Ljava/util/List;)V
pub fn updateCraftingInventory(self: *Class, container: *Container, items: []const ?*ItemStack) void {
    self.send(Packet104WindowItems.initItems(container.gpa, container.window_id, items) catch @panic("OOM"));
    self.sendHeldItem();
}

fn sendHeldItem(self: *Class) void {
    const gpa = self.base.crafting_inventory.?.gpa;
    self.send(Packet103SetSlot.initSlot(gpa, -1, -1, self.base.inventory.getItemStack()) catch @panic("OOM"));
}

/// java: EntityPlayerMP.updateCraftingInventoryInfo(LContainer;II)V
pub fn updateCraftingInventoryInfo(self: *Class, container: *Container, id: i32, value: i32) void {
    self.send(Packet105UpdateProgressbar.initProgress(container.gpa, container.window_id, id, value) catch @panic("OOM"));
}

/// java: EntityPlayerMP.onItemStackChanged(LItemStack;)V
pub fn onItemStackChanged(_: *Class, _: ?*ItemStack) void {}

/// java: EntityPlayerMP.usePersonalCraftingInventory()V
pub fn closeScreen(self: *Class) void {
    const container = self.base.crafting_inventory.?;
    self.send(Packet101CloseWindow.initWindow(container.gpa, container.window_id) catch @panic("OOM"));
    self.closeCraftingGui();
}

/// java: EntityPlayerMP.updateHeldItem()V
pub fn updateHeldItem(self: *Class) void {
    if (!self.is_changing_quantity_only) self.sendHeldItem();
}

/// java: EntityPlayerMP.closeCraftingGui()V
pub fn closeCraftingGui(self: *Class) void {
    oop.virtual(Container, "onCraftGuiClosed", self.base.crafting_inventory.?, .{&self.base});
    self.base.crafting_inventory = self.base.inventory_slots;
}

/// java: EntityPlayerMP.setMovementType(FFZZFF)V
pub fn setMovementType(self: *Class, strafe: f32, forward: f32, jumping: bool, sneaking: bool, pitch: f32, yaw: f32) void {
    const e = self.asEntity();
    self.base.base.move_strafing = strafe;
    self.base.base.move_forward = forward;
    self.base.base.is_jumping = jumping;
    e.setSneaking(sneaking);
    e.rotation_pitch = pitch;
    e.rotation_yaw = yaw;
}

/// java: EntityPlayerMP.addStat(LStatBase;I)V
pub fn addStat(self: *Class, found: ?*StatBase, amount_in: i32) void {
    var amount = amount_in;
    if (found) |stat| {
        if (!stat.field_27088_g) {
            const gpa = self.asEntity().gpa;
            while (amount > 100) {
                self.send(Packet200Statistic.initStatistic(gpa, stat.stat_id, 100) catch @panic("OOM"));
                amount -= 100;
            }

            self.send(Packet200Statistic.initStatistic(gpa, stat.stat_id, amount) catch @panic("OOM"));
        }
    }
}

/// java: EntityPlayerMP.func_30002_A()V
pub fn func_30002_A(self: *Class) !void {
    const e = self.asEntity();
    if (e.ridingEntity()) |mount| oop.virtual(Entity, "mountEntity", e, .{mount});
    if (e.riddenByEntity()) |rider| oop.virtual(Entity, "mountEntity", rider, .{e});
    if (self.base.sleeping) oop.virtual(EntityPlayer, "wakeUpPlayer", &self.base, .{ true, false, false });
}

/// java: EntityPlayerMP.func_30001_B()V
pub fn func_30001_B(self: *Class) !void {
    if (self.hooks) |h| if (h.func_30001_B) |f| return f(self);
    self.last_health = -99999999;
}

/// java: EntityPlayerMP.func_22061_a(Ljava/lang/String;)V
pub fn addChatMessage(self: *Class, key: []const u8) void {
    const message = StringTranslate.getInstance().translateKey(key);
    self.send(Packet3Chat.initMessage(self.asEntity().gpa, message) catch @panic("OOM"));
}
