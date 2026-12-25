const std = @import("std");

const java = @import("java");

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const Entity = @import("../entity/Entity.zig");
const ItemStack = @import("../item/ItemStack.zig");
const StringTranslate = @import("../misc/StringTranslate.zig");
const MathHelper = @import("../util/MathHelper.zig");
const ChatLine = @import("ChatLine.zig");
const Gui = @import("Gui.zig");
const GuiChat = @import("GuiChat.zig");
const Minecraft = @import("Minecraft.zig");
const PlayerController = @import("PlayerController.zig");
const ScaledResolution = @import("ScaledResolution.zig");

const int = java.int;
const oop = java.oop;

const GuiIngame = @This();

pub const Base = Gui;

// TODO(port: GL11)
const GL11 = struct {
    const GL_ZERO: i32 = 0;
    const GL_SRC_ALPHA: i32 = 770;
    const GL_ONE_MINUS_SRC_ALPHA: i32 = 771;
    const GL_ONE_MINUS_SRC_COLOR: i32 = 769;
    const GL_ONE_MINUS_DST_COLOR: i32 = 775;
    const GL_DEPTH_TEST: i32 = 2929;
    const GL_ALPHA_TEST: i32 = 3008;
    const GL_BLEND: i32 = 3042;
    const GL_TEXTURE_2D: i32 = 3553;
    const GL_RESCALE_NORMAL: i32 = 32826;

    fn glEnable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glDisable(_: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glBlendFunc(_: i32, _: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
    fn glBindTexture(_: i32, _: i32) void {
        @panic("TODO(port: GL11)");
    }
    fn glDepthMask(_: bool) void {
        @panic("TODO(port: GL11)");
    }
    fn glPushMatrix() void {
        @panic("TODO(port: GL11)");
    }
    fn glPopMatrix() void {
        @panic("TODO(port: GL11)");
    }
    fn glRotatef(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
    fn glTranslatef(_: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
    fn glScalef(_: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
};

// TODO(port: Tessellator)
const Tessellator = struct {
    fn startDrawingQuads() void {
        @panic("TODO(port: Tessellator)");
    }
    fn addVertexWithUV(_: f64, _: f64, _: f64, _: f64, _: f64) void {
        @panic("TODO(port: Tessellator)");
    }
    fn draw() void {
        @panic("TODO(port: Tessellator)");
    }
};

// TODO(port: render-1)
const RenderHelper = struct {
    fn disableStandardItemLighting() void {
        @panic("TODO(port: render-1)");
    }
    fn enableStandardItemLighting() void {
        @panic("TODO(port: render-1)");
    }
};

// TODO(port: render-items)
const RenderItem = struct {
    fn renderItemIntoGUI(_: *RenderItem, _: *Gui.FontRenderer, _: *Minecraft.RenderEngine, _: *ItemStack, _: i32, _: i32) void {
        @panic("TODO(port: render-items)");
    }
    fn renderItemOverlayIntoGUI(_: *RenderItem, _: *Gui.FontRenderer, _: *Minecraft.RenderEngine, _: *ItemStack, _: i32, _: i32) void {
        @panic("TODO(port: render-items)");
    }
};

// The JVM heap figures of the debug screen; there is no JVM, so the platform fills them in.
pub const Runtime = struct {
    max_memory: i64 = 1,
    total_memory: i64 = 0,
    free_memory: i64 = 0,
};

pub var runtime: Runtime = .{};

/// java: GuiIngame.<clinit>()V
var item_renderer: RenderItem = .{};

base: Gui = .{ .kind = .ingame },
chat_message_list: std.ArrayList(ChatLine) = .empty,
rand: java.Random = undefined,
mc: *Minecraft = undefined,
field_933_a: ?[]const u8 = null,
update_counter: i32 = 0,
record_playing: []u8 = &.{},
record_playing_up_for: i32 = 0,
field_22065_l: bool = false,
damage_gui_partial_time: f32 = 0,
prev_vignette_brightness: f32 = 1.0,

/// java: GuiIngame.<init>(LMinecraft;)V
pub fn init(mc: *Minecraft) GuiIngame {
    return .{ .mc = mc, .rand = .initUnseeded() };
}

pub fn deinit(self: *GuiIngame) void {
    self.clearChatMessages();
    self.chat_message_list.deinit(self.mc.gpa);
    self.mc.gpa.free(self.record_playing);
    self.record_playing = &.{};
}

// java.awt.Color.HSBtoRGB
pub fn hsbToRgb(hue: f32, saturation: f32, brightness: f32) i32 {
    var r: i32 = 0;
    var g: i32 = 0;
    var b: i32 = 0;
    if (saturation == 0) {
        r = int.f2i(brightness * 255.0 + 0.5);
        g = r;
        b = r;
    } else {
        const h: f32 = (hue - @floor(hue)) * 6.0;
        const f: f32 = h - @floor(h);
        const p: f32 = brightness * (1.0 - saturation);
        const q: f32 = brightness * (1.0 - saturation * f);
        const t: f32 = brightness * (1.0 - (saturation * (1.0 - f)));
        const br = int.f2i(brightness * 255.0 + 0.5);
        const pi = int.f2i(p * 255.0 + 0.5);
        const qi = int.f2i(q * 255.0 + 0.5);
        const ti = int.f2i(t * 255.0 + 0.5);
        switch (int.f2i(h)) {
            0 => {
                r = br;
                g = ti;
                b = pi;
            },
            1 => {
                r = qi;
                g = br;
                b = pi;
            },
            2 => {
                r = pi;
                g = br;
                b = ti;
            },
            3 => {
                r = pi;
                g = qi;
                b = br;
            },
            4 => {
                r = ti;
                g = pi;
                b = br;
            },
            5 => {
                r = br;
                g = pi;
                b = qi;
            },
            else => {},
        }
    }
    const alpha: i32 = @bitCast(@as(u32, 0xff000000));
    return alpha | int.ishl(r, 16) | int.ishl(g, 8) | b;
}

/// java: GuiIngame.renderGameOverlay(FZII)V
pub fn renderGameOverlay(self: *GuiIngame, partial: f32, _: bool, _: i32, _: i32) !void {
    const mc = self.mc;
    const res: ScaledResolution = .init(mc.game_settings, mc.display_width, mc.display_height);
    const width = res.getScaledWidth();
    const height = res.getScaledHeight();
    const font = &mc.font_renderer;
    mc.entity_renderer.func_905_b();
    GL11.glEnable(GL11.GL_BLEND);
    if (Minecraft.isFancyGraphicsEnabled()) {
        self.renderVignette(oop.virtual(Entity, "getEntityBrightness", oop.cast(Entity, mc.the_player.?), .{partial}), width, height);
    }

    const helmet = mc.the_player.?.inventory.armorItemInSlot(3);
    if (!mc.game_settings.third_person_view and helmet != null and helmet.?.item_id == Blocks.id.pumpkin) {
        self.renderPumpkinBlur(width, height);
    }

    const portal_time = mc.the_player.?.prev_time_in_portal + (mc.the_player.?.time_in_portal - mc.the_player.?.prev_time_in_portal) * partial;
    if (portal_time > 0.0) {
        self.renderPortalOverlay(portal_time, width, height);
    }

    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, mc.render_engine.getTexture("/gui/gui.png"));
    const inventory = &mc.the_player.?.inventory;
    self.base.z_level = -90.0;
    self.base.drawTexturedModalRect(int.idiv(width, 2) -% 91, height -% 22, 0, 0, 182, 22);
    self.base.drawTexturedModalRect(int.idiv(width, 2) -% 91 -% 1 +% inventory.current_item *% 20, height -% 22 -% 1, 0, 22, 24, 22);
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, mc.render_engine.getTexture("/gui/icons.png"));
    GL11.glEnable(GL11.GL_BLEND);
    GL11.glBlendFunc(GL11.GL_ONE_MINUS_DST_COLOR, GL11.GL_ONE_MINUS_SRC_COLOR);
    self.base.drawTexturedModalRect(int.idiv(width, 2) -% 7, int.idiv(height, 2) -% 7, 0, 0, 16, 16);
    GL11.glDisable(GL11.GL_BLEND);
    const player = mc.the_player.?;
    const entity = oop.cast(Entity, player);
    var flash = int.irem(int.idiv(entity.hearts_life, 3), 2) == 1;
    if (entity.hearts_life < 10) {
        flash = false;
    }

    const health = player.base.health;
    const prev_health = player.base.prev_health;
    self.rand.setSeed(self.update_counter *% 312871);
    if (oop.virtual(PlayerController, "shouldDrawHUD", mc.player_controller.?, .{})) {
        // TODO(port: client-10) EntityPlayerSP.getPlayerArmorValue
        const armor = player.inventory.getTotalArmorValue();

        var i: i32 = 0;
        while (i < 10) : (i += 1) {
            var y = height -% 32;
            if (armor > 0) {
                const x = int.idiv(width, 2) +% 91 -% i * 8 -% 9;
                if (i * 2 + 1 < armor) {
                    self.base.drawTexturedModalRect(x, y, 34, 9, 9, 9);
                }

                if (i * 2 + 1 == armor) {
                    self.base.drawTexturedModalRect(x, y, 25, 9, 9, 9);
                }

                if (i * 2 + 1 > armor) {
                    self.base.drawTexturedModalRect(x, y, 16, 9, 9, 9);
                }
            }

            var blink: i32 = 0;
            if (flash) {
                blink = 1;
            }

            const x = int.idiv(width, 2) -% 91 +% i * 8;
            if (health <= 4) {
                y +%= self.rand.nextIntBound(2);
            }

            self.base.drawTexturedModalRect(x, y, 16 + blink * 9, 0, 9, 9);
            if (flash) {
                if (i * 2 + 1 < prev_health) {
                    self.base.drawTexturedModalRect(x, y, 70, 0, 9, 9);
                }

                if (i * 2 + 1 == prev_health) {
                    self.base.drawTexturedModalRect(x, y, 79, 0, 9, 9);
                }
            }

            if (i * 2 + 1 < health) {
                self.base.drawTexturedModalRect(x, y, 52, 0, 9, 9);
            }

            if (i * 2 + 1 == health) {
                self.base.drawTexturedModalRect(x, y, 61, 0, 9, 9);
            }
        }

        if (oop.virtual(Entity, "isInsideOfMaterial", entity, .{Material.water})) {
            const full = java.int.d2i(java.Math.ceil(@as(f64, @floatFromInt(entity.air -% 2)) * 10.0 / 300.0));
            const popping = java.int.d2i(java.Math.ceil(@as(f64, @floatFromInt(entity.air)) * 10.0 / 300.0)) -% full;

            var bubble: i32 = 0;
            while (bubble < full +% popping) : (bubble +%= 1) {
                if (bubble < full) {
                    self.base.drawTexturedModalRect(int.idiv(width, 2) -% 91 +% bubble *% 8, height -% 32 -% 9, 16, 18, 9, 9);
                } else {
                    self.base.drawTexturedModalRect(int.idiv(width, 2) -% 91 +% bubble *% 8, height -% 32 -% 9, 25, 18, 9, 9);
                }
            }
        }
    }

    GL11.glDisable(GL11.GL_BLEND);
    GL11.glEnable(GL11.GL_RESCALE_NORMAL);
    GL11.glPushMatrix();
    GL11.glRotatef(120.0, 1.0, 0.0, 0.0);
    RenderHelper.enableStandardItemLighting();
    GL11.glPopMatrix();

    var slot: i32 = 0;
    while (slot < 9) : (slot += 1) {
        const x = int.idiv(width, 2) -% 90 +% slot * 20 +% 2;
        const y = height -% 16 -% 3;
        self.renderInventorySlot(slot, x, y, partial);
    }

    RenderHelper.disableStandardItemLighting();
    GL11.glDisable(GL11.GL_RESCALE_NORMAL);
    if (mc.the_player.?.func_22060_M() > 0) {
        GL11.glDisable(GL11.GL_DEPTH_TEST);
        GL11.glDisable(GL11.GL_ALPHA_TEST);
        const sleep = mc.the_player.?.func_22060_M();
        var alpha = @as(f32, @floatFromInt(sleep)) / 100.0;
        if (alpha > 1.0) {
            alpha = 1.0 - @as(f32, @floatFromInt(sleep -% 100)) / 10.0;
        }

        const color = int.ishl(int.f2i(220.0 * alpha), 24) | 1052704;
        self.base.drawRect(0, 0, width, height, color);
        GL11.glEnable(GL11.GL_ALPHA_TEST);
        GL11.glEnable(GL11.GL_DEPTH_TEST);
    }

    if (mc.game_settings.show_debug_info) {
        try self.renderDebugInfo(width);
    }

    if (self.record_playing_up_for > 0) {
        const left = @as(f32, @floatFromInt(self.record_playing_up_for)) - partial;
        var alpha = int.f2i(left * 256.0 / 20.0);
        if (alpha > 255) {
            alpha = 255;
        }

        if (alpha > 0) {
            GL11.glPushMatrix();
            GL11.glTranslatef(@floatFromInt(int.idiv(width, 2)), @floatFromInt(height -% 48), 0.0);
            GL11.glEnable(GL11.GL_BLEND);
            GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
            var color: i32 = 16777215;
            if (self.field_22065_l) {
                color = hsbToRgb(left / 50.0, 0.7, 0.6) & 16777215;
            }

            font.drawString(self.record_playing, int.idiv(-%font.getStringWidth(self.record_playing), 2), -4, color +% int.ishl(alpha, 24));
            GL11.glDisable(GL11.GL_BLEND);
            GL11.glPopMatrix();
        }
    }

    var lines: i32 = 10;
    var chat_open = false;
    // TODO(port: client-10) GuiSleepMP is a GuiChat.
    if (mc.current_screen != null and (oop.instanceOf(GuiChat, mc.current_screen.?) or mc.current_screen.?.screen == .sleep_mp)) {
        lines = 20;
        chat_open = true;
    }

    GL11.glEnable(GL11.GL_BLEND);
    GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
    GL11.glDisable(GL11.GL_ALPHA_TEST);
    GL11.glPushMatrix();
    GL11.glTranslatef(0.0, @floatFromInt(height -% 48), 0.0);

    var line: i32 = 0;
    while (line < self.chat_message_list.items.len and line < lines) : (line += 1) {
        const chat = &self.chat_message_list.items[@intCast(line)];
        if (chat.update_counter < 200 or chat_open) {
            var fade = @as(f64, @floatFromInt(chat.update_counter)) / 200.0;
            fade = 1.0 - fade;
            fade *= 10.0;
            if (fade < 0.0) {
                fade = 0.0;
            }

            if (fade > 1.0) {
                fade = 1.0;
            }

            fade *= fade;
            var alpha = java.int.d2i(255.0 * fade);
            if (chat_open) {
                alpha = 255;
            }

            if (alpha > 0) {
                const x: i32 = 2;
                const y = -line * 9;
                const message = chat.message;
                self.base.drawRect(x, y - 1, x + 320, y + 8, int.ishl(int.idiv(alpha, 2), 24));
                GL11.glEnable(GL11.GL_BLEND);
                font.drawStringWithShadow(message, x, y, 16777215 +% int.ishl(alpha, 24));
            }
        }
    }

    GL11.glPopMatrix();
    GL11.glEnable(GL11.GL_ALPHA_TEST);
    GL11.glDisable(GL11.GL_BLEND);
}

// The showDebugInfo block of renderGameOverlay.
fn renderDebugInfo(self: *GuiIngame, width: i32) !void {
    const mc = self.mc;
    const gpa = mc.gpa;
    const font = &mc.font_renderer;
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    GL11.glPushMatrix();
    if (Minecraft.has_paid_check_time > 0) {
        GL11.glTranslatef(0.0, 32.0, 0.0);
    }

    font.drawStringWithShadow(try std.fmt.allocPrint(arena, "Minecraft Beta 1.7.3 ({s})", .{mc.debug}), 2, 2, 16777215);
    font.drawStringWithShadow(mc.func_6241_m(), 2, 12, 16777215);
    font.drawStringWithShadow(mc.func_6262_n(), 2, 22, 16777215);
    font.drawStringWithShadow(try mc.func_6245_o(arena), 2, 32, 16777215);
    font.drawStringWithShadow(mc.func_21002_o(), 2, 42, 16777215);
    const max = runtime.max_memory;
    const total = runtime.total_memory;
    const free = runtime.free_memory;
    const used = total -% free;
    var text = try std.fmt.allocPrint(arena, "Used memory: {d}% ({d}MB) of {d}MB", .{ int.ldiv(used *% 100, max), int.ldiv(int.ldiv(used, 1024), 1024), int.ldiv(int.ldiv(max, 1024), 1024) });
    self.base.drawString(font, text, width -% font.getStringWidth(text) -% 2, 2, 14737632);
    text = try std.fmt.allocPrint(arena, "Allocated memory: {d}% ({d}MB)", .{ int.ldiv(total *% 100, max), int.ldiv(int.ldiv(total, 1024), 1024) });
    self.base.drawString(font, text, width -% font.getStringWidth(text) -% 2, 12, 14737632);
    const player = oop.cast(Entity, mc.the_player.?);
    self.base.drawString(font, try std.fmt.allocPrint(arena, "x: {s}", .{try java.FloatingDecimal.toString(arena, player.pos_x)}), 2, 64, 14737632);
    self.base.drawString(font, try std.fmt.allocPrint(arena, "y: {s}", .{try java.FloatingDecimal.toString(arena, player.pos_y)}), 2, 72, 14737632);
    self.base.drawString(font, try std.fmt.allocPrint(arena, "z: {s}", .{try java.FloatingDecimal.toString(arena, player.pos_z)}), 2, 80, 14737632);
    const facing = MathHelper.floorDouble(@as(f64, player.rotation_yaw * 4.0 / 360.0) + 0.5) & 3;
    self.base.drawString(font, try std.fmt.allocPrint(arena, "f: {d}", .{facing}), 2, 88, 14737632);
    GL11.glPopMatrix();
}

/// java: GuiIngame.renderPumpkinBlur(II)V
fn renderPumpkinBlur(self: *GuiIngame, width: i32, height: i32) void {
    GL11.glDisable(GL11.GL_DEPTH_TEST);
    GL11.glDepthMask(false);
    GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    GL11.glDisable(GL11.GL_ALPHA_TEST);
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, self.mc.render_engine.getTexture("%blur%/misc/pumpkinblur.png"));
    Tessellator.startDrawingQuads();
    Tessellator.addVertexWithUV(0.0, @floatFromInt(height), -90.0, 0.0, 1.0);
    Tessellator.addVertexWithUV(@floatFromInt(width), @floatFromInt(height), -90.0, 1.0, 1.0);
    Tessellator.addVertexWithUV(@floatFromInt(width), 0.0, -90.0, 1.0, 0.0);
    Tessellator.addVertexWithUV(0.0, 0.0, -90.0, 0.0, 0.0);
    Tessellator.draw();
    GL11.glDepthMask(true);
    GL11.glEnable(GL11.GL_DEPTH_TEST);
    GL11.glEnable(GL11.GL_ALPHA_TEST);
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
}

/// java: GuiIngame.renderVignette(FII)V
fn renderVignette(self: *GuiIngame, brightness: f32, width: i32, height: i32) void {
    var dark = 1.0 - brightness;
    if (dark < 0.0) {
        dark = 0.0;
    }

    if (dark > 1.0) {
        dark = 1.0;
    }

    self.prev_vignette_brightness = @floatCast(@as(f64, self.prev_vignette_brightness) + @as(f64, dark - self.prev_vignette_brightness) * 0.01);
    GL11.glDisable(GL11.GL_DEPTH_TEST);
    GL11.glDepthMask(false);
    GL11.glBlendFunc(GL11.GL_ZERO, GL11.GL_ONE_MINUS_SRC_COLOR);
    GL11.glColor4f(self.prev_vignette_brightness, self.prev_vignette_brightness, self.prev_vignette_brightness, 1.0);
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, self.mc.render_engine.getTexture("%blur%/misc/vignette.png"));
    Tessellator.startDrawingQuads();
    Tessellator.addVertexWithUV(0.0, @floatFromInt(height), -90.0, 0.0, 1.0);
    Tessellator.addVertexWithUV(@floatFromInt(width), @floatFromInt(height), -90.0, 1.0, 1.0);
    Tessellator.addVertexWithUV(@floatFromInt(width), 0.0, -90.0, 1.0, 0.0);
    Tessellator.addVertexWithUV(0.0, 0.0, -90.0, 0.0, 0.0);
    Tessellator.draw();
    GL11.glDepthMask(true);
    GL11.glEnable(GL11.GL_DEPTH_TEST);
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
}

/// java: GuiIngame.renderPortalOverlay(FII)V
fn renderPortalOverlay(self: *GuiIngame, time: f32, width: i32, height: i32) void {
    var alpha = time;
    if (alpha < 1.0) {
        alpha *= alpha;
        alpha *= alpha;
        alpha = alpha * 0.8 + 0.2;
    }

    GL11.glDisable(GL11.GL_ALPHA_TEST);
    GL11.glDisable(GL11.GL_DEPTH_TEST);
    GL11.glDepthMask(false);
    GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
    GL11.glColor4f(1.0, 1.0, 1.0, alpha);
    GL11.glBindTexture(GL11.GL_TEXTURE_2D, self.mc.render_engine.getTexture("/terrain.png"));
    const texture = Block.blocksList[@intCast(Blocks.id.portal)].?.block_index_in_texture;
    const tex_u0 = @as(f32, @floatFromInt(int.irem(texture, 16))) / 16.0;
    const tex_v0 = @as(f32, @floatFromInt(int.idiv(texture, 16))) / 16.0;
    const tex_u1 = @as(f32, @floatFromInt(int.irem(texture, 16) +% 1)) / 16.0;
    const tex_v1 = @as(f32, @floatFromInt(int.idiv(texture, 16) +% 1)) / 16.0;
    Tessellator.startDrawingQuads();
    Tessellator.addVertexWithUV(0.0, @floatFromInt(height), -90.0, tex_u0, tex_v1);
    Tessellator.addVertexWithUV(@floatFromInt(width), @floatFromInt(height), -90.0, tex_u1, tex_v1);
    Tessellator.addVertexWithUV(@floatFromInt(width), 0.0, -90.0, tex_u1, tex_v0);
    Tessellator.addVertexWithUV(0.0, 0.0, -90.0, tex_u0, tex_v0);
    Tessellator.draw();
    GL11.glDepthMask(true);
    GL11.glEnable(GL11.GL_DEPTH_TEST);
    GL11.glEnable(GL11.GL_ALPHA_TEST);
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
}

/// java: GuiIngame.renderInventorySlot(IIIF)V
fn renderInventorySlot(self: *GuiIngame, slot: i32, x: i32, y: i32, partial: f32) void {
    const stack = self.mc.the_player.?.inventory.main_inventory[@intCast(slot)];
    if (stack) |item| {
        const animation = @as(f32, @floatFromInt(item.animations_to_go)) - partial;
        if (animation > 0.0) {
            GL11.glPushMatrix();
            const squash = 1.0 + animation / 5.0;
            GL11.glTranslatef(@floatFromInt(x +% 8), @floatFromInt(y +% 12), 0.0);
            GL11.glScalef(1.0 / squash, (squash + 1.0) / 2.0, 1.0);
            GL11.glTranslatef(@floatFromInt(-%(x +% 8)), @floatFromInt(-%(y +% 12)), 0.0);
        }

        item_renderer.renderItemIntoGUI(&self.mc.font_renderer, &self.mc.render_engine, item, x, y);
        if (animation > 0.0) {
            GL11.glPopMatrix();
        }

        item_renderer.renderItemOverlayIntoGUI(&self.mc.font_renderer, &self.mc.render_engine, item, x, y);
    }
}

/// java: GuiIngame.updateTick()V
pub fn updateTick(self: *GuiIngame) void {
    if (self.record_playing_up_for > 0) {
        self.record_playing_up_for -= 1;
    }

    self.update_counter +%= 1;

    for (self.chat_message_list.items) |*line| {
        line.update_counter +%= 1;
    }
}

/// java: GuiIngame.clearChatMessages()V
pub fn clearChatMessages(self: *GuiIngame) void {
    for (self.chat_message_list.items) |line| self.mc.gpa.free(line.message);
    self.chat_message_list.clearRetainingCapacity();
}

// The end of the character starting at i. A surrogate pair is never split by Java either: its
// halves have no width.
fn charEnd(text: []const u8, i: usize) usize {
    var end = i + 1;
    while (end < text.len and (text[end] & 0xc0) == 0x80) end += 1;
    return end;
}

/// java: GuiIngame.addChatMessage(Ljava/lang/String;)V
pub fn addChatMessage(self: *GuiIngame, message: []const u8) void {
    var text = message;
    const font = &self.mc.font_renderer;
    while (font.getStringWidth(text) > 320) {
        var split = charEnd(text, 0);
        while (split < text.len and font.getStringWidth(text[0..charEnd(text, split)]) <= 320) {
            split = charEnd(text, split);
        }

        self.addChatMessage(text[0..split]);
        text = text[split..];
    }

    const gpa = self.mc.gpa;
    const owned = gpa.dupe(u8, text) catch @panic("OutOfMemoryError");
    self.chat_message_list.insert(gpa, 0, .init(owned)) catch @panic("OutOfMemoryError");

    while (self.chat_message_list.items.len > 50) {
        gpa.free(self.chat_message_list.pop().?.message);
    }
}

/// java: GuiIngame.setRecordPlayingMessage(Ljava/lang/String;)V
pub fn setRecordPlayingMessage(self: *GuiIngame, name: []const u8) void {
    const gpa = self.mc.gpa;
    const text = std.mem.concat(gpa, u8, &.{ "Now playing: ", name }) catch @panic("OutOfMemoryError");
    gpa.free(self.record_playing);
    self.record_playing = text;
    self.record_playing_up_for = 60;
    self.field_22065_l = true;
}

/// java: GuiIngame.addChatMessageTranslate(Ljava/lang/String;)V
pub fn addChatMessageTranslate(self: *GuiIngame, key: []const u8) void {
    const translate = StringTranslate.getInstance();
    const text = translate.translateKey(key);
    self.addChatMessage(text);
}
