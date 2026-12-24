const Packet10Flying = @import("Packet10Flying.zig");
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

// TODO(port: packet-base): only what NetworkManager and the ported packets call; the handlers do nothing by default.

const NetHandler = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    isServerHandler: *const fn (ptr: *anyopaque) bool,
    handleErrorMessage: *const fn (ptr: *anyopaque, reason: []const u8, args: []const []const u8) void,
    handleFlying: *const fn (ptr: *anyopaque, packet: *Packet10Flying) void = ignore(Packet10Flying),
    handleBlockDig: *const fn (ptr: *anyopaque, packet: *Packet14BlockDig) void = ignore(Packet14BlockDig),
    handlePlace: *const fn (ptr: *anyopaque, packet: *Packet15Place) void = ignore(Packet15Place),
    handleBlockItemSwitch: *const fn (ptr: *anyopaque, packet: *Packet16BlockItemSwitch) void = ignore(Packet16BlockItemSwitch),
    handleSleep: *const fn (ptr: *anyopaque, packet: *Packet17Sleep) void = ignore(Packet17Sleep),
    handleArmAnimation: *const fn (ptr: *anyopaque, packet: *Packet18Animation) void = ignore(Packet18Animation),
    handleEntityAction: *const fn (ptr: *anyopaque, packet: *Packet19EntityAction) void = ignore(Packet19EntityAction),
    handleLogin: *const fn (ptr: *anyopaque, packet: *Packet1Login) void = ignore(Packet1Login),
    handleHandshake: *const fn (ptr: *anyopaque, packet: *Packet2Handshake) void = ignore(Packet2Handshake),
    handleChat: *const fn (ptr: *anyopaque, packet: *Packet3Chat) void = ignore(Packet3Chat),
    handleUpdateTime: *const fn (ptr: *anyopaque, packet: *Packet4UpdateTime) void = ignore(Packet4UpdateTime),
    handlePlayerInventory: *const fn (ptr: *anyopaque, packet: *Packet5PlayerInventory) void = ignore(Packet5PlayerInventory),
    handleSpawnPosition: *const fn (ptr: *anyopaque, packet: *Packet6SpawnPosition) void = ignore(Packet6SpawnPosition),
    handleUseEntity: *const fn (ptr: *anyopaque, packet: *Packet7UseEntity) void = ignore(Packet7UseEntity),
    handleHealth: *const fn (ptr: *anyopaque, packet: *Packet8UpdateHealth) void = ignore(Packet8UpdateHealth),
    handleRespawn: *const fn (ptr: *anyopaque, packet: *Packet9Respawn) void = ignore(Packet9Respawn),
};

fn ignore(comptime T: type) *const fn (*anyopaque, *T) void {
    return &struct {
        fn handle(_: *anyopaque, _: *T) void {}
    }.handle;
}

pub fn isServerHandler(self: NetHandler) bool {
    return self.vtable.isServerHandler(self.ptr);
}

pub fn handleErrorMessage(self: NetHandler, reason: []const u8, args: []const []const u8) void {
    self.vtable.handleErrorMessage(self.ptr, reason, args);
}

pub fn handleFlying(self: NetHandler, packet: *Packet10Flying) void {
    self.vtable.handleFlying(self.ptr, packet);
}

pub fn handleBlockDig(self: NetHandler, packet: *Packet14BlockDig) void {
    self.vtable.handleBlockDig(self.ptr, packet);
}

pub fn handlePlace(self: NetHandler, packet: *Packet15Place) void {
    self.vtable.handlePlace(self.ptr, packet);
}

pub fn handleBlockItemSwitch(self: NetHandler, packet: *Packet16BlockItemSwitch) void {
    self.vtable.handleBlockItemSwitch(self.ptr, packet);
}

pub fn handleSleep(self: NetHandler, packet: *Packet17Sleep) void {
    self.vtable.handleSleep(self.ptr, packet);
}

pub fn handleArmAnimation(self: NetHandler, packet: *Packet18Animation) void {
    self.vtable.handleArmAnimation(self.ptr, packet);
}

pub fn handleEntityAction(self: NetHandler, packet: *Packet19EntityAction) void {
    self.vtable.handleEntityAction(self.ptr, packet);
}

pub fn handleLogin(self: NetHandler, packet: *Packet1Login) void {
    self.vtable.handleLogin(self.ptr, packet);
}

pub fn handleHandshake(self: NetHandler, packet: *Packet2Handshake) void {
    self.vtable.handleHandshake(self.ptr, packet);
}

pub fn handleChat(self: NetHandler, packet: *Packet3Chat) void {
    self.vtable.handleChat(self.ptr, packet);
}

pub fn handleUpdateTime(self: NetHandler, packet: *Packet4UpdateTime) void {
    self.vtable.handleUpdateTime(self.ptr, packet);
}

pub fn handlePlayerInventory(self: NetHandler, packet: *Packet5PlayerInventory) void {
    self.vtable.handlePlayerInventory(self.ptr, packet);
}

pub fn handleSpawnPosition(self: NetHandler, packet: *Packet6SpawnPosition) void {
    self.vtable.handleSpawnPosition(self.ptr, packet);
}

pub fn handleUseEntity(self: NetHandler, packet: *Packet7UseEntity) void {
    self.vtable.handleUseEntity(self.ptr, packet);
}

pub fn handleHealth(self: NetHandler, packet: *Packet8UpdateHealth) void {
    self.vtable.handleHealth(self.ptr, packet);
}

pub fn handleRespawn(self: NetHandler, packet: *Packet9Respawn) void {
    self.vtable.handleRespawn(self.ptr, packet);
}
