const StatBase = @import("StatBase.zig");

// TODO(port: stats): filled by StatList.<clinit>.
pub var mineBlockStatArray: [256]?*StatBase = @splat(null);
