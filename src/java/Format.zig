const std = @import("std");

pub const Arg = union(enum) {
    string: []const u8,
    int: i32,
};

pub const Error = std.mem.Allocator.Error || error{ UnknownFormatConversion, MissingFormatArgument, IllegalFormatConversion };

/// java.lang.String.format for `%s`, `%d`, `%%`, `%n` and explicit indices (`%2$s`).
/// Flags, width and precision are not supported (b1.7.3 language files do not use them).
pub fn format(gpa: std.mem.Allocator, fmt: []const u8, args: []const Arg) Error![]u8 {
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(gpa);
    var next: usize = 0;
    var i: usize = 0;
    while (i < fmt.len) {
        if (fmt[i] != '%') {
            try out.append(gpa, fmt[i]);
            i += 1;
            continue;
        }
        i += 1;
        var j = i;
        while (j < fmt.len and std.ascii.isDigit(fmt[j])) j += 1;
        var index: ?usize = null;
        if (j > i and j < fmt.len and fmt[j] == '$') {
            index = (std.fmt.parseInt(usize, fmt[i..j], 10) catch return error.UnknownFormatConversion) - 1;
            i = j + 1;
        }
        if (i >= fmt.len) return error.UnknownFormatConversion;
        const conv = fmt[i];
        i += 1;
        switch (conv) {
            '%' => try out.append(gpa, '%'),
            'n' => try out.append(gpa, '\n'),
            's', 'd' => {
                const at = index orelse blk: {
                    next += 1;
                    break :blk next - 1;
                };
                if (at >= args.len) return error.MissingFormatArgument;
                switch (args[at]) {
                    .string => |s| {
                        if (conv == 'd') return error.IllegalFormatConversion;
                        try out.appendSlice(gpa, s);
                    },
                    .int => |v| try out.print(gpa, "{d}", .{v}),
                }
            },
            else => return error.UnknownFormatConversion,
        }
    }
    return out.toOwnedSlice(gpa);
}
