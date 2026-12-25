const EntityLiving = @import("../entity/EntityLiving.zig");

const ModelBase = @This();

pub const Kind = enum {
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

/// java: ModelBase.<init>()V
pub fn init(kind: Kind) ModelBase {
    return .{ .kind = kind };
}

/// java: ModelBase.render(FFFFFF)V
pub fn render(_: *ModelBase, _: f32, _: f32, _: f32, _: f32, _: f32, _: f32) void {}

/// java: ModelBase.setRotationAngles(FFFFFF)V
pub fn setRotationAngles(_: *ModelBase, _: f32, _: f32, _: f32, _: f32, _: f32, _: f32) void {}

/// java: ModelBase.setLivingAnimations(LEntityLiving;FFF)V
pub fn setLivingAnimations(_: *ModelBase, _: *EntityLiving, _: f32, _: f32, _: f32) void {}
