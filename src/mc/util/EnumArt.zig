const std = @import("std");

/// java: EnumArt.<clinit>()V (the tags in ordinal order, and their rows in `table`)
pub const EnumArt = enum {
    kebab,
    aztec,
    alban,
    aztec2,
    bomb,
    plant,
    wasteland,
    pool,
    courbet,
    sea,
    sunset,
    creebet,
    wanderer,
    graham,
    match,
    bust,
    stage,
    void,
    skull_and_roses,
    fighters,
    pointer,
    pigscene,
    burning_skull,
    skeleton,
    donkey_kong,

    pub const max_art_title_length: i32 = "SkullAndRoses".len;

    pub const Fields = struct {
        title: []const u8,
        size_x: i32,
        size_y: i32,
        offset_x: i32,
        offset_y: i32,
    };

    const table: std.EnumArray(EnumArt, Fields) = .init(.{
        .kebab = init("Kebab", 16, 16, 0, 0),
        .aztec = init("Aztec", 16, 16, 16, 0),
        .alban = init("Alban", 16, 16, 32, 0),
        .aztec2 = init("Aztec2", 16, 16, 48, 0),
        .bomb = init("Bomb", 16, 16, 64, 0),
        .plant = init("Plant", 16, 16, 80, 0),
        .wasteland = init("Wasteland", 16, 16, 96, 0),
        .pool = init("Pool", 32, 16, 0, 32),
        .courbet = init("Courbet", 32, 16, 32, 32),
        .sea = init("Sea", 32, 16, 64, 32),
        .sunset = init("Sunset", 32, 16, 96, 32),
        .creebet = init("Creebet", 32, 16, 128, 32),
        .wanderer = init("Wanderer", 16, 32, 0, 64),
        .graham = init("Graham", 16, 32, 16, 64),
        .match = init("Match", 32, 32, 0, 128),
        .bust = init("Bust", 32, 32, 32, 128),
        .stage = init("Stage", 32, 32, 64, 128),
        .void = init("Void", 32, 32, 96, 128),
        .skull_and_roses = init("SkullAndRoses", 32, 32, 128, 128),
        .fighters = init("Fighters", 64, 32, 0, 96),
        .pointer = init("Pointer", 64, 64, 0, 192),
        .pigscene = init("Pigscene", 64, 64, 64, 192),
        .burning_skull = init("BurningSkull", 64, 64, 128, 192),
        .skeleton = init("Skeleton", 64, 48, 192, 64),
        .donkey_kong = init("DonkeyKong", 64, 48, 192, 112),
    });

    /// java: EnumArt.<init>(Ljava/lang/String;ILjava/lang/String;IIII)V (name and ordinal are the tag's)
    fn init(title: []const u8, size_x: i32, size_y: i32, offset_x: i32, offset_y: i32) Fields {
        return .{ .title = title, .size_x = size_x, .size_y = size_y, .offset_x = offset_x, .offset_y = offset_y };
    }

    pub fn fields(self: EnumArt) Fields {
        return table.get(self);
    }

    /// java: EnumArt.values()[LEnumArt;
    pub fn values() []const EnumArt {
        return std.enums.values(EnumArt);
    }
};
