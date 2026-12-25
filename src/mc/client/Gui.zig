const int = @import("java").int;

const Gui = @This();

// TODO(port: GL11)
const GL11 = struct {
    const GL_BLEND: i32 = 3042;
    const GL_TEXTURE_2D: i32 = 3553;
    const GL_ALPHA_TEST: i32 = 3008;
    const GL_SRC_ALPHA: i32 = 770;
    const GL_ONE_MINUS_SRC_ALPHA: i32 = 771;
    const GL_FLAT: i32 = 7424;
    const GL_SMOOTH: i32 = 7425;

    fn glEnable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glDisable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glBlendFunc(_: i32, _: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glShadeModel(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
};

// TODO(port: Tessellator)
const Tessellator = struct {
    fn startDrawingQuads() void {
        @panic("TODO(port: Tessellator)");
    }
    fn setColorRGBA_F(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: Tessellator)");
    }
    fn addVertex(_: f64, _: f64, _: f64) void {
        @panic("TODO(port: Tessellator)");
    }
    fn addVertexWithUV(_: f64, _: f64, _: f64, _: f64, _: f64) void {
        @panic("TODO(port: Tessellator)");
    }
    fn draw() void {
        @panic("TODO(port: Tessellator)");
    }
};

// TODO(port: render-3)
pub const FontRenderer = struct {
    // Stands in for the glyph widths until the font is ported.
    measure: ?*const fn ([]const u8) i32 = null,

    pub fn drawStringWithShadow(_: *FontRenderer, _: []const u8, _: i32, _: i32, _: i32) void {
        @panic("TODO(port: render-3)");
    }
    pub fn drawString(_: *FontRenderer, _: []const u8, _: i32, _: i32, _: i32) void {
        @panic("TODO(port: render-3)");
    }
    pub fn func_27278_a(_: *FontRenderer, _: []const u8, _: i32, _: i32, _: i32, _: i32) void {
        @panic("TODO(port: render-3)");
    }
    // The height of the text wrapped to a width.
    pub fn func_27277_a(_: *FontRenderer, _: []const u8, _: i32) i32 {
        @panic("TODO(port: render-3)");
    }
    pub fn getStringWidth(self: *FontRenderer, text: []const u8) i32 {
        if (self.measure) |measure| return measure(text);
        @panic("TODO(port: render-3)");
    }
};

kind: Kind = .plain,
z_level: f32 = 0.0,

pub const Kind = enum {
    plain,
    button,
    particle,
    text_field,
    achievement,
    screen,
    ingame,
    download_terrain,
    error_screen,
    rename_world,
    small_button,
    yes_no,
    achievements,
    conflict_warning,
    connect_failed,
    controls,
    edit_sign,
    options,
    slider,
    video_settings,
    ingame_menu,
    main_menu,
    multiplayer,
    stats,
    texture_packs,
    chat,
    sleep_mp,
    inventory,
    connecting,
    create_world,
    game_over,
    container,
    chest,
    crafting,
    dispenser,
    furnace,
    select_world,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => Gui,
            .button => @import("GuiButton.zig"),
            .particle => @import("GuiParticle.zig"),
            .text_field => @import("GuiTextField.zig"),
            .achievement => @import("GuiAchievement.zig"),
            .screen => @import("GuiScreen.zig"),
            .ingame => @import("GuiIngame.zig"),
            .download_terrain => @import("GuiDownloadTerrain.zig"),
            .error_screen => @import("GuiErrorScreen.zig"),
            .rename_world => @import("GuiRenameWorld.zig"),
            .small_button => @import("GuiSmallButton.zig"),
            .yes_no => @import("GuiYesNo.zig"),
            .achievements => @import("GuiAchievements.zig"),
            .conflict_warning => @import("GuiConflictWarning.zig"),
            .connect_failed => @import("GuiConnectFailed.zig"),
            .controls => @import("GuiControls.zig"),
            .edit_sign => @import("GuiEditSign.zig"),
            .options => @import("GuiOptions.zig"),
            .slider => @import("GuiSlider.zig"),
            .video_settings => @import("GuiVideoSettings.zig"),
            .ingame_menu => @import("GuiIngameMenu.zig"),
            .main_menu => @import("GuiMainMenu.zig"),
            .multiplayer => @import("GuiMultiplayer.zig"),
            .stats => @import("GuiStats.zig"),
            .texture_packs => @import("GuiTexturePacks.zig"),
            .chat => @import("GuiChat.zig"),
            .sleep_mp => @import("GuiSleepMP.zig"),
            .inventory => @import("GuiInventory.zig"),
            .connecting => @import("GuiConnecting.zig"),
            .create_world => @import("GuiCreateWorld.zig"),
            .game_over => @import("GuiGameOver.zig"),
            .container => @import("GuiContainer.zig"),
            .chest => @import("GuiChest.zig"),
            .crafting => @import("GuiCrafting.zig"),
            .dispenser => @import("GuiDispenser.zig"),
            .furnace => @import("GuiFurnace.zig"),
            .select_world => @import("GuiSelectWorld.zig"),
        };
    }
};

/// java: Gui.<init>()V
pub fn init() Gui {
    return .{};
}

/// java: Gui.func_27100_a(IIII)V
pub fn func_27100_a(self: *Gui, x0: i32, x1: i32, y: i32, color: i32) void {
    var var1 = x0;
    var var2 = x1;
    if (var2 < var1) {
        const var5 = var1;
        var1 = var2;
        var2 = var5;
    }

    self.drawRect(var1, y, var2 +% 1, y +% 1, color);
}

/// java: Gui.func_27099_b(IIII)V
pub fn func_27099_b(self: *Gui, x: i32, y0: i32, y1: i32, color: i32) void {
    var var2 = y0;
    var var3 = y1;
    if (var3 < var2) {
        const var5 = var2;
        var2 = var3;
        var3 = var5;
    }

    self.drawRect(x, var2 +% 1, x +% 1, var3, color);
}

fn channel(color: i32, shift: i32) f32 {
    return @as(f32, @floatFromInt(int.ishr(color, shift) & 255)) / 255.0;
}

/// java: Gui.drawRect(IIIII)V
pub fn drawRect(_: *Gui, x0: i32, y0: i32, x1: i32, y1: i32, color: i32) void {
    var var1 = x0;
    var var2 = y0;
    var var3 = x1;
    var var4 = y1;
    if (var1 < var3) {
        const var6 = var1;
        var1 = var3;
        var3 = var6;
    }

    if (var2 < var4) {
        const var6 = var2;
        var2 = var4;
        var4 = var6;
    }

    const var11 = channel(color, 24);
    const var7 = channel(color, 16);
    const var8 = channel(color, 8);
    const var9 = channel(color, 0);
    GL11.glEnable(GL11.GL_BLEND);
    GL11.glDisable(GL11.GL_TEXTURE_2D);
    GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
    GL11.glColor4f(var7, var8, var9, var11);
    Tessellator.startDrawingQuads();
    Tessellator.addVertex(@floatFromInt(var1), @floatFromInt(var4), 0.0);
    Tessellator.addVertex(@floatFromInt(var3), @floatFromInt(var4), 0.0);
    Tessellator.addVertex(@floatFromInt(var3), @floatFromInt(var2), 0.0);
    Tessellator.addVertex(@floatFromInt(var1), @floatFromInt(var2), 0.0);
    Tessellator.draw();
    GL11.glEnable(GL11.GL_TEXTURE_2D);
    GL11.glDisable(GL11.GL_BLEND);
}

/// java: Gui.drawGradientRect(IIIIII)V
pub fn drawGradientRect(_: *Gui, x0: i32, y0: i32, x1: i32, y1: i32, top: i32, bottom: i32) void {
    const var7 = channel(top, 24);
    const var8 = channel(top, 16);
    const var9 = channel(top, 8);
    const var10 = channel(top, 0);
    const var11 = channel(bottom, 24);
    const var12 = channel(bottom, 16);
    const var13 = channel(bottom, 8);
    const var14 = channel(bottom, 0);
    GL11.glDisable(GL11.GL_TEXTURE_2D);
    GL11.glEnable(GL11.GL_BLEND);
    GL11.glDisable(GL11.GL_ALPHA_TEST);
    GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
    GL11.glShadeModel(GL11.GL_SMOOTH);
    Tessellator.startDrawingQuads();
    Tessellator.setColorRGBA_F(var8, var9, var10, var7);
    Tessellator.addVertex(@floatFromInt(x1), @floatFromInt(y0), 0.0);
    Tessellator.addVertex(@floatFromInt(x0), @floatFromInt(y0), 0.0);
    Tessellator.setColorRGBA_F(var12, var13, var14, var11);
    Tessellator.addVertex(@floatFromInt(x0), @floatFromInt(y1), 0.0);
    Tessellator.addVertex(@floatFromInt(x1), @floatFromInt(y1), 0.0);
    Tessellator.draw();
    GL11.glShadeModel(GL11.GL_FLAT);
    GL11.glDisable(GL11.GL_BLEND);
    GL11.glEnable(GL11.GL_ALPHA_TEST);
    GL11.glEnable(GL11.GL_TEXTURE_2D);
}

/// java: Gui.drawCenteredString(LFontRenderer;Ljava/lang/String;III)V
pub fn drawCenteredString(_: *Gui, font: *FontRenderer, text: []const u8, x: i32, y: i32, color: i32) void {
    font.drawStringWithShadow(text, x -% int.idiv(font.getStringWidth(text), 2), y, color);
}

/// java: Gui.drawString(LFontRenderer;Ljava/lang/String;III)V
pub fn drawString(_: *Gui, font: *FontRenderer, text: []const u8, x: i32, y: i32, color: i32) void {
    font.drawStringWithShadow(text, x, y, color);
}

fn texel(v: i32) f64 {
    return @as(f32, @floatFromInt(v)) * @as(f32, 0.00390625);
}

/// java: Gui.drawTexturedModalRect(IIIIII)V
pub fn drawTexturedModalRect(self: *Gui, x: i32, y: i32, u: i32, v: i32, width: i32, height: i32) void {
    Tessellator.startDrawingQuads();
    Tessellator.addVertexWithUV(@floatFromInt(x), @floatFromInt(y +% height), self.z_level, texel(u), texel(v +% height));
    Tessellator.addVertexWithUV(@floatFromInt(x +% width), @floatFromInt(y +% height), self.z_level, texel(u +% width), texel(v +% height));
    Tessellator.addVertexWithUV(@floatFromInt(x +% width), @floatFromInt(y), self.z_level, texel(u +% width), texel(v));
    Tessellator.addVertexWithUV(@floatFromInt(x), @floatFromInt(y), self.z_level, texel(u), texel(v));
    Tessellator.draw();
}
