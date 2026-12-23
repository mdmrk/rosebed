const EntityPlayer = @import("../entity/EntityPlayer.zig");

const IPlayerFileData = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    writePlayerData: *const fn (*anyopaque, *EntityPlayer) anyerror!void,
    readPlayerData: *const fn (*anyopaque, *EntityPlayer) anyerror!void,
};

pub fn from(comptime T: type, impl: *T) IPlayerFileData {
    const gen = struct {
        fn write(p: *anyopaque, player: *EntityPlayer) anyerror!void {
            return T.writePlayerData(@ptrCast(@alignCast(p)), player);
        }
        fn read(p: *anyopaque, player: *EntityPlayer) anyerror!void {
            return T.readPlayerData(@ptrCast(@alignCast(p)), player);
        }
        const vtable: VTable = .{ .writePlayerData = write, .readPlayerData = read };
    };
    return .{ .ptr = impl, .vtable = &gen.vtable };
}

/// java: IPlayerFileData.writePlayerData(LEntityPlayer;)V
pub fn writePlayerData(self: IPlayerFileData, player: *EntityPlayer) anyerror!void {
    return self.vtable.writePlayerData(self.ptr, player);
}

/// java: IPlayerFileData.readPlayerData(LEntityPlayer;)V
pub fn readPlayerData(self: IPlayerFileData, player: *EntityPlayer) anyerror!void {
    return self.vtable.readPlayerData(self.ptr, player);
}
