const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const cwd = std.Io.Dir.cwd();
    const ir = try cwd.readFileAlloc(init.io, args[1], arena, .unlimited);
    const soft = "\"use-soft-float\"=\"true\"";
    if (std.mem.find(u8, ir, soft) == null) return error.NoSoftFloat;
    const hard = try std.mem.replaceOwned(u8, arena, ir, soft, "\"use-soft-float\"=\"false\"");
    try cwd.writeFile(init.io, .{ .sub_path = args[2], .data = hard });
}
