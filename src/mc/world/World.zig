const java = @import("java");

const Entity = @import("../entity/Entity.zig");
const IBlockAccess = @import("IBlockAccess.zig");

const World = @This();

// TODO(port: World): only what Block reads so far.
multiplayer_world: bool = false, // client name
singleplayer_world: bool = false, // server name
rand: java.Random,
// World implements IBlockAccess in Java; the real port builds this with IBlockAccess.from.
access: IBlockAccess = undefined,

pub fn blockAccess(self: *World) IBlockAccess {
    return self.access;
}

pub fn getBlockId(_: *World, _: i32, _: i32, _: i32) i32 {
    @panic("TODO(port: World)");
}

pub fn entityJoinedWorld(_: *World, _: *Entity) bool {
    @panic("TODO(port: World)");
}
