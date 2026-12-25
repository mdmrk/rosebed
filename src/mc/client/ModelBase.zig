const EntityLiving = @import("../entity/EntityLiving.zig");

const ModelBase = @This();

pub const Kind = enum {
    plain,
    model_biped,
    model_boat,
    model_chicken,
    model_cow,
    model_creeper,
    model_ghast,
    model_minecart,
    model_pig,
    model_quadruped,
    model_sheep1,
    model_sheep2,
    model_skeleton,
    model_slime,
    model_spider,
    model_squid,
    model_wolf,
    model_zombie,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => ModelBase,
            .model_biped => @import("ModelBiped.zig"),
            .model_boat => @import("ModelBoat.zig"),
            .model_chicken => @import("ModelChicken.zig"),
            .model_cow => @import("ModelCow.zig"),
            .model_creeper => @import("ModelCreeper.zig"),
            .model_ghast => @import("ModelGhast.zig"),
            .model_minecart => @import("ModelMinecart.zig"),
            .model_pig => @import("ModelPig.zig"),
            .model_quadruped => @import("ModelQuadruped.zig"),
            .model_sheep1 => @import("ModelSheep1.zig"),
            .model_sheep2 => @import("ModelSheep2.zig"),
            .model_skeleton => @import("ModelSkeleton.zig"),
            .model_slime => @import("ModelSlime.zig"),
            .model_spider => @import("ModelSpider.zig"),
            .model_squid => @import("ModelSquid.zig"),
            .model_wolf => @import("ModelWolf.zig"),
            .model_zombie => @import("ModelZombie.zig"),
        };
    }
};

kind: Kind,
on_ground: f32 = 0,
is_riding: bool = false,
// Lets a test record what a renderer asks of a model.
hooks: ?*const Hooks = null,

pub const Hooks = struct {
    render: *const fn (*ModelBase, [6]f32) void,
    setLivingAnimations: *const fn (*ModelBase, *EntityLiving, [3]f32) void,
};

/// java: ModelBase.<init>()V
pub fn init(kind: Kind) ModelBase {
    return .{ .kind = kind };
}

/// java: ModelBase.render(FFFFFF)V
pub fn render(self: *ModelBase, a: f32, b: f32, c: f32, d: f32, e: f32, f: f32) void {
    if (self.hooks) |h| h.render(self, .{ a, b, c, d, e, f });
}

/// java: ModelBase.setRotationAngles(FFFFFF)V
pub fn setRotationAngles(_: *ModelBase, _: f32, _: f32, _: f32, _: f32, _: f32, _: f32) void {}

/// java: ModelBase.setLivingAnimations(LEntityLiving;FFF)V
pub fn setLivingAnimations(self: *ModelBase, entity: *EntityLiving, a: f32, b: f32, c: f32) void {
    if (self.hooks) |h| h.setLivingAnimations(self, entity, .{ a, b, c });
}
