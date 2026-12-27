const std = @import("std");

const TexturePackBase = @import("TexturePackBase.zig");

const Minecraft = @import("Minecraft.zig");

const TexturePackDefault = @This();

pub const Base = TexturePackBase;
base: TexturePackBase,

texture_pack_name: i32 = -1,
texture_pack_thumbnail: ?TexturePackBase.Thumbnail = null,

/// java: TexturePackDefault.<init>()V
pub fn init() TexturePackDefault {
    var self: TexturePackDefault = .{ .base = .{
        .kind = .default,
        .texture_pack_file_name = "Default",
        .first_description_line = "The default look of Minecraft",
    } };
    // Java catches only IOException; ImageIO.read returns null for an unreadable image.
    if (TexturePackBase.resource("/pack.png")) |bytes| {
        self.texture_pack_thumbnail = TexturePackBase.readThumbnail(bytes);
    }
    return self;
}

/// java: TexturePackDefault.func_6484_b(LMinecraft;)V
pub fn func_6484_b(self: *TexturePackDefault, mc: *Minecraft) void {
    if (self.texture_pack_thumbnail != null) {
        mc.render_engine.deleteTexture(self.texture_pack_name);
    }
}

/// java: TexturePackDefault.bindThumbnailTexture(LMinecraft;)V
pub fn bindThumbnailTexture(self: *TexturePackDefault, mc: *Minecraft) !void {
    if (self.texture_pack_thumbnail != null and self.texture_pack_name < 0) {
        // The jar's own pack.png always decodes.
        const image = self.texture_pack_thumbnail.?.decode(mc.render_engine.gpa) catch |err| std.debug.panic("pack.png: {s}", .{@errorName(err)});
        defer image.deinit(mc.render_engine.gpa);
        self.texture_pack_name = try mc.render_engine.allocateAndSetupTexture(image);
    }
    if (self.texture_pack_thumbnail != null) {
        mc.render_engine.bindTexture(self.texture_pack_name);
    } else {
        TexturePackBase.GL11.glBindTexture(TexturePackBase.GL11.GL_TEXTURE_2D, mc.render_engine.getTexture("/gui/unknown_pack.png"));
    }
}
