const std = @import("std");

const java = @import("java");
const oop = java.oop;

const TileEntitySign = @import("../block/TileEntitySign.zig");
const Entity = @import("../entity/Entity.zig");
const EntityBoat = @import("../entity/EntityBoat.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const InventoryPlayer = @import("../entity/InventoryPlayer.zig");
const Container = @import("../item/Container.zig");
const IInventory = @import("../item/IInventory.zig");
const ItemStack = @import("../item/ItemStack.zig");
const ChatAllowedCharacters = @import("../misc/ChatAllowedCharacters.zig");
const ConsoleCommandHandler = @import("../server/ConsoleCommandHandler.zig");
const MinecraftServer = @import("../server/MinecraftServer.zig");
const ServerConfigurationManager = @import("../server/ServerConfigurationManager.zig");
const ICommandListener = @import("../util/ICommandListener.zig");
const MathHelper = @import("../util/MathHelper.zig");
const ItemInWorldManager = @import("../world/ItemInWorldManager.zig");
const NetHandler = @import("NetHandler.zig");
const NetworkManager = @import("NetworkManager.zig");
const Packet = @import("Packet.zig");
const Packet0KeepAlive = @import("Packet0KeepAlive.zig");
const Packet101CloseWindow = @import("Packet101CloseWindow.zig");
const Packet102WindowClick = @import("Packet102WindowClick.zig");
const Packet103SetSlot = @import("Packet103SetSlot.zig");
const Packet106Transaction = @import("Packet106Transaction.zig");
const Packet10Flying = @import("Packet10Flying.zig");
const Packet130UpdateSign = @import("Packet130UpdateSign.zig");
const Packet13PlayerLookMove = @import("Packet13PlayerLookMove.zig");
const Packet14BlockDig = @import("Packet14BlockDig.zig");
const Packet15Place = @import("Packet15Place.zig");
const Packet16BlockItemSwitch = @import("Packet16BlockItemSwitch.zig");
const Packet18Animation = @import("Packet18Animation.zig");
const Packet19EntityAction = @import("Packet19EntityAction.zig");
const Packet255KickDisconnect = @import("Packet255KickDisconnect.zig");
const Packet27Position = @import("Packet27Position.zig");
const Packet3Chat = @import("Packet3Chat.zig");
const Packet53BlockChange = @import("Packet53BlockChange.zig");
const Packet7UseEntity = @import("Packet7UseEntity.zig");
const Packet9Respawn = @import("Packet9Respawn.zig");

const EntityPlayerMP = ItemInWorldManager.EntityPlayerMP;

const Class = @This();

fn logMinecraft(level: MinecraftServer.Level, message: []const u8) void {
    MinecraftServer.logger(level, message);
}

/// java: NetServerHandler.<clinit>()V
pub var logger: *const fn (MinecraftServer.Level, []const u8) void = logMinecraft;

/// System.out, which a test captures.
pub var print_line: *const fn ([]const u8) void = printDefault;

fn printDefault(line: []const u8) void {
    std.log.scoped(.stdout).info("{s}", .{line});
}

gpa: std.mem.Allocator,
net_manager: *NetworkManager,
connection_closed: bool = false,
mc_server: *MinecraftServer,
player_entity: *EntityPlayerMP,
field_15_f: i32 = 0,
field_22004_g: i32 = 0,
player_in_air_time: i32 = 0,
field_22003_h: bool = false,
last_pos_x: f64 = 0,
last_pos_y: f64 = 0,
last_pos_z: f64 = 0,
has_moved: bool = true,
field_10_k: java.HashMap(i32, i16, java.IntegerContext) = .empty,
// Java's exception from a packet handler leaves processReadPackets and reaches the caller of handlePackets.
handler_error: ?anyerror = null,

/// java: NetServerHandler.<init>(LMinecraftServer;LNetworkManager;LEntityPlayerMP;)V
pub fn init(gpa: std.mem.Allocator, mc_server: *MinecraftServer, net_manager: *NetworkManager, player: *EntityPlayerMP) !*Class {
    const self = try gpa.create(Class);
    self.* = .{ .gpa = gpa, .mc_server = mc_server, .net_manager = net_manager, .player_entity = player };
    net_manager.setNetHandler(self.netHandler());
    player.player_net_server_handler = self.handle();
    return self;
}

/// Also frees the connection, which this handler took over from the login.
pub fn deinit(self: *Class) void {
    self.net_manager.deinit();
    self.field_10_k.deinit(self.gpa);
    self.gpa.destroy(self);
}

/// The reference the world's classes keep to this handler.
pub fn handle(self: *Class) ItemInWorldManager.NetServerHandler {
    const gen = struct {
        fn from(p: *anyopaque) *Class {
            return @ptrCast(@alignCast(p));
        }
        fn send(p: *anyopaque, packet: *Packet) anyerror!void {
            try from(p).sendPacket(packet);
        }
        fn kick(p: *anyopaque, reason: []const u8) anyerror!void {
            try from(p).kickPlayer(reason);
        }
        fn teleport(p: *anyopaque, x: f64, y: f64, z: f64, yaw: f32, pitch: f32) anyerror!void {
            try from(p).teleportTo(x, y, z, yaw, pitch);
        }
        fn chunkPackets(p: *anyopaque) i32 {
            return from(p).getNumChunkDataPackets();
        }
    };
    return .{ .ptr = self, .sendPacketFn = gen.send, .kickPlayerFn = gen.kick, .teleportToFn = gen.teleport, .getNumChunkDataPacketsFn = gen.chunkPackets };
}

pub fn netHandler(self: *Class) NetHandler {
    const gen = struct {
        fn from(p: *anyopaque) *Class {
            return @ptrCast(@alignCast(p));
        }
        // After an exception Java reads no further packet of this player.
        fn on(comptime name: []const u8, comptime P: type) *const fn (*anyopaque, *P) void {
            return struct {
                fn call(p: *anyopaque, packet: *P) void {
                    const s = from(p);
                    if (s.handler_error != null) return;
                    @field(Class, name)(s, packet) catch |e| {
                        s.handler_error = e;
                    };
                }
            }.call;
        }
        fn isServer(p: *anyopaque) bool {
            return from(p).isServerHandler();
        }
        fn errorMessage(p: *anyopaque, reason: []const u8, args: []const []const u8) void {
            const s = from(p);
            if (s.handler_error != null) return;
            s.handleErrorMessage(reason, args) catch |e| {
                s.handler_error = e;
            };
        }
        const vtable: NetHandler.VTable = .{
            .isServerHandler = isServer,
            .registerPacket = on("registerPacket", Packet),
            .handleErrorMessage = errorMessage,
            .handlePosition = on("handleMovementTypePacket", Packet27Position),
            .handleFlying = on("handleFlying", Packet10Flying),
            .handleBlockDig = on("handleBlockDig", Packet14BlockDig),
            .handlePlace = on("handlePlace", Packet15Place),
            .handleBlockItemSwitch = on("handleBlockItemSwitch", Packet16BlockItemSwitch),
            .handleChat = on("handleChat", Packet3Chat),
            .handleArmAnimation = on("handleArmAnimation", Packet18Animation),
            .handleEntityAction = on("func_21001_a", Packet19EntityAction),
            .handleKickDisconnect = on("handleKickDisconnect", Packet255KickDisconnect),
            .handleUseEntity = on("func_6006_a", Packet7UseEntity),
            .handleRespawn = on("handleRespawnPacket", Packet9Respawn),
            .handleCloseWindow = on("handleCraftingGuiClosedPacked", Packet101CloseWindow),
            .handleWindowClick = on("func_20007_a", Packet102WindowClick),
            .handleTransaction = on("func_20008_a", Packet106Transaction),
            .handleSignUpdate = on("handleUpdateSign", Packet130UpdateSign),
        };
    };
    return .{ .ptr = self, .vtable = &gen.vtable };
}

fn entityOf(player: *EntityPlayerMP) *Entity {
    return oop.cast(Entity, &player.base);
}

fn config(self: *Class) *ServerConfigurationManager {
    return self.mc_server.config_manager.?;
}

fn logf(self: *Class, level: MinecraftServer.Level, comptime fmt: []const u8, args: anytype) !void {
    const message = try std.fmt.allocPrint(self.gpa, fmt, args);
    defer self.gpa.free(message);
    logger(level, message);
}

fn printf(self: *Class, comptime fmt: []const u8, args: anytype) !void {
    const message = try std.fmt.allocPrint(self.gpa, fmt, args);
    defer self.gpa.free(message);
    print_line(message);
}

// Takes over the reference of a new packet.
fn sendNew(self: *Class, packet: anytype) !void {
    const base = oop.cast(Packet, packet);
    defer base.release();
    try self.sendPacket(base);
}

// `playerEntity.playerNetServerHandler.sendPacket(...)`
fn sendToPlayer(self: *Class, packet: anytype) !void {
    const base = oop.cast(Packet, packet);
    defer base.release();
    try self.player_entity.player_net_server_handler.sendPacket(base);
}

fn broadcast(self: *Class, comptime fmt: []const u8, args: anytype) !void {
    const message = try std.fmt.allocPrint(self.gpa, fmt, args);
    defer self.gpa.free(message);
    const chat = try Packet3Chat.initMessage(self.gpa, message);
    defer chat.base.release();
    try self.config().sendPacketToAllPlayers(&chat.base);
}

/// java: NetServerHandler.handlePackets()V
pub fn handlePackets(self: *Class) !void {
    self.field_22003_h = false;
    self.net_manager.processReadPackets();
    if (self.handler_error) |e| {
        self.handler_error = null;
        return e;
    }
    if (self.field_15_f -% self.field_22004_g > 20) {
        try self.sendNew(try Packet0KeepAlive.init(self.gpa));
    }
}

/// java: NetServerHandler.kickPlayer(Ljava/lang/String;)V
pub fn kickPlayer(self: *Class, reason: []const u8) !void {
    try self.player_entity.func_30002_A();
    try self.sendNew(try Packet255KickDisconnect.initReason(self.gpa, reason));
    try self.net_manager.func_28142_c();
    try self.broadcast("\u{00a7}e{s} left the game.", .{self.player_entity.base.username});
    try self.config().playerLoggedOut(self.player_entity);
    self.connection_closed = true;
}

/// java: NetServerHandler.handleMovementTypePacket(LPacket27Position;)V
pub fn handleMovementTypePacket(self: *Class, packet: *Packet27Position) !void {
    self.player_entity.setMovementType(packet.func_22031_c(), packet.func_22028_e(), packet.func_22032_g(), packet.func_22030_h(), packet.func_22029_d(), packet.func_22033_f());
}

/// java: NetServerHandler.handleFlying(LPacket10Flying;)V
pub fn handleFlying(self: *Class, packet: *Packet10Flying) !void {
    const world = self.mc_server.getWorldManager(self.player_entity.base.dimension);
    self.field_22003_h = true;
    if (!self.has_moved) {
        const dy = packet.y_position - self.last_pos_y;
        if (packet.x_position == self.last_pos_x and dy * dy < 0.01 and packet.z_position == self.last_pos_z) {
            self.has_moved = true;
        }
    }

    if (self.has_moved) {
        const player = self.player_entity;
        const entity = entityOf(player);
        if (entity.ridingEntity() != null) {
            var yaw = entity.rotation_yaw;
            var pitch = entity.rotation_pitch;
            try placeRider(entity.ridingEntity().?);
            const x = entity.pos_x;
            const y = entity.pos_y;
            const z = entity.pos_z;
            var dx: f64 = 0.0;
            var dz: f64 = 0.0;
            if (packet.rotating) {
                yaw = packet.yaw;
                pitch = packet.pitch;
            }

            if (packet.moving and packet.y_position == -999.0 and packet.stance == -999.0) {
                dx = packet.x_position;
                dz = packet.z_position;
            }

            entity.on_ground = packet.on_ground;
            try player.onUpdateEntity(true);
            oop.virtual(Entity, "moveEntity", entity, .{ dx, @as(f64, 0.0), dz });
            oop.virtual(Entity, "setPositionAndRotation", entity, .{ x, y, z, yaw, pitch });
            entity.motion_x = dx;
            entity.motion_z = dz;
            if (entity.ridingEntity()) |mount| {
                world.func_12017_b(mount, true);
            }

            if (entity.ridingEntity()) |mount| {
                try placeRider(mount);
            }

            try self.config().func_613_b(self.player_entity);
            const moved = entityOf(self.player_entity);
            self.last_pos_x = moved.pos_x;
            self.last_pos_y = moved.pos_y;
            self.last_pos_z = moved.pos_z;
            world.base.updateEntity(moved);
            return;
        }

        if (isSleeping(player)) {
            try player.onUpdateEntity(true);
            oop.virtual(Entity, "setPositionAndRotation", entity, .{ self.last_pos_x, self.last_pos_y, self.last_pos_z, entity.rotation_yaw, entity.rotation_pitch });
            world.base.updateEntity(entity);
            return;
        }

        const start_y = entity.pos_y;
        self.last_pos_x = entity.pos_x;
        self.last_pos_y = entity.pos_y;
        self.last_pos_z = entity.pos_z;
        var x = entity.pos_x;
        var y = entity.pos_y;
        var z = entity.pos_z;
        var yaw = entity.rotation_yaw;
        var pitch = entity.rotation_pitch;
        if (packet.moving and packet.y_position == -999.0 and packet.stance == -999.0) {
            packet.moving = false;
        }

        if (packet.moving) {
            x = packet.x_position;
            y = packet.y_position;
            z = packet.z_position;
            const stance = packet.stance - packet.y_position;
            if (!isSleeping(player) and (stance > 1.65 or stance < 0.1)) {
                try self.kickPlayer("Illegal stance");
                const text = try java.FloatingDecimal.toString(self.gpa, stance);
                defer self.gpa.free(text);
                try self.logf(.warning, "{s} had an illegal stance: {s}", .{ self.player_entity.base.username, text });
                return;
            }

            if (@abs(packet.x_position) > 3.2e7 or @abs(packet.z_position) > 3.2e7) {
                try self.kickPlayer("Illegal position");
                return;
            }
        }

        if (packet.rotating) {
            yaw = packet.yaw;
            pitch = packet.pitch;
        }

        try player.onUpdateEntity(true);
        entity.y_size = 0.0;
        oop.virtual(Entity, "setPositionAndRotation", entity, .{ self.last_pos_x, self.last_pos_y, self.last_pos_z, yaw, pitch });
        if (!self.has_moved) {
            return;
        }

        var dx = x - entity.pos_x;
        var dy = y - entity.pos_y;
        var dz = z - entity.pos_z;
        var distance = dx * dx + dy * dy + dz * dz;
        if (distance > 100.0) {
            try self.logf(.warning, "{s} moved too quickly!", .{player.base.username});
            try self.kickPlayer("You moved too quickly :( (Hacking?)");
            return;
        }

        const inset: f32 = 1.0 / 16.0;
        const margin: f64 = inset;
        const was_clear = world.base.getCollidingBoundingBoxes(entity, entity.bounding_box.copy().getInsetBoundingBox(margin, margin, margin)).len == 0;
        oop.virtual(Entity, "moveEntity", entity, .{ dx, dy, dz });
        dx = x - entity.pos_x;
        dy = y - entity.pos_y;
        if (dy > -0.5 or dy < 0.5) {
            dy = 0.0;
        }

        dz = z - entity.pos_z;
        distance = dx * dx + dy * dy + dz * dz;
        var wrong = false;
        if (distance > 1.0 / 16.0 and !isSleeping(player)) {
            wrong = true;
            try self.logf(.warning, "{s} moved wrongly!", .{player.base.username});
            try self.printPosition("Got position ", x, y, z);
            try self.printPosition("Expected ", entity.pos_x, entity.pos_y, entity.pos_z);
        }

        oop.virtual(Entity, "setPositionAndRotation", entity, .{ x, y, z, yaw, pitch });
        const is_clear = world.base.getCollidingBoundingBoxes(entity, entity.bounding_box.copy().getInsetBoundingBox(margin, margin, margin)).len == 0;
        if (was_clear and (wrong or !is_clear) and !isSleeping(player)) {
            try self.teleportTo(self.last_pos_x, self.last_pos_y, self.last_pos_z, yaw, pitch);
            return;
        }

        const below = entity.bounding_box.copy().expand(margin, margin, margin).addCoord(0.0, -0.55, 0.0);
        if (!self.mc_server.allow_flight and !world.base.func_27069_b(below)) {
            if (dy >= -0.03125) {
                self.player_in_air_time +%= 1;
                if (self.player_in_air_time > 80) {
                    try self.logf(.warning, "{s} was kicked for floating too long!", .{player.base.username});
                    try self.kickPlayer("Flying is not enabled on this server");
                    return;
                }
            }
        } else {
            self.player_in_air_time = 0;
        }

        entity.on_ground = packet.on_ground;
        try self.config().func_613_b(self.player_entity);
        try self.player_entity.handleFalling(entityOf(self.player_entity).pos_y - start_y, packet.on_ground);
    }
}

// A minecart forgets a rider who has died, though the rider still sits in it: Java then stops at a null. A boat looks first.
fn placeRider(mount: *Entity) !void {
    if (mount.ridden_by_entity == null and !oop.instanceOf(EntityBoat, mount)) return error.NullPointer;
    oop.virtual(Entity, "updateRiderPosition", mount, .{});
}

// func_22057_E
fn isSleeping(player: *EntityPlayerMP) bool {
    return oop.virtual(EntityLiving, "isPlayerSleeping", &player.base.base, .{});
}

fn printPosition(self: *Class, label: []const u8, x: f64, y: f64, z: f64) !void {
    const a = try java.FloatingDecimal.toString(self.gpa, x);
    defer self.gpa.free(a);
    const b = try java.FloatingDecimal.toString(self.gpa, y);
    defer self.gpa.free(b);
    const c = try java.FloatingDecimal.toString(self.gpa, z);
    defer self.gpa.free(c);
    try self.printf("{s}{s}, {s}, {s}", .{ label, a, b, c });
}

/// java: NetServerHandler.teleportTo(DDDFF)V
pub fn teleportTo(self: *Class, x: f64, y: f64, z: f64, yaw: f32, pitch: f32) !void {
    self.has_moved = false;
    self.last_pos_x = x;
    self.last_pos_y = y;
    self.last_pos_z = z;
    oop.virtual(Entity, "setPositionAndRotation", entityOf(self.player_entity), .{ x, y, z, yaw, pitch });
    try self.sendToPlayer(try Packet13PlayerLookMove.initPositionLook(self.gpa, x, y + @as(f64, @as(f32, 1.62)), y, z, yaw, pitch, false));
}

/// java: NetServerHandler.handleBlockDig(LPacket14BlockDig;)V
pub fn handleBlockDig(self: *Class, packet: *Packet14BlockDig) !void {
    const world = self.mc_server.getWorldManager(self.player_entity.base.dimension);
    if (packet.status == 4) {
        self.player_entity.base.dropCurrentItem();
    } else {
        world.field_819_z = world.base.worldProvider().world_type != 0 or try self.config().isOp(self.player_entity.base.username);
        const trusted = world.field_819_z;
        var check_distance = false;
        if (packet.status == 0) {
            check_distance = true;
        }

        if (packet.status == 2) {
            check_distance = true;
        }

        const x = packet.x_position;
        const y = packet.y_position;
        const z = packet.z_position;
        const entity = entityOf(self.player_entity);
        if (check_distance) {
            if (distanceSq(entity, x, y, z) > 36.0) {
                return;
            }
        }

        const spawn = world.base.getSpawnPoint();
        const from_x = java.int.f2i(MathHelper.abs(@floatFromInt(x -% spawn.x)));
        var from_spawn = java.int.f2i(MathHelper.abs(@floatFromInt(z -% spawn.z)));
        if (from_x > from_spawn) {
            from_spawn = from_x;
        }

        if (packet.status == 0) {
            if (from_spawn <= 16 and !trusted) {
                try self.sendToPlayer(try Packet53BlockChange.initBlock(self.gpa, x, y, z, &world.base));
            } else {
                try self.player_entity.item_in_world_manager.?.func_324_a(x, y, z, packet.face);
            }
        } else if (packet.status == 2) {
            try self.player_entity.item_in_world_manager.?.func_22045_b(x, y, z);
            if (world.base.getBlockId(x, y, z) != 0) {
                try self.sendToPlayer(try Packet53BlockChange.initBlock(self.gpa, x, y, z, &world.base));
            }
        } else if (packet.status == 3) {
            if (distanceSq(entityOf(self.player_entity), x, y, z) < 256.0) {
                try self.sendToPlayer(try Packet53BlockChange.initBlock(self.gpa, x, y, z, &world.base));
            }
        }

        world.field_819_z = false;
    }
}

// From the player to the middle of a block.
fn distanceSq(entity: *const Entity, x: i32, y: i32, z: i32) f64 {
    const dx = entity.pos_x - (@as(f64, @floatFromInt(x)) + 0.5);
    const dy = entity.pos_y - (@as(f64, @floatFromInt(y)) + 0.5);
    const dz = entity.pos_z - (@as(f64, @floatFromInt(z)) + 0.5);
    return dx * dx + dy * dy + dz * dz;
}

/// java: NetServerHandler.handlePlace(LPacket15Place;)V
pub fn handlePlace(self: *Class, packet: *Packet15Place) !void {
    const world = self.mc_server.getWorldManager(self.player_entity.base.dimension);
    var stack = self.player_entity.base.inventory.getCurrentItem();
    world.field_819_z = world.base.worldProvider().world_type != 0 or try self.config().isOp(self.player_entity.base.username);
    const trusted = world.field_819_z;
    if (packet.direction == 255) {
        const held = stack orelse return;
        _ = self.player_entity.item_in_world_manager.?.func_6154_a(&self.player_entity.base, &world.base, held);
    } else {
        var x = packet.x_position;
        var y = packet.y_position;
        var z = packet.z_position;
        const face = packet.direction;
        const spawn = world.base.getSpawnPoint();
        const from_x = java.int.f2i(MathHelper.abs(@floatFromInt(x -% spawn.x)));
        var from_spawn = java.int.f2i(MathHelper.abs(@floatFromInt(z -% spawn.z)));
        if (from_x > from_spawn) {
            from_spawn = from_x;
        }

        if (self.has_moved and entityOf(self.player_entity).getDistanceSq(@as(f64, @floatFromInt(x)) + 0.5, @as(f64, @floatFromInt(y)) + 0.5, @as(f64, @floatFromInt(z)) + 0.5) < 64.0 and (from_spawn > 16 or trusted)) {
            _ = self.player_entity.item_in_world_manager.?.activeBlockOrUseItem(&self.player_entity.base, &world.base, stack, x, y, z, face);
        }

        try self.sendToPlayer(try Packet53BlockChange.initBlock(self.gpa, x, y, z, &world.base));
        if (face == 0) y -%= 1;
        if (face == 1) y +%= 1;
        if (face == 2) z -%= 1;
        if (face == 3) z +%= 1;
        if (face == 4) x -%= 1;
        if (face == 5) x +%= 1;

        try self.sendToPlayer(try Packet53BlockChange.initBlock(self.gpa, x, y, z, &world.base));
    }

    const player = &self.player_entity.base;
    const inventory = &player.inventory;
    stack = inventory.getCurrentItem();
    if (stack != null and stack.?.stack_size == 0) {
        inventory.main_inventory[@intCast(inventory.current_item)] = null;
    }

    self.player_entity.is_changing_quantity_only = true;
    // A new stack: EntityPlayerMP.onUpdate sees by its identity that the equipment changed.
    if (inventory.main_inventory[@intCast(inventory.current_item)]) |held| {
        const copy = try entityOf(self.player_entity).gpa.create(ItemStack);
        copy.* = ItemStack.copyItemStack(held).?;
        inventory.main_inventory[@intCast(inventory.current_item)] = copy;
    }
    const slot = player.crafting_inventory.?.func_20127_a(.from(InventoryPlayer, inventory), inventory.current_item);
    oop.virtual(Container, "updateCraftingResults", player.crafting_inventory.?, .{});
    self.player_entity.is_changing_quantity_only = false;
    const sent: ?*const ItemStack = if (packet.item_stack) |*s| s else null;
    if (!ItemStack.areItemStacksEqual(inventory.getCurrentItem(), sent)) {
        const window = player.crafting_inventory.?.window_id;
        const number = (slot orelse return error.NullPointer).slot_number;
        try self.sendNew(try Packet103SetSlot.initSlot(self.gpa, window, number, inventory.getCurrentItem()));
    }

    world.field_819_z = false;
}

/// java: NetServerHandler.handleErrorMessage(Ljava/lang/String;[Ljava/lang/Object;)V
pub fn handleErrorMessage(self: *Class, reason: []const u8, _: []const []const u8) !void {
    try self.logf(.info, "{s} lost connection: {s}", .{ self.player_entity.base.username, reason });
    try self.broadcast("\u{00a7}e{s} left the game.", .{self.player_entity.base.username});
    try self.config().playerLoggedOut(self.player_entity);
    self.connection_closed = true;
}

/// java: NetServerHandler.registerPacket(LPacket;)V
pub fn registerPacket(self: *Class, packet: *Packet) !void {
    const name = Packet.mappings.id_to_class[@intCast(packet.getPacketId())].?.name;
    try self.logf(.warning, "class net.minecraft.src.NetServerHandler wasn't prepared to deal with a class net.minecraft.src.{s}", .{name});
    try self.kickPlayer("Protocol error, unexpected packet");
}

/// java: NetServerHandler.sendPacket(LPacket;)V
/// The queue takes its own reference; the caller keeps theirs.
pub fn sendPacket(self: *Class, packet: *Packet) !void {
    try self.net_manager.addToSendQueue(packet);
    self.field_22004_g = self.field_15_f;
}

/// java: NetServerHandler.handleBlockItemSwitch(LPacket16BlockItemSwitch;)V
pub fn handleBlockItemSwitch(self: *Class, packet: *Packet16BlockItemSwitch) !void {
    if (packet.id >= 0 and packet.id <= InventoryPlayer.func_25054_e()) {
        self.player_entity.base.inventory.current_item = packet.id;
    } else {
        try self.logf(.warning, "{s} tried to set an invalid carried item", .{self.player_entity.base.username});
    }
}

/// java: NetServerHandler.handleChat(LPacket3Chat;)V
pub fn handleChat(self: *Class, packet: *Packet3Chat) !void {
    const message = packet.message orelse return error.NullPointer;
    if (java.string.length(message) > 100) {
        try self.kickPlayer("Chat message too long");
    } else {
        const text = ConsoleCommandHandler.trim(message);

        var chars: java.string.Utf16Iterator = .{ .bytes = text };
        while (chars.next()) |c| {
            if (std.mem.indexOfScalar(u16, ChatAllowedCharacters.allowedCharacters, c) == null) {
                try self.kickPlayer("Illegal characters in chat");
                return;
            }
        }

        if (std.mem.startsWith(u8, text, "/")) {
            try self.handleSlashCommand(text);
        } else {
            const line = try std.fmt.allocPrint(self.gpa, "<{s}> {s}", .{ self.player_entity.base.username, text });
            defer self.gpa.free(line);
            logger(.info, line);
            try self.broadcast("{s}", .{line});
        }
    }
}

/// java: NetServerHandler.handleSlashCommand(Ljava/lang/String;)V
fn handleSlashCommand(self: *Class, command: []const u8) !void {
    var arena_state: std.heap.ArenaAllocator = .init(self.gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const lower = try ConsoleCommandHandler.toLowerCase(arena, command);
    const username = self.player_entity.base.username;

    if (std.mem.startsWith(u8, lower, "/me ")) {
        const line = try std.fmt.allocPrint(arena, "* {s} {s}", .{ username, try ConsoleCommandHandler.argument(command) });
        logger(.info, line);
        try self.broadcast("{s}", .{line});
    } else if (std.mem.startsWith(u8, lower, "/kill")) {
        _ = oop.virtual(Entity, "attackEntityFrom", entityOf(self.player_entity), .{ null, 1000 });
    } else if (std.mem.startsWith(u8, lower, "/tell ")) {
        const parts = try ConsoleCommandHandler.split(arena, command);
        if (parts.len >= 3) {
            const rest = try ConsoleCommandHandler.argument(try ConsoleCommandHandler.argument(command));
            const line = try std.fmt.allocPrint(arena, "\u{00a7}7{s} whispers {s}", .{ username, rest });
            try self.logf(.info, "{s} to {s}", .{ line, parts[1] });
            const chat = try Packet3Chat.initMessage(self.gpa, line);
            defer chat.base.release();
            if (!try self.config().sendPacketToPlayer(parts[1], &chat.base)) {
                try self.sendNew(try Packet3Chat.initMessage(self.gpa, "\u{00a7}cThere's no player by that name online."));
            }
        }
    } else {
        if (try self.config().isOp(username)) {
            const rest = command[1..];
            try self.logf(.info, "{s} issued server command: {s}", .{ username, rest });
            try self.mc_server.addCommand(rest, .from(Class, self));
        } else {
            try self.logf(.info, "{s} tried command: {s}", .{ username, command[1..] });
        }
    }
}

/// java: NetServerHandler.handleArmAnimation(LPacket18Animation;)V
pub fn handleArmAnimation(self: *Class, packet: *Packet18Animation) !void {
    if (packet.animate == 1) {
        oop.virtual(EntityPlayer, "swingItem", &self.player_entity.base, .{});
    }
}

/// java: NetServerHandler.func_21001_a(LPacket19EntityAction;)V
pub fn func_21001_a(self: *Class, packet: *Packet19EntityAction) !void {
    if (packet.state == 1) {
        entityOf(self.player_entity).setSneaking(true);
    } else if (packet.state == 2) {
        entityOf(self.player_entity).setSneaking(false);
    } else if (packet.state == 3) {
        oop.virtual(EntityPlayer, "wakeUpPlayer", &self.player_entity.base, .{ false, true, true });
        self.has_moved = false;
    }
}

/// java: NetServerHandler.handleKickDisconnect(LPacket255KickDisconnect;)V
pub fn handleKickDisconnect(self: *Class, _: *Packet255KickDisconnect) !void {
    self.net_manager.networkShutdown("disconnect.quitting", &.{});
}

/// java: NetServerHandler.getNumChunkDataPackets()I
pub fn getNumChunkDataPackets(self: *Class) i32 {
    return self.net_manager.getNumChunkDataPackets();
}

/// java: NetServerHandler.log(Ljava/lang/String;)V
pub fn log(self: *Class, message: []const u8) void {
    self.trySendGray(message) catch |e| std.log.warn("{t}", .{e});
}

fn trySendGray(self: *Class, message: []const u8) !void {
    const line = try std.fmt.allocPrint(self.gpa, "\u{00a7}7{s}", .{message});
    defer self.gpa.free(line);
    try self.sendNew(try Packet3Chat.initMessage(self.gpa, line));
}

/// java: NetServerHandler.getUsername()Ljava/lang/String;
pub fn getUsername(self: *Class) []const u8 {
    return self.player_entity.base.username;
}

/// java: NetServerHandler.func_6006_a(LPacket7UseEntity;)V
pub fn func_6006_a(self: *Class, packet: *Packet7UseEntity) !void {
    const world = self.mc_server.getWorldManager(self.player_entity.base.dimension);
    const found = world.func_6158_a(packet.target_entity);
    if (found) |target| {
        const player = &self.player_entity.base;
        if (player.base.canEntityBeSeen(target) and entityOf(self.player_entity).getDistanceSqToEntity(target) < 36.0) {
            if (packet.is_left_click == 0) {
                player.useCurrentItemOnEntity(target);
            } else if (packet.is_left_click == 1) {
                player.attackTargetEntityWithCurrentItem(target);
            }
        }
    }
}

/// java: NetServerHandler.handleRespawnPacket(LPacket9Respawn;)V
pub fn handleRespawnPacket(self: *Class, _: *Packet9Respawn) !void {
    if (self.player_entity.base.base.health <= 0) {
        self.player_entity = try self.config().recreatePlayerEntity(self.player_entity, 0);
    }
}

/// java: NetServerHandler.handleCraftingGuiClosedPacked(LPacket101CloseWindow;)V
pub fn handleCraftingGuiClosedPacked(self: *Class, _: *Packet101CloseWindow) !void {
    self.player_entity.closeCraftingGui();
}

/// java: NetServerHandler.func_20007_a(LPacket102WindowClick;)V
pub fn func_20007_a(self: *Class, packet: *Packet102WindowClick) !void {
    const player = &self.player_entity.base;
    if (player.crafting_inventory.?.window_id == packet.window_id and player.crafting_inventory.?.getCanCraft(player)) {
        // A slot the window does not have, before the click has changed anything.
        const slots = player.crafting_inventory.?.slots.items.len;
        const reads_slot = (packet.mouse_click == 0 or packet.mouse_click == 1) and packet.inventory_slot != -999;
        if (reads_slot and (packet.inventory_slot < 0 or packet.inventory_slot >= slots)) return error.IndexOutOfBounds;
        const result = player.crafting_inventory.?.func_27280_a(packet.inventory_slot, packet.mouse_click, packet.field_27050_f, player);
        const sent: ?*const ItemStack = if (packet.item_stack) |*s| s else null;
        const got: ?*const ItemStack = if (result) |*s| s else null;
        if (ItemStack.areItemStacksEqual(sent, got)) {
            try self.sendToPlayer(try Packet106Transaction.initTransaction(self.gpa, packet.window_id, packet.action, true));
            self.player_entity.is_changing_quantity_only = true;
            oop.virtual(Container, "updateCraftingResults", player.crafting_inventory.?, .{});
            self.player_entity.updateHeldItem();
            self.player_entity.is_changing_quantity_only = false;
        } else {
            _ = try self.field_10_k.put(self.gpa, player.crafting_inventory.?.window_id, packet.action);
            try self.sendToPlayer(try Packet106Transaction.initTransaction(self.gpa, packet.window_id, packet.action, false));
            player.crafting_inventory.?.setCanCraft(player, false);
            const container = player.crafting_inventory.?;
            const stacks = try container.func_28127_b(self.gpa);
            defer self.gpa.free(stacks);
            self.player_entity.updateCraftingInventory(container, stacks);
        }
    }
}

/// java: NetServerHandler.func_20008_a(LPacket106Transaction;)V
pub fn func_20008_a(self: *Class, packet: *Packet106Transaction) !void {
    const player = &self.player_entity.base;
    const action = self.field_10_k.get(player.crafting_inventory.?.window_id);
    if (action != null and packet.field_20028_b == action.? and player.crafting_inventory.?.window_id == packet.window_id and !player.crafting_inventory.?.getCanCraft(player)) {
        player.crafting_inventory.?.setCanCraft(player, true);
    }
}

/// java: NetServerHandler.handleUpdateSign(LPacket130UpdateSign;)V
pub fn handleUpdateSign(self: *Class, packet: *Packet130UpdateSign) !void {
    const world = self.mc_server.getWorldManager(self.player_entity.base.dimension);
    if (world.base.blockExists(packet.x_position, packet.y_position, packet.z_position)) {
        const tile = world.base.getBlockTileEntity(packet.x_position, packet.y_position, packet.z_position);
        const sign: ?*TileEntitySign = if (tile != null and oop.instanceOf(TileEntitySign, tile.?)) oop.cast(TileEntitySign, tile.?) else null;
        if (sign) |s| {
            if (!s.getIsEditAble()) {
                const message = try std.fmt.allocPrint(self.gpa, "Player {s} just tried to change non-editable sign", .{self.player_entity.base.username});
                defer self.gpa.free(message);
                self.mc_server.logWarning(message);
                return;
            }
        }

        const lines = if (packet.sign_lines) |*l| l else return error.NullPointer;
        for (lines) |*line| {
            var valid = true;
            const text = line.* orelse return error.NullPointer;
            if (java.string.length(text) > 15) {
                valid = false;
            } else {
                var chars: java.string.Utf16Iterator = .{ .bytes = text };
                while (chars.next()) |c| {
                    if (std.mem.indexOfScalar(u16, ChatAllowedCharacters.allowedCharacters, c) == null) {
                        valid = false;
                    }
                }
            }

            if (!valid) {
                const replacement = try packet.base.gpa.dupe(u8, "!?");
                packet.base.gpa.free(text);
                line.* = replacement;
            }
        }

        if (sign) |s| {
            const x = packet.x_position;
            const y = packet.y_position;
            const z = packet.z_position;

            // The packet's lines die with it; the sign's own are never freed.
            for (&s.sign_text, lines) |*text, line| {
                text.* = try s.gpa.dupe(u8, line.?);
            }

            s.setEditable(false);
            s.base.onInventoryChanged();
            world.base.markBlockNeedsUpdate(x, y, z);
        }
    }
}

/// java: NetServerHandler.isServerHandler()Z
pub fn isServerHandler(_: *const Class) bool {
    return true;
}
