const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");

const Session = @This();

pub var registeredBlocksList: [28]*Block = undefined;

username: []const u8,
session_id: []const u8 = "",
mp_pass_parameter: ?[]const u8 = null,

/// java: Session.<init>(Ljava/lang/String;Ljava/lang/String;)V
pub fn init(username: []const u8, session_id: []const u8) Session {
    return .{ .username = username, .session_id = session_id };
}

// Needs Blocks.clinit first.
/// java: Session.<clinit>()V
pub fn clinit() void {
    const ids = [_]i32{
        Blocks.id.stone,       Blocks.id.cobblestone, Blocks.id.brick,            Blocks.id.dirt,
        Blocks.id.planks,      Blocks.id.wood,        Blocks.id.leaves,           Blocks.id.torchWood,
        Blocks.id.stairSingle, Blocks.id.glass,       Blocks.id.cobblestoneMossy, Blocks.id.sapling,
        Blocks.id.plantYellow, Blocks.id.plantRed,    Blocks.id.mushroomBrown,    Blocks.id.mushroomRed,
        Blocks.id.sand,        Blocks.id.gravel,      Blocks.id.sponge,           Blocks.id.cloth,
        Blocks.id.oreCoal,     Blocks.id.oreIron,     Blocks.id.oreGold,          Blocks.id.blockSteel,
        Blocks.id.blockGold,   Blocks.id.bookShelf,   Blocks.id.tnt,              Blocks.id.obsidian,
    };
    for (ids, &registeredBlocksList) |block_id, *slot| slot.* = Block.blocksList[@intCast(block_id)].?;
}
