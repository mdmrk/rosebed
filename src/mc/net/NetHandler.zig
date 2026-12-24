const java = @import("java");
const oop = java.oop;

const Packet = @import("Packet.zig");
const Packet10Flying = @import("Packet10Flying.zig");
const Packet131MapData = @import("Packet131MapData.zig");
const Packet14BlockDig = @import("Packet14BlockDig.zig");
const Packet15Place = @import("Packet15Place.zig");
const Packet16BlockItemSwitch = @import("Packet16BlockItemSwitch.zig");
const Packet17Sleep = @import("Packet17Sleep.zig");
const Packet18Animation = @import("Packet18Animation.zig");
const Packet19EntityAction = @import("Packet19EntityAction.zig");
const Packet1Login = @import("Packet1Login.zig");
const Packet2Handshake = @import("Packet2Handshake.zig");
const Packet3Chat = @import("Packet3Chat.zig");
const Packet4UpdateTime = @import("Packet4UpdateTime.zig");
const Packet5PlayerInventory = @import("Packet5PlayerInventory.zig");
const Packet6SpawnPosition = @import("Packet6SpawnPosition.zig");
const Packet7UseEntity = @import("Packet7UseEntity.zig");
const Packet8UpdateHealth = @import("Packet8UpdateHealth.zig");
const Packet9Respawn = @import("Packet9Respawn.zig");

const NetHandler = @This();

// TODO(port: packets-1): stand-ins for the packet classes the handlers name.
pub const Packet20NamedEntitySpawn = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet21PickupSpawn = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet22Collect = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet23VehicleSpawn = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet24MobSpawn = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet25EntityPainting = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet27Position = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet28EntityVelocity = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet29DestroyEntity = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet30Entity = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet34EntityTeleport = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet38EntityStatus = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet39AttachEntity = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};

// TODO(port: packets-2): stand-ins for the packet classes the handlers name.
pub const Packet40EntityMetadata = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet50PreChunk = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet51MapChunk = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet52MultiBlockChange = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet53BlockChange = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet54PlayNoteBlock = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet60Explosion = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet61DoorChange = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet70Bed = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet71Weather = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};

// TODO(port: packets-3): stand-ins for the packet classes the handlers name.
pub const Packet100OpenWindow = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet101CloseWindow = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet102WindowClick = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet103SetSlot = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet104WindowItems = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet105UpdateProgressbar = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet106Transaction = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet130UpdateSign = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet200Statistic = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};
pub const Packet255KickDisconnect = struct {
    pub const Base = Packet;
    base: Packet = undefined,
};

ptr: *anyopaque,
vtable: *const VTable,

/// A null entry is the method of the Java base class.
pub const VTable = struct {
    isServerHandler: *const fn (ptr: *anyopaque) bool,
    registerPacket: ?*const fn (ptr: *anyopaque, packet: *Packet) void = null,
    handleErrorMessage: ?*const fn (ptr: *anyopaque, reason: []const u8, args: []const []const u8) void = null,
    handleMapChunk: ?*const fn (ptr: *anyopaque, packet: *Packet51MapChunk) void = null,
    handleKickDisconnect: ?*const fn (ptr: *anyopaque, packet: *Packet255KickDisconnect) void = null,
    handleLogin: ?*const fn (ptr: *anyopaque, packet: *Packet1Login) void = null,
    handleFlying: ?*const fn (ptr: *anyopaque, packet: *Packet10Flying) void = null,
    handleMultiBlockChange: ?*const fn (ptr: *anyopaque, packet: *Packet52MultiBlockChange) void = null,
    handleBlockDig: ?*const fn (ptr: *anyopaque, packet: *Packet14BlockDig) void = null,
    handleBlockChange: ?*const fn (ptr: *anyopaque, packet: *Packet53BlockChange) void = null,
    handlePreChunk: ?*const fn (ptr: *anyopaque, packet: *Packet50PreChunk) void = null,
    handleNamedEntitySpawn: ?*const fn (ptr: *anyopaque, packet: *Packet20NamedEntitySpawn) void = null,
    handleEntity: ?*const fn (ptr: *anyopaque, packet: *Packet30Entity) void = null,
    handleEntityTeleport: ?*const fn (ptr: *anyopaque, packet: *Packet34EntityTeleport) void = null,
    handlePlace: ?*const fn (ptr: *anyopaque, packet: *Packet15Place) void = null,
    handleBlockItemSwitch: ?*const fn (ptr: *anyopaque, packet: *Packet16BlockItemSwitch) void = null,
    handleDestroyEntity: ?*const fn (ptr: *anyopaque, packet: *Packet29DestroyEntity) void = null,
    handlePickupSpawn: ?*const fn (ptr: *anyopaque, packet: *Packet21PickupSpawn) void = null,
    handleCollect: ?*const fn (ptr: *anyopaque, packet: *Packet22Collect) void = null,
    handleChat: ?*const fn (ptr: *anyopaque, packet: *Packet3Chat) void = null,
    handleVehicleSpawn: ?*const fn (ptr: *anyopaque, packet: *Packet23VehicleSpawn) void = null,
    handleArmAnimation: ?*const fn (ptr: *anyopaque, packet: *Packet18Animation) void = null,
    handleEntityAction: ?*const fn (ptr: *anyopaque, packet: *Packet19EntityAction) void = null,
    handleHandshake: ?*const fn (ptr: *anyopaque, packet: *Packet2Handshake) void = null,
    handleMobSpawn: ?*const fn (ptr: *anyopaque, packet: *Packet24MobSpawn) void = null,
    handleUpdateTime: ?*const fn (ptr: *anyopaque, packet: *Packet4UpdateTime) void = null,
    handleSpawnPosition: ?*const fn (ptr: *anyopaque, packet: *Packet6SpawnPosition) void = null,
    handleEntityVelocity: ?*const fn (ptr: *anyopaque, packet: *Packet28EntityVelocity) void = null,
    handleEntityMetadata: ?*const fn (ptr: *anyopaque, packet: *Packet40EntityMetadata) void = null,
    handleAttachEntity: ?*const fn (ptr: *anyopaque, packet: *Packet39AttachEntity) void = null,
    handleUseEntity: ?*const fn (ptr: *anyopaque, packet: *Packet7UseEntity) void = null,
    handleEntityStatus: ?*const fn (ptr: *anyopaque, packet: *Packet38EntityStatus) void = null,
    handleHealth: ?*const fn (ptr: *anyopaque, packet: *Packet8UpdateHealth) void = null,
    handleRespawn: ?*const fn (ptr: *anyopaque, packet: *Packet9Respawn) void = null,
    handleExplosion: ?*const fn (ptr: *anyopaque, packet: *Packet60Explosion) void = null,
    handleOpenWindow: ?*const fn (ptr: *anyopaque, packet: *Packet100OpenWindow) void = null,
    handleCloseWindow: ?*const fn (ptr: *anyopaque, packet: *Packet101CloseWindow) void = null,
    handleWindowClick: ?*const fn (ptr: *anyopaque, packet: *Packet102WindowClick) void = null,
    handleSetSlot: ?*const fn (ptr: *anyopaque, packet: *Packet103SetSlot) void = null,
    handleWindowItems: ?*const fn (ptr: *anyopaque, packet: *Packet104WindowItems) void = null,
    handleSignUpdate: ?*const fn (ptr: *anyopaque, packet: *Packet130UpdateSign) void = null,
    handleUpdateProgressbar: ?*const fn (ptr: *anyopaque, packet: *Packet105UpdateProgressbar) void = null,
    handlePlayerInventory: ?*const fn (ptr: *anyopaque, packet: *Packet5PlayerInventory) void = null,
    handleTransaction: ?*const fn (ptr: *anyopaque, packet: *Packet106Transaction) void = null,
    handlePainting: ?*const fn (ptr: *anyopaque, packet: *Packet25EntityPainting) void = null,
    handleNotePlay: ?*const fn (ptr: *anyopaque, packet: *Packet54PlayNoteBlock) void = null,
    handleStatistic: ?*const fn (ptr: *anyopaque, packet: *Packet200Statistic) void = null,
    handleSleep: ?*const fn (ptr: *anyopaque, packet: *Packet17Sleep) void = null,
    handlePosition: ?*const fn (ptr: *anyopaque, packet: *Packet27Position) void = null,
    handleBed: ?*const fn (ptr: *anyopaque, packet: *Packet70Bed) void = null,
    handleWeather: ?*const fn (ptr: *anyopaque, packet: *Packet71Weather) void = null,
    handleMapData: ?*const fn (ptr: *anyopaque, packet: *Packet131MapData) void = null,
    handleDoorChange: ?*const fn (ptr: *anyopaque, packet: *Packet61DoorChange) void = null,
};

fn dispatch(self: NetHandler, comptime name: []const u8, packet: anytype) void {
    if (@field(self.vtable, name)) |f| f(self.ptr, packet) else self.registerPacket(oop.cast(Packet, packet));
}

/// java: NetHandler.isServerHandler()Z
pub fn isServerHandler(self: NetHandler) bool {
    return self.vtable.isServerHandler(self.ptr);
}

/// java: NetHandler.handleMapChunk(LPacket51MapChunk;)V
pub fn handleMapChunk(self: NetHandler, packet: *Packet51MapChunk) void {
    if (self.vtable.handleMapChunk) |f| f(self.ptr, packet);
}

/// java: NetHandler.registerPacket(LPacket;)V
pub fn registerPacket(self: NetHandler, packet: *Packet) void {
    if (self.vtable.registerPacket) |f| f(self.ptr, packet);
}

/// java: NetHandler.handleErrorMessage(Ljava/lang/String;[Ljava/lang/Object;)V
pub fn handleErrorMessage(self: NetHandler, reason: []const u8, args: []const []const u8) void {
    if (self.vtable.handleErrorMessage) |f| f(self.ptr, reason, args);
}

/// java: NetHandler.handleKickDisconnect(LPacket255KickDisconnect;)V
pub fn handleKickDisconnect(self: NetHandler, packet: *Packet255KickDisconnect) void {
    self.dispatch("handleKickDisconnect", packet);
}

/// java: NetHandler.handleLogin(LPacket1Login;)V
pub fn handleLogin(self: NetHandler, packet: *Packet1Login) void {
    self.dispatch("handleLogin", packet);
}

/// java: NetHandler.handleFlying(LPacket10Flying;)V
pub fn handleFlying(self: NetHandler, packet: *Packet10Flying) void {
    self.dispatch("handleFlying", packet);
}

/// java: NetHandler.handleMultiBlockChange(LPacket52MultiBlockChange;)V
pub fn handleMultiBlockChange(self: NetHandler, packet: *Packet52MultiBlockChange) void {
    self.dispatch("handleMultiBlockChange", packet);
}

/// java: NetHandler.handleBlockDig(LPacket14BlockDig;)V
pub fn handleBlockDig(self: NetHandler, packet: *Packet14BlockDig) void {
    self.dispatch("handleBlockDig", packet);
}

/// java: NetHandler.handleBlockChange(LPacket53BlockChange;)V
pub fn handleBlockChange(self: NetHandler, packet: *Packet53BlockChange) void {
    self.dispatch("handleBlockChange", packet);
}

/// java: NetHandler.handlePreChunk(LPacket50PreChunk;)V
pub fn handlePreChunk(self: NetHandler, packet: *Packet50PreChunk) void {
    self.dispatch("handlePreChunk", packet);
}

/// java: NetHandler.handleNamedEntitySpawn(LPacket20NamedEntitySpawn;)V
pub fn handleNamedEntitySpawn(self: NetHandler, packet: *Packet20NamedEntitySpawn) void {
    self.dispatch("handleNamedEntitySpawn", packet);
}

/// java: NetHandler.handleEntity(LPacket30Entity;)V
pub fn handleEntity(self: NetHandler, packet: *Packet30Entity) void {
    self.dispatch("handleEntity", packet);
}

/// java: NetHandler.handleEntityTeleport(LPacket34EntityTeleport;)V
pub fn handleEntityTeleport(self: NetHandler, packet: *Packet34EntityTeleport) void {
    self.dispatch("handleEntityTeleport", packet);
}

/// java: NetHandler.handlePlace(LPacket15Place;)V
pub fn handlePlace(self: NetHandler, packet: *Packet15Place) void {
    self.dispatch("handlePlace", packet);
}

/// java: NetHandler.handleBlockItemSwitch(LPacket16BlockItemSwitch;)V
pub fn handleBlockItemSwitch(self: NetHandler, packet: *Packet16BlockItemSwitch) void {
    self.dispatch("handleBlockItemSwitch", packet);
}

/// java: NetHandler.handleDestroyEntity(LPacket29DestroyEntity;)V
pub fn handleDestroyEntity(self: NetHandler, packet: *Packet29DestroyEntity) void {
    self.dispatch("handleDestroyEntity", packet);
}

/// java: NetHandler.handlePickupSpawn(LPacket21PickupSpawn;)V
pub fn handlePickupSpawn(self: NetHandler, packet: *Packet21PickupSpawn) void {
    self.dispatch("handlePickupSpawn", packet);
}

/// java: NetHandler.handleCollect(LPacket22Collect;)V
pub fn handleCollect(self: NetHandler, packet: *Packet22Collect) void {
    self.dispatch("handleCollect", packet);
}

/// java: NetHandler.handleChat(LPacket3Chat;)V
pub fn handleChat(self: NetHandler, packet: *Packet3Chat) void {
    self.dispatch("handleChat", packet);
}

/// java: NetHandler.handleVehicleSpawn(LPacket23VehicleSpawn;)V
pub fn handleVehicleSpawn(self: NetHandler, packet: *Packet23VehicleSpawn) void {
    self.dispatch("handleVehicleSpawn", packet);
}

/// java: NetHandler.handleArmAnimation(LPacket18Animation;)V
pub fn handleArmAnimation(self: NetHandler, packet: *Packet18Animation) void {
    self.dispatch("handleArmAnimation", packet);
}

/// java: NetHandler.func_21147_a(LPacket19EntityAction;)V
pub fn handleEntityAction(self: NetHandler, packet: *Packet19EntityAction) void {
    self.dispatch("handleEntityAction", packet);
}

/// java: NetHandler.handleHandshake(LPacket2Handshake;)V
pub fn handleHandshake(self: NetHandler, packet: *Packet2Handshake) void {
    self.dispatch("handleHandshake", packet);
}

/// java: NetHandler.handleMobSpawn(LPacket24MobSpawn;)V
pub fn handleMobSpawn(self: NetHandler, packet: *Packet24MobSpawn) void {
    self.dispatch("handleMobSpawn", packet);
}

/// java: NetHandler.handleUpdateTime(LPacket4UpdateTime;)V
pub fn handleUpdateTime(self: NetHandler, packet: *Packet4UpdateTime) void {
    self.dispatch("handleUpdateTime", packet);
}

/// java: NetHandler.handleSpawnPosition(LPacket6SpawnPosition;)V
pub fn handleSpawnPosition(self: NetHandler, packet: *Packet6SpawnPosition) void {
    self.dispatch("handleSpawnPosition", packet);
}

/// java: NetHandler.func_6498_a(LPacket28EntityVelocity;)V
pub fn handleEntityVelocity(self: NetHandler, packet: *Packet28EntityVelocity) void {
    self.dispatch("handleEntityVelocity", packet);
}

/// java: NetHandler.func_21148_a(LPacket40EntityMetadata;)V
pub fn handleEntityMetadata(self: NetHandler, packet: *Packet40EntityMetadata) void {
    self.dispatch("handleEntityMetadata", packet);
}

/// java: NetHandler.func_6497_a(LPacket39AttachEntity;)V
pub fn handleAttachEntity(self: NetHandler, packet: *Packet39AttachEntity) void {
    self.dispatch("handleAttachEntity", packet);
}

/// java: NetHandler.handleUseEntity(LPacket7UseEntity;)V
pub fn handleUseEntity(self: NetHandler, packet: *Packet7UseEntity) void {
    self.dispatch("handleUseEntity", packet);
}

/// java: NetHandler.func_9447_a(LPacket38EntityStatus;)V
pub fn handleEntityStatus(self: NetHandler, packet: *Packet38EntityStatus) void {
    self.dispatch("handleEntityStatus", packet);
}

/// java: NetHandler.handleHealth(LPacket8UpdateHealth;)V
pub fn handleHealth(self: NetHandler, packet: *Packet8UpdateHealth) void {
    self.dispatch("handleHealth", packet);
}

/// java: NetHandler.func_9448_a(LPacket9Respawn;)V
pub fn handleRespawn(self: NetHandler, packet: *Packet9Respawn) void {
    self.dispatch("handleRespawn", packet);
}

/// java: NetHandler.func_12245_a(LPacket60Explosion;)V
pub fn handleExplosion(self: NetHandler, packet: *Packet60Explosion) void {
    self.dispatch("handleExplosion", packet);
}

/// java: NetHandler.func_20087_a(LPacket100OpenWindow;)V
pub fn handleOpenWindow(self: NetHandler, packet: *Packet100OpenWindow) void {
    self.dispatch("handleOpenWindow", packet);
}

/// java: NetHandler.func_20092_a(LPacket101CloseWindow;)V
pub fn handleCloseWindow(self: NetHandler, packet: *Packet101CloseWindow) void {
    self.dispatch("handleCloseWindow", packet);
}

/// java: NetHandler.func_20091_a(LPacket102WindowClick;)V
pub fn handleWindowClick(self: NetHandler, packet: *Packet102WindowClick) void {
    self.dispatch("handleWindowClick", packet);
}

/// java: NetHandler.func_20088_a(LPacket103SetSlot;)V
pub fn handleSetSlot(self: NetHandler, packet: *Packet103SetSlot) void {
    self.dispatch("handleSetSlot", packet);
}

/// java: NetHandler.func_20094_a(LPacket104WindowItems;)V
pub fn handleWindowItems(self: NetHandler, packet: *Packet104WindowItems) void {
    self.dispatch("handleWindowItems", packet);
}

/// java: NetHandler.handleSignUpdate(LPacket130UpdateSign;)V
pub fn handleSignUpdate(self: NetHandler, packet: *Packet130UpdateSign) void {
    self.dispatch("handleSignUpdate", packet);
}

/// java: NetHandler.func_20090_a(LPacket105UpdateProgressbar;)V
pub fn handleUpdateProgressbar(self: NetHandler, packet: *Packet105UpdateProgressbar) void {
    self.dispatch("handleUpdateProgressbar", packet);
}

/// java: NetHandler.handlePlayerInventory(LPacket5PlayerInventory;)V
pub fn handlePlayerInventory(self: NetHandler, packet: *Packet5PlayerInventory) void {
    self.dispatch("handlePlayerInventory", packet);
}

/// java: NetHandler.func_20089_a(LPacket106Transaction;)V
pub fn handleTransaction(self: NetHandler, packet: *Packet106Transaction) void {
    self.dispatch("handleTransaction", packet);
}

/// java: NetHandler.func_21146_a(LPacket25EntityPainting;)V
pub fn handlePainting(self: NetHandler, packet: *Packet25EntityPainting) void {
    self.dispatch("handlePainting", packet);
}

/// java: NetHandler.handleNotePlay(LPacket54PlayNoteBlock;)V
pub fn handleNotePlay(self: NetHandler, packet: *Packet54PlayNoteBlock) void {
    self.dispatch("handleNotePlay", packet);
}

/// java: NetHandler.func_27245_a(LPacket200Statistic;)V
pub fn handleStatistic(self: NetHandler, packet: *Packet200Statistic) void {
    self.dispatch("handleStatistic", packet);
}

/// java: NetHandler.func_22186_a(LPacket17Sleep;)V
pub fn handleSleep(self: NetHandler, packet: *Packet17Sleep) void {
    self.dispatch("handleSleep", packet);
}

/// java: NetHandler.func_22185_a(LPacket27Position;)V
pub fn handlePosition(self: NetHandler, packet: *Packet27Position) void {
    self.dispatch("handlePosition", packet);
}

/// java: NetHandler.func_25118_a(LPacket70Bed;)V
pub fn handleBed(self: NetHandler, packet: *Packet70Bed) void {
    self.dispatch("handleBed", packet);
}

/// java: NetHandler.handleWeather(LPacket71Weather;)V
pub fn handleWeather(self: NetHandler, packet: *Packet71Weather) void {
    self.dispatch("handleWeather", packet);
}

/// java: NetHandler.func_28116_a(LPacket131MapData;)V
pub fn handleMapData(self: NetHandler, packet: *Packet131MapData) void {
    self.dispatch("handleMapData", packet);
}

/// java: NetHandler.func_28115_a(LPacket61DoorChange;)V
pub fn handleDoorChange(self: NetHandler, packet: *Packet61DoorChange) void {
    self.dispatch("handleDoorChange", packet);
}
