const ICommandListener = @import("ICommandListener.zig");

const ServerCommand = @This();

command: []const u8,
command_listener: ICommandListener,

/// java: ServerCommand.<init>(Ljava/lang/String;LICommandListener;)V
pub fn init(command: []const u8, command_listener: ICommandListener) ServerCommand {
    return .{ .command = command, .command_listener = command_listener };
}
