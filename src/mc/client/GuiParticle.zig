const std = @import("std");

const java = @import("java");

const Gui = @import("Gui.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;

const GuiParticle = @This();

pub const Base = Gui;

// TODO(port: GL11)
const GL11 = struct {
    fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
};

// Particle is na: b1.7.3 never adds one to the list.
pub const Particle = struct {
    field_25144_c: f64,
    field_25146_a: f64,
    field_25143_d: f64,
    field_25145_b: f64,
    field_25129_r: f64,
    field_25133_n: f64,
    field_25132_o: f64,
    field_25136_k: f64,
    field_25131_p: f64,
    field_25135_l: f64,
    field_25130_q: f64,
    field_25134_m: f64,
    field_25139_h: bool,

    fn func_25127_a(_: *Particle) void {}
    fn func_25125_a(_: *Particle, _: *GuiParticle) void {}
};

base: Gui = .{ .kind = .particle },
field_25090_a: std.ArrayList(*Particle) = .empty,
field_25089_b: *Minecraft,

/// java: GuiParticle.<init>(LMinecraft;)V
pub fn init(mc: *Minecraft) GuiParticle {
    return .{ .field_25089_b = mc };
}

pub fn deinit(self: *GuiParticle, gpa: std.mem.Allocator) void {
    self.field_25090_a.deinit(gpa);
}

/// java: GuiParticle.func_25088_a()V
pub fn func_25088_a(self: *GuiParticle) void {
    var i: usize = 0;
    while (i < self.field_25090_a.items.len) {
        const particle = self.field_25090_a.items[i];
        particle.func_25127_a();
        particle.func_25125_a(self);
        if (particle.field_25139_h) {
            _ = self.field_25090_a.orderedRemove(i);
        } else {
            i += 1;
        }
    }
}

fn lerp(prev: f64, now: f64, partial: f32) f64 {
    return prev + (now - prev) * @as(f64, partial);
}

/// java: GuiParticle.func_25087_a(F)V
pub fn func_25087_a(self: *GuiParticle, partial: f32) void {
    const engine = &self.field_25089_b.render_engine;
    engine.bindTexture(engine.getTexture("/gui/particles.png"));

    var i: usize = 0;
    while (i < self.field_25090_a.items.len) : (i += 1) {
        const p = self.field_25090_a.items[i];
        const x = int.d2i(lerp(p.field_25144_c, p.field_25146_a, partial) - 4.0);
        const y = int.d2i(lerp(p.field_25143_d, p.field_25145_b, partial) - 4.0);
        const a: f32 = @floatCast(lerp(p.field_25129_r, p.field_25133_n, partial));
        const r: f32 = @floatCast(lerp(p.field_25132_o, p.field_25136_k, partial));
        const g: f32 = @floatCast(lerp(p.field_25131_p, p.field_25135_l, partial));
        const b: f32 = @floatCast(lerp(p.field_25130_q, p.field_25134_m, partial));
        GL11.glColor4f(r, g, b, a);
        self.base.drawTexturedModalRect(x, y, 40, 0, 8, 8);
    }
}
