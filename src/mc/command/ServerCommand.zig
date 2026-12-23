const std = @import("std");

const ICommandListener = @import("../util/ICommandListener.zig");

const ServerCommand = @This();

command: []const u8,
commandListener: ICommandListener,
gpa: std.mem.Allocator = std.heap.page_allocator,

/// java: ServerCommand.<init>(Ljava/lang/String;LICommandListener;)V
pub fn init(gpa: std.mem.Allocator, command: []const u8, commandListener: ICommandListener) !*ServerCommand {
    const self = try gpa.create(ServerCommand);
    self.* = .{
        .command = try gpa.dupe(u8, command),
        .commandListener = commandListener,
        .gpa = gpa,
    };
    return self;
}

pub fn deinit(self: *ServerCommand) void {
    self.gpa.free(self.command);
    self.gpa.destroy(self);
}
