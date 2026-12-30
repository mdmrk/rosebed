const std = @import("std");

const java = @import("java");

const BlockBed = @import("../block/BlockBed.zig");
const Block = @import("../block/Block.zig");
const BlockFire = @import("../block/BlockFire.zig");
const BlockFluid = @import("../block/BlockFluid.zig");
const BlockPistonBase = @import("../block/BlockPistonBase.zig");
const BlockPistonExtension = @import("../block/BlockPistonExtension.zig");
const BlockRail = @import("../block/BlockRail.zig");
const BlockRedstoneRepeater = @import("../block/BlockRedstoneRepeater.zig");
const BlockRedstoneWire = @import("../block/BlockRedstoneWire.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Vec3D = @import("../util/Vec3D.zig");
const Chunk = @import("../world/Chunk.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Minecraft = @import("Minecraft.zig");
const ModelBed = @import("ModelBed.zig");
const Tessellator = @import("Tessellator.zig");

const oop = java.oop;
const int = java.int;

const RenderBlocks = @This();

const GL11 = Tessellator.GL11;

/// java: RenderBlocks.<clinit>()V
pub var fancy_grass: bool = true;

block_access: ?IBlockAccess = null,
override_block_texture: i32 = -1,
flip_texture: bool = false,
render_all_faces: bool = false,
field_31088_b: bool = true,
field_31087_g: i32 = 0,
field_31086_h: i32 = 0,
field_31085_i: i32 = 0,
field_31084_j: i32 = 0,
field_31083_k: i32 = 0,
field_31082_l: i32 = 0,
enable_ao: bool = false,
light_value_own: f32 = 0,
ao_light_value_x_neg: f32 = 0,
ao_light_value_y_neg: f32 = 0,
ao_light_value_z_neg: f32 = 0,
ao_light_value_x_pos: f32 = 0,
ao_light_value_y_pos: f32 = 0,
ao_light_value_z_pos: f32 = 0,
field_22377_m: f32 = 0,
field_22376_n: f32 = 0,
field_22375_o: f32 = 0,
field_22374_p: f32 = 0,
field_22373_q: f32 = 0,
field_22372_r: f32 = 0,
field_22371_s: f32 = 0,
field_22370_t: f32 = 0,
field_22369_u: f32 = 0,
field_22368_v: f32 = 0,
field_22367_w: f32 = 0,
field_22366_x: f32 = 0,
field_22365_y: f32 = 0,
field_22364_z: f32 = 0,
field_22362_a: f32 = 0,
field_22360_b: f32 = 0,
field_22358_c: f32 = 0,
field_22356_d: f32 = 0,
field_22354_e: f32 = 0,
field_22353_f: f32 = 0,
field_22352_g: i32 = 1,
color_red_top_left: f32 = 0,
color_red_bottom_left: f32 = 0,
color_red_bottom_right: f32 = 0,
color_red_top_right: f32 = 0,
color_green_top_left: f32 = 0,
color_green_bottom_left: f32 = 0,
color_green_bottom_right: f32 = 0,
color_green_top_right: f32 = 0,
color_blue_top_left: f32 = 0,
color_blue_bottom_left: f32 = 0,
color_blue_bottom_right: f32 = 0,
color_blue_top_right: f32 = 0,
field_22339_t: bool = false,
field_22338_u: bool = false,
field_22337_v: bool = false,
field_22336_w: bool = false,
field_22335_x: bool = false,
field_22334_y: bool = false,
field_22333_z: bool = false,
field_22363_aa: bool = false,
field_22361_ab: bool = false,
field_22359_ac: bool = false,
field_22357_ad: bool = false,
field_22355_ae: bool = false,

/// java: RenderBlocks.<init>(LIBlockAccess;)V
pub fn init(block_access: IBlockAccess) RenderBlocks {
    return .{ .block_access = block_access };
}

/// java: RenderBlocks.<init>()V
pub fn initEmpty() RenderBlocks {
    return .{};
}

inline fn d(v: i32) f64 {
    return @floatFromInt(v);
}

inline fn f(v: i32) f32 {
    return @floatFromInt(v);
}

inline fn dd(v: f32) f64 {
    return v;
}

inline fn access(self: *const RenderBlocks) IBlockAccess {
    return self.block_access.?;
}

inline fn blockById(block_id: i32) *Block {
    return Block.blocksList[@intCast(block_id)].?;
}

inline fn isBlock(block: *Block, block_id: i32) bool {
    return @as(?*Block, block) == Block.blocksList[@intCast(block_id)];
}

inline fn brightness(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) f32 {
    return oop.virtual(Block, "getBlockBrightness", b, .{ self.access(), x, y, z });
}

inline fn sideVisible(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32, face: i32) bool {
    return oop.virtual(Block, "shouldSideBeRendered", b, .{ self.access(), x, y, z, face });
}

inline fn texture(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32, face: i32) i32 {
    return oop.virtual(Block, "getBlockTexture", b, .{ self.access(), x, y, z, face });
}

fn textureFromSide(b: *Block, face: i32) i32 {
    return oop.virtual(Block, "getBlockTextureFromSide", b, .{face});
}

fn textureFromSideAndMetadata(b: *Block, face: i32, meta: i32) i32 {
    return oop.virtual(Block, "getBlockTextureFromSideAndMetadata", b, .{ face, meta });
}

inline fn metadata(self: *RenderBlocks, x: i32, y: i32, z: i32) i32 {
    return self.access().getBlockMetadata(x, y, z);
}

inline fn normalCube(self: *RenderBlocks, x: i32, y: i32, z: i32) bool {
    return self.access().isBlockNormalCube(x, y, z);
}

inline fn blockId(self: *RenderBlocks, x: i32, y: i32, z: i32) i32 {
    return self.access().getBlockId(x, y, z);
}

/// java: RenderBlocks.renderBlockUsingTexture(LBlock;IIII)V
pub fn renderBlockUsingTexture(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32, tex: i32) void {
    self.override_block_texture = tex;
    _ = self.renderBlockByRenderType(b, x, y, z);
    self.override_block_texture = -1;
}

/// java: RenderBlocks.func_31075_a(LBlock;III)V
pub fn func_31075_a(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) void {
    self.render_all_faces = true;
    _ = self.renderBlockByRenderType(b, x, y, z);
    self.render_all_faces = false;
}

/// java: RenderBlocks.renderBlockByRenderType(LBlock;III)Z
pub fn renderBlockByRenderType(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) bool {
    const render_type = oop.virtual(Block, "getRenderType", b, .{});
    oop.virtual(Block, "setBlockBoundsBasedOnState", b, .{ self.access(), x, y, z });
    return switch (render_type) {
        0 => self.renderStandardBlock(b, x, y, z),
        4 => self.renderBlockFluids(b, x, y, z),
        13 => self.renderBlockCactus(b, x, y, z),
        1 => self.renderBlockReed(b, x, y, z),
        6 => self.renderBlockCrops(b, x, y, z),
        2 => self.renderBlockTorch(b, x, y, z),
        3 => self.renderBlockFire(b, x, y, z),
        5 => self.renderBlockRedstoneWire(b, x, y, z),
        8 => self.renderBlockLadder(b, x, y, z),
        7 => self.renderBlockDoor(b, x, y, z),
        9 => self.renderBlockMinecartTrack(oop.cast(BlockRail, b), x, y, z),
        10 => self.renderBlockStairs(b, x, y, z),
        11 => self.renderBlockFence(b, x, y, z),
        12 => self.renderBlockLever(b, x, y, z),
        14 => self.renderBlockBed(b, x, y, z),
        15 => self.renderBlockRepeater(b, x, y, z),
        16 => self.func_31074_b(b, x, y, z, false),
        17 => self.func_31080_c(b, x, y, z, true),
        else => false,
    };
}

/// java: RenderBlocks.renderBlockBed(LBlock;III)Z
fn renderBlockBed(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) bool {
    const t = &Tessellator.instance;
    const meta = self.metadata(x, y, z);
    const direction = BlockBed.getDirectionFromMetadata(meta);
    const is_foot = BlockBed.isBlockFootOfBed(meta);
    const c_bottom: f32 = 0.5;
    const c_top: f32 = 1.0;
    const c_z: f32 = 0.8;
    const c_x: f32 = 0.6;
    const own = self.brightness(b, x, y, z);
    t.setColorOpaque_F(c_bottom * own, c_bottom * own, c_bottom * own);
    var tex = self.texture(b, x, y, z, 0);
    var u = int.ishl(tex & 15, 4);
    var v = tex & 240;
    const bul = dd(f(u) / 256.0);
    const bur = (d(u +% 16) - 0.01) / 256.0;
    const bv0 = dd(f(v) / 256.0);
    const bv1 = (d(v +% 16) - 0.01) / 256.0;
    const bx0 = d(x) + b.min_x;
    const bx1 = d(x) + b.max_x;
    const by = d(y) + b.min_y + 0.1875;
    const bz0 = d(z) + b.min_z;
    const bz1 = d(z) + b.max_z;
    t.addVertexWithUV(bx0, by, bz1, bul, bv1);
    t.addVertexWithUV(bx0, by, bz0, bul, bv0);
    t.addVertexWithUV(bx1, by, bz0, bur, bv0);
    t.addVertexWithUV(bx1, by, bz1, bur, bv1);
    const above = self.brightness(b, x, y +% 1, z);
    t.setColorOpaque_F(c_top * above, c_top * above, c_top * above);
    u = self.texture(b, x, y, z, 1);
    v = int.ishl(u & 15, 4);
    const tv = u & 240;
    const tul = dd(f(v) / 256.0);
    const tur = (d(v +% 16) - 0.01) / 256.0;
    const tv0 = dd(f(tv) / 256.0);
    const tv1 = (d(tv +% 16) - 0.01) / 256.0;
    var var38 = tul;
    var var40 = tur;
    var var42 = tv0;
    var var44 = tv0;
    var var46 = tul;
    var var48 = tur;
    var var50 = tv1;
    var var52 = tv1;
    switch (direction) {
        0 => {
            var40 = tul;
            var42 = tv1;
            var46 = tur;
            var52 = tv0;
        },
        2 => {
            var38 = tur;
            var44 = tv1;
            var48 = tul;
            var50 = tv0;
        },
        3 => {
            var38 = tur;
            var44 = tv1;
            var48 = tul;
            var50 = tv0;
            var40 = tul;
            var42 = tv1;
            var46 = tur;
            var52 = tv0;
        },
        else => {},
    }

    const x0 = d(x) + b.min_x;
    const x1 = d(x) + b.max_x;
    const y1 = d(y) + b.max_y;
    const z0 = d(z) + b.min_z;
    const z1 = d(z) + b.max_z;
    t.addVertexWithUV(x1, y1, z1, var46, var50);
    t.addVertexWithUV(x1, y1, z0, var38, var42);
    t.addVertexWithUV(x0, y1, z0, var40, var44);
    t.addVertexWithUV(x0, y1, z1, var48, var52);
    tex = ModelBed.field_22280_a[@intCast(direction)];
    if (is_foot) {
        tex = ModelBed.field_22280_a[@intCast(ModelBed.field_22279_b[@intCast(direction)])];
    }

    var flipped: i32 = 4;
    switch (direction) {
        0 => flipped = 5,
        1 => flipped = 3,
        3 => flipped = 2,
        else => {},
    }

    var light: f32 = undefined;
    if (tex != 2 and (self.render_all_faces or self.sideVisible(b, x, y, z -% 1, 2))) {
        light = self.brightness(b, x, y, z -% 1);
        if (b.min_z > 0.0) light = own;
        t.setColorOpaque_F(c_z * light, c_z * light, c_z * light);
        self.flip_texture = flipped == 2;
        self.renderEastFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 2));
    }

    if (tex != 3 and (self.render_all_faces or self.sideVisible(b, x, y, z +% 1, 3))) {
        light = self.brightness(b, x, y, z +% 1);
        if (b.max_z < 1.0) light = own;
        t.setColorOpaque_F(c_z * light, c_z * light, c_z * light);
        self.flip_texture = flipped == 3;
        self.renderWestFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 3));
    }

    if (tex != 4 and (self.render_all_faces or self.sideVisible(b, x -% 1, y, z, 4))) {
        light = self.brightness(b, x -% 1, y, z);
        if (b.min_x > 0.0) light = own;
        t.setColorOpaque_F(c_x * light, c_x * light, c_x * light);
        self.flip_texture = flipped == 4;
        self.renderNorthFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 4));
    }

    if (tex != 5 and (self.render_all_faces or self.sideVisible(b, x +% 1, y, z, 5))) {
        light = self.brightness(b, x +% 1, y, z);
        if (b.max_x < 1.0) light = own;
        t.setColorOpaque_F(c_x * light, c_x * light, c_x * light);
        self.flip_texture = flipped == 5;
        self.renderSouthFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 5));
    }

    self.flip_texture = false;
    return true;
}

/// java: RenderBlocks.renderBlockTorch(LBlock;III)Z
pub fn renderBlockTorch(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) bool {
    const meta = self.metadata(x, y, z);
    const t = &Tessellator.instance;
    var light = self.brightness(b, x, y, z);
    if (Block.lightValue[@intCast(b.block_id)] > 0) light = 1.0;

    t.setColorOpaque_F(light, light, light);
    const lean = dd(@as(f32, 0.4));
    const offset = 0.5 - lean;
    const lift = dd(@as(f32, 0.2));
    switch (meta) {
        1 => self.renderTorchAtAngle(b, d(x) - offset, d(y) + lift, d(z), -lean, 0.0),
        2 => self.renderTorchAtAngle(b, d(x) + offset, d(y) + lift, d(z), lean, 0.0),
        3 => self.renderTorchAtAngle(b, d(x), d(y) + lift, d(z) - offset, 0.0, -lean),
        4 => self.renderTorchAtAngle(b, d(x), d(y) + lift, d(z) + offset, 0.0, lean),
        else => self.renderTorchAtAngle(b, d(x), d(y), d(z), 0.0, 0.0),
    }

    return true;
}

/// java: RenderBlocks.renderBlockRepeater(LBlock;III)Z
fn renderBlockRepeater(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) bool {
    const meta = self.metadata(x, y, z);
    const direction = meta & 3;
    const delay: usize = @intCast(int.ishr(meta & 12, 2));
    _ = self.renderStandardBlock(b, x, y, z);
    const t = &Tessellator.instance;
    var light = self.brightness(b, x, y, z);
    if (Block.lightValue[@intCast(b.block_id)] > 0) light = (light + 1.0) * 0.5;

    t.setColorOpaque_F(light, light, light);
    const lower: f64 = -0.1875;
    var ax: f64 = 0.0;
    var az: f64 = 0.0;
    var bx: f64 = 0.0;
    var bz: f64 = 0.0;
    switch (direction) {
        0 => {
            bz = -0.3125;
            az = BlockRedstoneRepeater.torch_offsets[delay];
        },
        1 => {
            bx = 0.3125;
            ax = -BlockRedstoneRepeater.torch_offsets[delay];
        },
        2 => {
            bz = 0.3125;
            az = -BlockRedstoneRepeater.torch_offsets[delay];
        },
        3 => {
            bx = -0.3125;
            ax = BlockRedstoneRepeater.torch_offsets[delay];
        },
        else => {},
    }

    self.renderTorchAtAngle(b, d(x) + ax, d(y) + lower, d(z) + az, 0.0, 0.0);
    self.renderTorchAtAngle(b, d(x) + bx, d(y) + lower, d(z) + bz, 0.0, 0.0);
    const tex = textureFromSide(b, 1);
    const u = int.ishl(tex & 15, 4);
    const v = tex & 240;
    const ul = dd(f(u) / 256.0);
    const ur = dd((f(u) + 15.99) / 256.0);
    const v0 = dd(f(v) / 256.0);
    const v1 = dd((f(v) + 15.99) / 256.0);
    const height: f32 = 2.0 / 16.0;
    var var32 = f(x +% 1);
    var var33 = f(x +% 1);
    var var34 = f(x +% 0);
    var var35 = f(x +% 0);
    var var36 = f(z +% 0);
    var var37 = f(z +% 1);
    var var38 = f(z +% 1);
    var var39 = f(z +% 0);
    const var40 = f(y) + height;
    switch (direction) {
        2 => {
            var33 = f(x +% 0);
            var32 = var33;
            var35 = f(x +% 1);
            var34 = var35;
            var39 = f(z +% 1);
            var36 = var39;
            var38 = f(z +% 0);
            var37 = var38;
        },
        3 => {
            var35 = f(x +% 0);
            var32 = var35;
            var34 = f(x +% 1);
            var33 = var34;
            var37 = f(z +% 0);
            var36 = var37;
            var39 = f(z +% 1);
            var38 = var39;
        },
        1 => {
            var35 = f(x +% 1);
            var32 = var35;
            var34 = f(x +% 0);
            var33 = var34;
            var37 = f(z +% 1);
            var36 = var37;
            var39 = f(z +% 0);
            var38 = var39;
        },
        else => {},
    }

    t.addVertexWithUV(var35, var40, var39, ul, v0);
    t.addVertexWithUV(var34, var40, var38, ul, v1);
    t.addVertexWithUV(var33, var40, var37, ur, v1);
    t.addVertexWithUV(var32, var40, var36, ur, v0);
    return true;
}

/// java: RenderBlocks.func_31078_d(LBlock;III)V
pub fn func_31078_d(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) void {
    self.render_all_faces = true;
    _ = self.func_31074_b(b, x, y, z, true);
    self.render_all_faces = false;
}

fn setRotations(self: *RenderBlocks, direction: i32) void {
    switch (direction) {
        0 => {
            self.field_31087_g = 3;
            self.field_31086_h = 3;
            self.field_31085_i = 3;
            self.field_31084_j = 3;
        },
        2 => {
            self.field_31085_i = 1;
            self.field_31084_j = 2;
        },
        3 => {
            self.field_31085_i = 2;
            self.field_31084_j = 1;
            self.field_31083_k = 3;
            self.field_31082_l = 3;
        },
        4 => {
            self.field_31087_g = 1;
            self.field_31086_h = 2;
            self.field_31083_k = 2;
            self.field_31082_l = 1;
        },
        5 => {
            self.field_31087_g = 2;
            self.field_31086_h = 1;
            self.field_31083_k = 1;
            self.field_31082_l = 2;
        },
        else => {},
    }
}

fn clearRotations(self: *RenderBlocks) void {
    self.field_31087_g = 0;
    self.field_31086_h = 0;
    self.field_31085_i = 0;
    self.field_31084_j = 0;
    self.field_31083_k = 0;
    self.field_31082_l = 0;
}

/// java: RenderBlocks.func_31074_b(LBlock;IIIZ)Z
fn func_31074_b(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32, forced: bool) bool {
    const meta = self.metadata(x, y, z);
    const extended = forced or (meta & 8) != 0;
    const direction = BlockPistonBase.func_31044_d(meta);
    if (extended) {
        self.setRotations(direction);
        switch (direction) {
            0 => b.setBlockBounds(0.0, 0.25, 0.0, 1.0, 1.0, 1.0),
            1 => b.setBlockBounds(0.0, 0.0, 0.0, 1.0, 12.0 / 16.0, 1.0),
            2 => b.setBlockBounds(0.0, 0.0, 0.25, 1.0, 1.0, 1.0),
            3 => b.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 12.0 / 16.0),
            4 => b.setBlockBounds(0.25, 0.0, 0.0, 1.0, 1.0, 1.0),
            5 => b.setBlockBounds(0.0, 0.0, 0.0, 12.0 / 16.0, 1.0, 1.0),
            else => {},
        }

        _ = self.renderStandardBlock(b, x, y, z);
        self.clearRotations();
        b.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 1.0);
    } else {
        self.setRotations(direction);
        _ = self.renderStandardBlock(b, x, y, z);
        self.clearRotations();
    }

    return true;
}

const Rod = struct { ul: f64, v0: f64, ur: f64, v1: f64 };

fn rodTexture(self: *const RenderBlocks, length: f64) Rod {
    var tex: i32 = 108;
    if (self.override_block_texture >= 0) tex = self.override_block_texture;

    const u = int.ishl(tex & 15, 4);
    const v = tex & 240;
    return .{
        .ul = dd(f(u +% 0) / 256.0),
        .v0 = dd(f(v +% 0) / 256.0),
        .ur = (d(u) + length - 0.01) / 256.0,
        .v1 = (dd(f(v) + 4.0) - 0.01) / 256.0,
    };
}

/// java: RenderBlocks.func_31076_a(DDDDDDFD)V
fn func_31076_a(self: *RenderBlocks, x0: f64, x1: f64, y0: f64, y1: f64, z0: f64, z1: f64, light: f32, length: f64) void {
    const uv = self.rodTexture(length);
    const t = &Tessellator.instance;
    t.setColorOpaque_F(light, light, light);
    t.addVertexWithUV(x0, y1, z0, uv.ur, uv.v0);
    t.addVertexWithUV(x0, y0, z0, uv.ul, uv.v0);
    t.addVertexWithUV(x1, y0, z1, uv.ul, uv.v1);
    t.addVertexWithUV(x1, y1, z1, uv.ur, uv.v1);
}

/// java: RenderBlocks.func_31081_b(DDDDDDFD)V
fn func_31081_b(self: *RenderBlocks, x0: f64, x1: f64, y0: f64, y1: f64, z0: f64, z1: f64, light: f32, length: f64) void {
    const uv = self.rodTexture(length);
    const t = &Tessellator.instance;
    t.setColorOpaque_F(light, light, light);
    t.addVertexWithUV(x0, y0, z1, uv.ur, uv.v0);
    t.addVertexWithUV(x0, y0, z0, uv.ul, uv.v0);
    t.addVertexWithUV(x1, y1, z0, uv.ul, uv.v1);
    t.addVertexWithUV(x1, y1, z1, uv.ur, uv.v1);
}

/// java: RenderBlocks.func_31077_c(DDDDDDFD)V
fn func_31077_c(self: *RenderBlocks, x0: f64, x1: f64, y0: f64, y1: f64, z0: f64, z1: f64, light: f32, length: f64) void {
    const uv = self.rodTexture(length);
    const t = &Tessellator.instance;
    t.setColorOpaque_F(light, light, light);
    t.addVertexWithUV(x1, y0, z0, uv.ur, uv.v0);
    t.addVertexWithUV(x0, y0, z0, uv.ul, uv.v0);
    t.addVertexWithUV(x0, y1, z1, uv.ul, uv.v1);
    t.addVertexWithUV(x1, y1, z1, uv.ur, uv.v1);
}

/// java: RenderBlocks.func_31079_a(LBlock;IIIZ)V
pub fn func_31079_a(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32, full: bool) void {
    self.render_all_faces = true;
    _ = self.func_31080_c(b, x, y, z, full);
    self.render_all_faces = false;
}

/// java: RenderBlocks.func_31080_c(LBlock;IIIZ)Z
fn func_31080_c(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32, full: bool) bool {
    const meta = self.metadata(x, y, z);
    const direction = BlockPistonExtension.func_31050_c(meta);
    const light = self.brightness(b, x, y, z);
    const len: f32 = if (full) 1.0 else 0.5;
    const tl: f64 = if (full) 16.0 else 8.0;
    const fx = f(x);
    const fy = f(y);
    const fz = f(z);
    const a: f32 = 6.0 / 16.0;
    const c: f32 = 10.0 / 16.0;
    const l8 = light * 0.8;
    const l6 = light * 0.6;
    const l5 = light * 0.5;
    switch (direction) {
        0 => {
            self.setRotations(0);
            b.setBlockBounds(0.0, 0.0, 0.0, 1.0, 0.25, 1.0);
            _ = self.renderStandardBlock(b, x, y, z);
            const y0 = dd(fy + 0.25);
            const y1 = dd(fy + 0.25 + len);
            self.func_31076_a(dd(fx + a), dd(fx + c), y0, y1, dd(fz + c), dd(fz + c), l8, tl);
            self.func_31076_a(dd(fx + c), dd(fx + a), y0, y1, dd(fz + a), dd(fz + a), l8, tl);
            self.func_31076_a(dd(fx + a), dd(fx + a), y0, y1, dd(fz + a), dd(fz + c), l6, tl);
            self.func_31076_a(dd(fx + c), dd(fx + c), y0, y1, dd(fz + c), dd(fz + a), l6, tl);
        },
        1 => {
            b.setBlockBounds(0.0, 12.0 / 16.0, 0.0, 1.0, 1.0, 1.0);
            _ = self.renderStandardBlock(b, x, y, z);
            const y0 = dd(fy - 0.25 + 1.0 - len);
            const y1 = dd(fy - 0.25 + 1.0);
            self.func_31076_a(dd(fx + a), dd(fx + c), y0, y1, dd(fz + c), dd(fz + c), l8, tl);
            self.func_31076_a(dd(fx + c), dd(fx + a), y0, y1, dd(fz + a), dd(fz + a), l8, tl);
            self.func_31076_a(dd(fx + a), dd(fx + a), y0, y1, dd(fz + a), dd(fz + c), l6, tl);
            self.func_31076_a(dd(fx + c), dd(fx + c), y0, y1, dd(fz + c), dd(fz + a), l6, tl);
        },
        2 => {
            self.setRotations(2);
            b.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 0.25);
            _ = self.renderStandardBlock(b, x, y, z);
            const z0 = dd(fz + 0.25);
            const z1 = dd(fz + 0.25 + len);
            self.func_31081_b(dd(fx + a), dd(fx + a), dd(fy + c), dd(fy + a), z0, z1, l6, tl);
            self.func_31081_b(dd(fx + c), dd(fx + c), dd(fy + a), dd(fy + c), z0, z1, l6, tl);
            self.func_31081_b(dd(fx + a), dd(fx + c), dd(fy + a), dd(fy + a), z0, z1, l5, tl);
            self.func_31081_b(dd(fx + c), dd(fx + a), dd(fy + c), dd(fy + c), z0, z1, light, tl);
        },
        3 => {
            self.setRotations(3);
            b.setBlockBounds(0.0, 0.0, 12.0 / 16.0, 1.0, 1.0, 1.0);
            _ = self.renderStandardBlock(b, x, y, z);
            const z0 = dd(fz - 0.25 + 1.0 - len);
            const z1 = dd(fz - 0.25 + 1.0);
            self.func_31081_b(dd(fx + a), dd(fx + a), dd(fy + c), dd(fy + a), z0, z1, l6, tl);
            self.func_31081_b(dd(fx + c), dd(fx + c), dd(fy + a), dd(fy + c), z0, z1, l6, tl);
            self.func_31081_b(dd(fx + a), dd(fx + c), dd(fy + a), dd(fy + a), z0, z1, l5, tl);
            self.func_31081_b(dd(fx + c), dd(fx + a), dd(fy + c), dd(fy + c), z0, z1, light, tl);
        },
        4 => {
            self.setRotations(4);
            b.setBlockBounds(0.0, 0.0, 0.0, 0.25, 1.0, 1.0);
            _ = self.renderStandardBlock(b, x, y, z);
            const x0 = dd(fx + 0.25);
            const x1 = dd(fx + 0.25 + len);
            self.func_31077_c(x0, x1, dd(fy + a), dd(fy + a), dd(fz + c), dd(fz + a), l5, tl);
            self.func_31077_c(x0, x1, dd(fy + c), dd(fy + c), dd(fz + a), dd(fz + c), light, tl);
            self.func_31077_c(x0, x1, dd(fy + a), dd(fy + c), dd(fz + a), dd(fz + a), l6, tl);
            self.func_31077_c(x0, x1, dd(fy + c), dd(fy + a), dd(fz + c), dd(fz + c), l6, tl);
        },
        5 => {
            self.setRotations(5);
            b.setBlockBounds(12.0 / 16.0, 0.0, 0.0, 1.0, 1.0, 1.0);
            _ = self.renderStandardBlock(b, x, y, z);
            const x0 = dd(fx - 0.25 + 1.0 - len);
            const x1 = dd(fx - 0.25 + 1.0);
            self.func_31077_c(x0, x1, dd(fy + a), dd(fy + a), dd(fz + c), dd(fz + a), l5, tl);
            self.func_31077_c(x0, x1, dd(fy + c), dd(fy + c), dd(fz + a), dd(fz + c), light, tl);
            self.func_31077_c(x0, x1, dd(fy + a), dd(fy + c), dd(fz + a), dd(fz + a), l6, tl);
            self.func_31077_c(x0, x1, dd(fy + c), dd(fy + a), dd(fz + c), dd(fz + c), l6, tl);
        },
        else => {},
    }

    self.clearRotations();
    b.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 1.0);
    return true;
}

/// java: RenderBlocks.renderBlockLever(LBlock;III)Z
pub fn renderBlockLever(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) bool {
    const meta = self.metadata(x, y, z);
    const side = meta & 7;
    const on = (meta & 8) > 0;
    const t = &Tessellator.instance;
    const overridden = self.override_block_texture >= 0;
    if (!overridden) self.override_block_texture = blockById(Blocks.id.cobblestone).block_index_in_texture;

    const w: f32 = 0.25;
    const h: f32 = 3.0 / 16.0;
    const depth: f32 = 3.0 / 16.0;
    const half: f32 = 0.5;
    const one: f32 = 1.0;
    switch (side) {
        5 => b.setBlockBounds(half - h, 0.0, half - w, half + h, depth, half + w),
        6 => b.setBlockBounds(half - w, 0.0, half - h, half + w, depth, half + h),
        4 => b.setBlockBounds(half - h, half - w, one - depth, half + h, half + w, 1.0),
        3 => b.setBlockBounds(half - h, half - w, 0.0, half + h, half + w, depth),
        2 => b.setBlockBounds(one - depth, half - w, half - h, 1.0, half + w, half + h),
        1 => b.setBlockBounds(0.0, half - w, half - h, depth, half + w, half + h),
        else => {},
    }

    _ = self.renderStandardBlock(b, x, y, z);
    if (!overridden) self.override_block_texture = -1;

    var light = self.brightness(b, x, y, z);
    if (Block.lightValue[@intCast(b.block_id)] > 0) light = 1.0;

    t.setColorOpaque_F(light, light, light);
    var tex = textureFromSide(b, 0);
    if (self.override_block_texture >= 0) tex = self.override_block_texture;

    const u = int.ishl(tex & 15, 4);
    const v = tex & 240;
    var ul = f(u) / 256.0;
    var ur = (f(u) + 15.99) / 256.0;
    var v0 = f(v) / 256.0;
    var v1 = (f(v) + 15.99) / 256.0;
    var p: [8]Vec3D = undefined;
    const px: f32 = 1.0 / 16.0;
    const pz: f32 = 1.0 / 16.0;
    const py: f32 = 10.0 / 16.0;
    p[0] = Vec3D.createVector(dd(-px), 0.0, dd(-pz));
    p[1] = Vec3D.createVector(dd(px), 0.0, dd(-pz));
    p[2] = Vec3D.createVector(dd(px), 0.0, dd(pz));
    p[3] = Vec3D.createVector(dd(-px), 0.0, dd(pz));
    p[4] = Vec3D.createVector(dd(-px), dd(py), dd(-pz));
    p[5] = Vec3D.createVector(dd(px), dd(py), dd(-pz));
    p[6] = Vec3D.createVector(dd(px), dd(py), dd(pz));
    p[7] = Vec3D.createVector(dd(-px), dd(py), dd(pz));

    const pi: f32 = std.math.pi;
    for (&p) |*q| {
        if (on) {
            q.z_coord -= 1.0 / 16.0;
            q.rotateAroundX(pi * 2.0 / 9.0);
        } else {
            q.z_coord += 1.0 / 16.0;
            q.rotateAroundX(-(pi * 2.0 / 9.0));
        }

        if (side == 6) q.rotateAroundY(pi * 0.5);

        if (side < 5) {
            q.y_coord -= 0.375;
            q.rotateAroundX(pi * 0.5);
            if (side == 4) q.rotateAroundY(0.0);
            if (side == 3) q.rotateAroundY(pi);
            if (side == 2) q.rotateAroundY(pi * 0.5);
            if (side == 1) q.rotateAroundY(pi * -0.5);

            q.x_coord += d(x) + 0.5;
            q.y_coord += dd(f(y) + 0.5);
            q.z_coord += d(z) + 0.5;
        } else {
            q.x_coord += d(x) + 0.5;
            q.y_coord += dd(f(y) + 2.0 / 16.0);
            q.z_coord += d(z) + 0.5;
        }
    }

    const faces = [6][4]usize{ .{ 0, 1, 2, 3 }, .{ 7, 6, 5, 4 }, .{ 1, 0, 4, 5 }, .{ 2, 1, 5, 6 }, .{ 3, 2, 6, 7 }, .{ 0, 3, 7, 4 } };
    for (faces, 0..) |face, i| {
        if (i == 0) {
            ul = f(u +% 7) / 256.0;
            ur = (f(u +% 9) - 0.01) / 256.0;
            v0 = f(v +% 6) / 256.0;
            v1 = (f(v +% 8) - 0.01) / 256.0;
        } else if (i == 2) {
            ul = f(u +% 7) / 256.0;
            ur = (f(u +% 9) - 0.01) / 256.0;
            v0 = f(v +% 6) / 256.0;
            v1 = (f(v +% 16) - 0.01) / 256.0;
        }

        const a = p[face[0]];
        const c = p[face[1]];
        const e = p[face[2]];
        const g = p[face[3]];
        t.addVertexWithUV(a.x_coord, a.y_coord, a.z_coord, ul, v1);
        t.addVertexWithUV(c.x_coord, c.y_coord, c.z_coord, ur, v1);
        t.addVertexWithUV(e.x_coord, e.y_coord, e.z_coord, ur, v0);
        t.addVertexWithUV(g.x_coord, g.y_coord, g.z_coord, ul, v0);
    }

    return true;
}

fn canCatch(self: *RenderBlocks, x: i32, y: i32, z: i32) bool {
    return oop.cast(BlockFire, blockById(Blocks.id.fire)).canBlockCatchFire(self.access(), x, y, z);
}

/// java: RenderBlocks.renderBlockFire(LBlock;III)Z
pub fn renderBlockFire(self: *RenderBlocks, b: *Block, x: i32, y_in: i32, z: i32) bool {
    var y = y_in;
    const t = &Tessellator.instance;
    var tex = textureFromSide(b, 0);
    if (self.override_block_texture >= 0) tex = self.override_block_texture;

    const light = self.brightness(b, x, y, z);
    t.setColorOpaque_F(light, light, light);
    const u = int.ishl(tex & 15, 4);
    const v = tex & 240;
    var ul = dd(f(u) / 256.0);
    var ur = dd((f(u) + 15.99) / 256.0);
    var v0 = dd(f(v) / 256.0);
    var v1 = dd((f(v) + 15.99) / 256.0);
    var height: f32 = 1.4;
    if (!self.normalCube(x, y -% 1, z) and !self.canCatch(x, y -% 1, z)) {
        const lean: f32 = 0.2;
        const lift: f32 = 1.0 / 16.0;
        if (((x +% y +% z) & 1) == 1) {
            ul = dd(f(u) / 256.0);
            ur = dd((f(u) + 15.99) / 256.0);
            v0 = dd(f(v +% 16) / 256.0);
            v1 = dd((f(v) + 15.99 + 16.0) / 256.0);
        }

        if (((int.idiv(x, 2) +% int.idiv(y, 2) +% int.idiv(z, 2)) & 1) == 1) {
            const swap = ur;
            ur = ul;
            ul = swap;
        }

        const low = dd(f(y +% 0) + lift);
        const high = dd(f(y) + height + lift);
        const xa = d(x +% 0);
        const xb = d(x +% 1);
        const za = d(z +% 0);
        const zb = d(z +% 1);
        if (self.canCatch(x -% 1, y, z)) {
            const lx = dd(f(x) + lean);
            t.addVertexWithUV(lx, high, zb, ur, v0);
            t.addVertexWithUV(xa, low, zb, ur, v1);
            t.addVertexWithUV(xa, low, za, ul, v1);
            t.addVertexWithUV(lx, high, za, ul, v0);
            t.addVertexWithUV(lx, high, za, ul, v0);
            t.addVertexWithUV(xa, low, za, ul, v1);
            t.addVertexWithUV(xa, low, zb, ur, v1);
            t.addVertexWithUV(lx, high, zb, ur, v0);
        }

        if (self.canCatch(x +% 1, y, z)) {
            const lx = dd(f(x +% 1) - lean);
            const edge = d(x +% 1 -% 0);
            t.addVertexWithUV(lx, high, za, ul, v0);
            t.addVertexWithUV(edge, low, za, ul, v1);
            t.addVertexWithUV(edge, low, zb, ur, v1);
            t.addVertexWithUV(lx, high, zb, ur, v0);
            t.addVertexWithUV(lx, high, zb, ur, v0);
            t.addVertexWithUV(edge, low, zb, ur, v1);
            t.addVertexWithUV(edge, low, za, ul, v1);
            t.addVertexWithUV(lx, high, za, ul, v0);
        }

        if (self.canCatch(x, y, z -% 1)) {
            const lz = dd(f(z) + lean);
            t.addVertexWithUV(xa, high, lz, ur, v0);
            t.addVertexWithUV(xa, low, za, ur, v1);
            t.addVertexWithUV(xb, low, za, ul, v1);
            t.addVertexWithUV(xb, high, lz, ul, v0);
            t.addVertexWithUV(xb, high, lz, ul, v0);
            t.addVertexWithUV(xb, low, za, ul, v1);
            t.addVertexWithUV(xa, low, za, ur, v1);
            t.addVertexWithUV(xa, high, lz, ur, v0);
        }

        if (self.canCatch(x, y, z +% 1)) {
            const lz = dd(f(z +% 1) - lean);
            const edge = d(z +% 1 -% 0);
            t.addVertexWithUV(xb, high, lz, ul, v0);
            t.addVertexWithUV(xb, low, edge, ul, v1);
            t.addVertexWithUV(xa, low, edge, ur, v1);
            t.addVertexWithUV(xa, high, lz, ur, v0);
            t.addVertexWithUV(xa, high, lz, ur, v0);
            t.addVertexWithUV(xa, low, edge, ur, v1);
            t.addVertexWithUV(xb, low, edge, ul, v1);
            t.addVertexWithUV(xb, high, lz, ul, v0);
        }

        if (self.canCatch(x, y +% 1, z)) {
            const a = d(x) + 0.5 + 0.5;
            const c = d(x) + 0.5 - 0.5;
            const e = d(z) + 0.5 + 0.5;
            const g = d(z) + 0.5 - 0.5;
            const h = d(x) + 0.5 - 0.5;
            const i = d(x) + 0.5 + 0.5;
            const j = d(z) + 0.5 - 0.5;
            const k = d(z) + 0.5 + 0.5;
            ul = dd(f(u) / 256.0);
            ur = dd((f(u) + 15.99) / 256.0);
            v0 = dd(f(v) / 256.0);
            v1 = dd((f(v) + 15.99) / 256.0);
            y +%= 1;
            height = -0.2;
            const top = dd(f(y) + height);
            const base = d(y +% 0);
            if (((x +% y +% z) & 1) == 0) {
                t.addVertexWithUV(h, top, za, ur, v0);
                t.addVertexWithUV(a, base, za, ur, v1);
                t.addVertexWithUV(a, base, zb, ul, v1);
                t.addVertexWithUV(h, top, zb, ul, v0);
                ul = dd(f(u) / 256.0);
                ur = dd((f(u) + 15.99) / 256.0);
                v0 = dd(f(v +% 16) / 256.0);
                v1 = dd((f(v) + 15.99 + 16.0) / 256.0);
                t.addVertexWithUV(i, top, zb, ur, v0);
                t.addVertexWithUV(c, base, zb, ur, v1);
                t.addVertexWithUV(c, base, za, ul, v1);
                t.addVertexWithUV(i, top, za, ul, v0);
            } else {
                t.addVertexWithUV(xa, top, k, ur, v0);
                t.addVertexWithUV(xa, base, g, ur, v1);
                t.addVertexWithUV(xb, base, g, ul, v1);
                t.addVertexWithUV(xb, top, k, ul, v0);
                ul = dd(f(u) / 256.0);
                ur = dd((f(u) + 15.99) / 256.0);
                v0 = dd(f(v +% 16) / 256.0);
                v1 = dd((f(v) + 15.99 + 16.0) / 256.0);
                t.addVertexWithUV(xb, top, j, ur, v0);
                t.addVertexWithUV(xb, base, e, ur, v1);
                t.addVertexWithUV(xa, base, e, ul, v1);
                t.addVertexWithUV(xa, top, j, ul, v0);
            }
        }
    } else {
        const top = dd(f(y) + height);
        const base = d(y +% 0);
        const xa = d(x +% 0);
        const xb = d(x +% 1);
        const za = d(z +% 0);
        const zb = d(z +% 1);
        var a = d(x) + 0.5 + 0.2;
        var c = d(x) + 0.5 - 0.2;
        var e = d(z) + 0.5 + 0.2;
        var g = d(z) + 0.5 - 0.2;
        var h = d(x) + 0.5 - 0.3;
        var i = d(x) + 0.5 + 0.3;
        var j = d(z) + 0.5 - 0.3;
        var k = d(z) + 0.5 + 0.3;
        t.addVertexWithUV(h, top, zb, ur, v0);
        t.addVertexWithUV(a, base, zb, ur, v1);
        t.addVertexWithUV(a, base, za, ul, v1);
        t.addVertexWithUV(h, top, za, ul, v0);
        t.addVertexWithUV(i, top, za, ur, v0);
        t.addVertexWithUV(c, base, za, ur, v1);
        t.addVertexWithUV(c, base, zb, ul, v1);
        t.addVertexWithUV(i, top, zb, ul, v0);
        ul = dd(f(u) / 256.0);
        ur = dd((f(u) + 15.99) / 256.0);
        v0 = dd(f(v +% 16) / 256.0);
        v1 = dd((f(v) + 15.99 + 16.0) / 256.0);
        t.addVertexWithUV(xb, top, k, ur, v0);
        t.addVertexWithUV(xb, base, g, ur, v1);
        t.addVertexWithUV(xa, base, g, ul, v1);
        t.addVertexWithUV(xa, top, k, ul, v0);
        t.addVertexWithUV(xa, top, j, ur, v0);
        t.addVertexWithUV(xa, base, e, ur, v1);
        t.addVertexWithUV(xb, base, e, ul, v1);
        t.addVertexWithUV(xb, top, j, ul, v0);
        a = d(x) + 0.5 - 0.5;
        c = d(x) + 0.5 + 0.5;
        e = d(z) + 0.5 - 0.5;
        g = d(z) + 0.5 + 0.5;
        h = d(x) + 0.5 - 0.4;
        i = d(x) + 0.5 + 0.4;
        j = d(z) + 0.5 - 0.4;
        k = d(z) + 0.5 + 0.4;
        t.addVertexWithUV(h, top, za, ul, v0);
        t.addVertexWithUV(a, base, za, ul, v1);
        t.addVertexWithUV(a, base, zb, ur, v1);
        t.addVertexWithUV(h, top, zb, ur, v0);
        t.addVertexWithUV(i, top, zb, ul, v0);
        t.addVertexWithUV(c, base, zb, ul, v1);
        t.addVertexWithUV(c, base, za, ur, v1);
        t.addVertexWithUV(i, top, za, ur, v0);
        ul = dd(f(u) / 256.0);
        ur = dd((f(u) + 15.99) / 256.0);
        v0 = dd(f(v) / 256.0);
        v1 = dd((f(v) + 15.99) / 256.0);
        t.addVertexWithUV(xa, top, k, ul, v0);
        t.addVertexWithUV(xa, base, g, ul, v1);
        t.addVertexWithUV(xb, base, g, ur, v1);
        t.addVertexWithUV(xb, top, k, ur, v0);
        t.addVertexWithUV(xb, top, j, ul, v0);
        t.addVertexWithUV(xb, base, e, ul, v1);
        t.addVertexWithUV(xa, base, e, ur, v1);
        t.addVertexWithUV(xa, top, j, ur, v0);
    }

    return true;
}

fn wireAt(self: *RenderBlocks, x: i32, y: i32, z: i32, direction: i32) bool {
    return BlockRedstoneWire.isPowerProviderOrWire(self.access(), x, y, z, direction);
}

/// java: RenderBlocks.renderBlockRedstoneWire(LBlock;III)Z
pub fn renderBlockRedstoneWire(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) bool {
    const t = &Tessellator.instance;
    const meta = self.metadata(x, y, z);
    var tex = textureFromSideAndMetadata(b, 1, meta);
    if (self.override_block_texture >= 0) tex = self.override_block_texture;

    const light = self.brightness(b, x, y, z);
    const power = f(meta) / 15.0;
    var red = power * 0.6 + 0.4;
    if (meta == 0) red = 0.3;

    var green = power * power * 0.7 - 0.5;
    var blue = power * power * 0.6 - 0.7;
    if (green < 0.0) green = 0.0;
    if (blue < 0.0) blue = 0.0;

    t.setColorOpaque_F(light * red, light * green, light * blue);
    const u = int.ishl(tex & 15, 4);
    const v = tex & 240;
    var ul = dd(f(u) / 256.0);
    var ur = dd((f(u) + 15.99) / 256.0);
    var v0 = dd(f(v) / 256.0);
    var v1 = dd((f(v) + 15.99) / 256.0);
    var west = self.wireAt(x -% 1, y, z, 1) or !self.normalCube(x -% 1, y, z) and self.wireAt(x -% 1, y -% 1, z, -1);
    var east = self.wireAt(x +% 1, y, z, 3) or !self.normalCube(x +% 1, y, z) and self.wireAt(x +% 1, y -% 1, z, -1);
    var north = self.wireAt(x, y, z -% 1, 2) or !self.normalCube(x, y, z -% 1) and self.wireAt(x, y -% 1, z -% 1, -1);
    var south = self.wireAt(x, y, z +% 1, 0) or !self.normalCube(x, y, z +% 1) and self.wireAt(x, y -% 1, z +% 1, -1);
    if (!self.normalCube(x, y +% 1, z)) {
        if (self.normalCube(x -% 1, y, z) and self.wireAt(x -% 1, y +% 1, z, -1)) west = true;
        if (self.normalCube(x +% 1, y, z) and self.wireAt(x +% 1, y +% 1, z, -1)) east = true;
        if (self.normalCube(x, y, z -% 1) and self.wireAt(x, y +% 1, z -% 1, -1)) north = true;
        if (self.normalCube(x, y, z +% 1) and self.wireAt(x, y +% 1, z +% 1, -1)) south = true;
    }

    var x0 = f(x +% 0);
    var x1 = f(x +% 1);
    var z0 = f(z +% 0);
    var z1 = f(z +% 1);
    var shape: i32 = 0;
    if ((west or east) and !north and !south) shape = 1;
    if ((north or south) and !east and !west) shape = 2;

    if (shape != 0) {
        ul = dd(f(u +% 16) / 256.0);
        ur = dd((f(u +% 16) + 15.99) / 256.0);
        v0 = dd(f(v) / 256.0);
        v1 = dd((f(v) + 15.99) / 256.0);
    }

    const step: f32 = 5.0 / 16.0;
    const tstep: f64 = 1.25 / 64.0;
    const lift: f64 = 1.0 / 16.0;
    const wy = dd(f(y) + 0.015625);
    if (shape == 0) {
        if (east or north or south or west) {
            if (!west) x0 += step;
            if (!west) ul += tstep;
            if (!east) x1 -= step;
            if (!east) ur -= tstep;
            if (!north) z0 += step;
            if (!north) v0 += tstep;
            if (!south) z1 -= step;
            if (!south) v1 -= tstep;
        }
    }

    if (shape == 0 or shape == 1) {
        t.addVertexWithUV(x1, wy, z1, ur, v1);
        t.addVertexWithUV(x1, wy, z0, ur, v0);
        t.addVertexWithUV(x0, wy, z0, ul, v0);
        t.addVertexWithUV(x0, wy, z1, ul, v1);
        t.setColorOpaque_F(light, light, light);
        t.addVertexWithUV(x1, wy, z1, ur, v1 + lift);
        t.addVertexWithUV(x1, wy, z0, ur, v0 + lift);
        t.addVertexWithUV(x0, wy, z0, ul, v0 + lift);
        t.addVertexWithUV(x0, wy, z1, ul, v1 + lift);
    } else if (shape == 2) {
        t.addVertexWithUV(x1, wy, z1, ur, v1);
        t.addVertexWithUV(x1, wy, z0, ul, v1);
        t.addVertexWithUV(x0, wy, z0, ul, v0);
        t.addVertexWithUV(x0, wy, z1, ur, v0);
        t.setColorOpaque_F(light, light, light);
        t.addVertexWithUV(x1, wy, z1, ur, v1 + lift);
        t.addVertexWithUV(x1, wy, z0, ul, v1 + lift);
        t.addVertexWithUV(x0, wy, z0, ul, v0 + lift);
        t.addVertexWithUV(x0, wy, z1, ur, v0 + lift);
    }

    if (!self.normalCube(x, y +% 1, z)) {
        ul = dd(f(u +% 16) / 256.0);
        ur = dd((f(u +% 16) + 15.99) / 256.0);
        v0 = dd(f(v) / 256.0);
        v1 = dd((f(v) + 15.99) / 256.0);
        const rise: f32 = @as(f32, 7.0) / 320.0;
        const top = dd(f(y +% 1) + rise);
        const base = d(y +% 0);
        const xa = d(x +% 0);
        const xb = d(x +% 1);
        const za = d(z +% 0);
        const zb = d(z +% 1);
        const wire = Blocks.id.redstoneWire;
        if (self.normalCube(x -% 1, y, z) and self.blockId(x -% 1, y +% 1, z) == wire) {
            const wx = dd(f(x) + 0.015625);
            t.setColorOpaque_F(light * red, light * green, light * blue);
            t.addVertexWithUV(wx, top, zb, ur, v0);
            t.addVertexWithUV(wx, base, zb, ul, v0);
            t.addVertexWithUV(wx, base, za, ul, v1);
            t.addVertexWithUV(wx, top, za, ur, v1);
            t.setColorOpaque_F(light, light, light);
            t.addVertexWithUV(wx, top, zb, ur, v0 + lift);
            t.addVertexWithUV(wx, base, zb, ul, v0 + lift);
            t.addVertexWithUV(wx, base, za, ul, v1 + lift);
            t.addVertexWithUV(wx, top, za, ur, v1 + lift);
        }

        if (self.normalCube(x +% 1, y, z) and self.blockId(x +% 1, y +% 1, z) == wire) {
            const wx = dd(f(x +% 1) - 0.015625);
            t.setColorOpaque_F(light * red, light * green, light * blue);
            t.addVertexWithUV(wx, base, zb, ul, v1);
            t.addVertexWithUV(wx, top, zb, ur, v1);
            t.addVertexWithUV(wx, top, za, ur, v0);
            t.addVertexWithUV(wx, base, za, ul, v0);
            t.setColorOpaque_F(light, light, light);
            t.addVertexWithUV(wx, base, zb, ul, v1 + lift);
            t.addVertexWithUV(wx, top, zb, ur, v1 + lift);
            t.addVertexWithUV(wx, top, za, ur, v0 + lift);
            t.addVertexWithUV(wx, base, za, ul, v0 + lift);
        }

        if (self.normalCube(x, y, z -% 1) and self.blockId(x, y +% 1, z -% 1) == wire) {
            const wz = dd(f(z) + 0.015625);
            t.setColorOpaque_F(light * red, light * green, light * blue);
            t.addVertexWithUV(xb, base, wz, ul, v1);
            t.addVertexWithUV(xb, top, wz, ur, v1);
            t.addVertexWithUV(xa, top, wz, ur, v0);
            t.addVertexWithUV(xa, base, wz, ul, v0);
            t.setColorOpaque_F(light, light, light);
            t.addVertexWithUV(xb, base, wz, ul, v1 + lift);
            t.addVertexWithUV(xb, top, wz, ur, v1 + lift);
            t.addVertexWithUV(xa, top, wz, ur, v0 + lift);
            t.addVertexWithUV(xa, base, wz, ul, v0 + lift);
        }

        if (self.normalCube(x, y, z +% 1) and self.blockId(x, y +% 1, z +% 1) == wire) {
            const wz = dd(f(z +% 1) - 0.015625);
            t.setColorOpaque_F(light * red, light * green, light * blue);
            t.addVertexWithUV(xb, top, wz, ur, v0);
            t.addVertexWithUV(xb, base, wz, ul, v0);
            t.addVertexWithUV(xa, base, wz, ul, v1);
            t.addVertexWithUV(xa, top, wz, ur, v1);
            t.setColorOpaque_F(light, light, light);
            t.addVertexWithUV(xb, top, wz, ur, v0 + lift);
            t.addVertexWithUV(xb, base, wz, ul, v0 + lift);
            t.addVertexWithUV(xa, base, wz, ul, v1 + lift);
            t.addVertexWithUV(xa, top, wz, ur, v1 + lift);
        }
    }

    return true;
}

/// java: RenderBlocks.renderBlockMinecartTrack(LBlockRail;III)Z
pub fn renderBlockMinecartTrack(self: *RenderBlocks, rail: *BlockRail, x: i32, y: i32, z: i32) bool {
    const b = oop.cast(Block, rail);
    const t = &Tessellator.instance;
    var meta = self.metadata(x, y, z);
    var tex = textureFromSideAndMetadata(b, 0, meta);
    if (self.override_block_texture >= 0) tex = self.override_block_texture;

    if (rail.getIsPowered()) meta &= 7;

    const light = self.brightness(b, x, y, z);
    t.setColorOpaque_F(light, light, light);
    const u = int.ishl(tex & 15, 4);
    const v = tex & 240;
    const ul = dd(f(u) / 256.0);
    const ur = dd((f(u) + 15.99) / 256.0);
    const v0 = dd(f(v) / 256.0);
    const v1 = dd((f(v) + 15.99) / 256.0);
    const lift: f32 = 1.0 / 16.0;
    var var20 = f(x +% 1);
    var var21 = f(x +% 1);
    var var22 = f(x +% 0);
    var var23 = f(x +% 0);
    var var24 = f(z +% 0);
    var var25 = f(z +% 1);
    var var26 = f(z +% 1);
    var var27 = f(z +% 0);
    var var28 = f(y) + lift;
    var var29 = f(y) + lift;
    var var30 = f(y) + lift;
    var var31 = f(y) + lift;
    if (meta != 1 and meta != 2 and meta != 3 and meta != 7) {
        if (meta == 8) {
            var21 = f(x +% 0);
            var20 = var21;
            var23 = f(x +% 1);
            var22 = var23;
            var27 = f(z +% 1);
            var24 = var27;
            var26 = f(z +% 0);
            var25 = var26;
        } else if (meta == 9) {
            var23 = f(x +% 0);
            var20 = var23;
            var22 = f(x +% 1);
            var21 = var22;
            var25 = f(z +% 0);
            var24 = var25;
            var27 = f(z +% 1);
            var26 = var27;
        }
    } else {
        var23 = f(x +% 1);
        var20 = var23;
        var22 = f(x +% 0);
        var21 = var22;
        var25 = f(z +% 1);
        var24 = var25;
        var27 = f(z +% 0);
        var26 = var27;
    }

    if (meta != 2 and meta != 4) {
        if (meta == 3 or meta == 5) {
            var29 += 1.0;
            var30 += 1.0;
        }
    } else {
        var28 += 1.0;
        var31 += 1.0;
    }

    t.addVertexWithUV(var20, var28, var24, ur, v0);
    t.addVertexWithUV(var21, var29, var25, ur, v1);
    t.addVertexWithUV(var22, var30, var26, ul, v1);
    t.addVertexWithUV(var23, var31, var27, ul, v0);
    t.addVertexWithUV(var23, var31, var27, ul, v0);
    t.addVertexWithUV(var22, var30, var26, ul, v1);
    t.addVertexWithUV(var21, var29, var25, ur, v1);
    t.addVertexWithUV(var20, var28, var24, ur, v0);
    return true;
}

/// java: RenderBlocks.renderBlockLadder(LBlock;III)Z
pub fn renderBlockLadder(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) bool {
    const t = &Tessellator.instance;
    var tex = textureFromSide(b, 0);
    if (self.override_block_texture >= 0) tex = self.override_block_texture;

    const light = self.brightness(b, x, y, z);
    t.setColorOpaque_F(light, light, light);
    const u = int.ishl(tex & 15, 4);
    const v = tex & 240;
    const ul = dd(f(u) / 256.0);
    const ur = dd((f(u) + 15.99) / 256.0);
    const v0 = dd(f(v) / 256.0);
    const v1 = dd((f(v) + 15.99) / 256.0);
    const meta = self.metadata(x, y, z);
    const grow: f32 = 0.0;
    const gap: f32 = 0.05;
    const top = dd(f(y +% 1) + grow);
    const base = dd(f(y +% 0) - grow);
    const xhi = dd(f(x +% 1) + grow);
    const xlo = dd(f(x +% 0) - grow);
    const zhi = dd(f(z +% 1) + grow);
    const zlo = dd(f(z +% 0) - grow);
    if (meta == 5) {
        const px = dd(f(x) + gap);
        t.addVertexWithUV(px, top, zhi, ul, v0);
        t.addVertexWithUV(px, base, zhi, ul, v1);
        t.addVertexWithUV(px, base, zlo, ur, v1);
        t.addVertexWithUV(px, top, zlo, ur, v0);
    }

    if (meta == 4) {
        const px = dd(f(x +% 1) - gap);
        t.addVertexWithUV(px, base, zhi, ur, v1);
        t.addVertexWithUV(px, top, zhi, ur, v0);
        t.addVertexWithUV(px, top, zlo, ul, v0);
        t.addVertexWithUV(px, base, zlo, ul, v1);
    }

    if (meta == 3) {
        const pz = dd(f(z) + gap);
        t.addVertexWithUV(xhi, base, pz, ur, v1);
        t.addVertexWithUV(xhi, top, pz, ur, v0);
        t.addVertexWithUV(xlo, top, pz, ul, v0);
        t.addVertexWithUV(xlo, base, pz, ul, v1);
    }

    if (meta == 2) {
        const pz = dd(f(z +% 1) - gap);
        t.addVertexWithUV(xhi, top, pz, ul, v0);
        t.addVertexWithUV(xhi, base, pz, ul, v1);
        t.addVertexWithUV(xlo, base, pz, ur, v1);
        t.addVertexWithUV(xlo, top, pz, ur, v0);
    }

    return true;
}

fn colorChannels(color: i32) [3]f32 {
    return .{
        f(int.ishr(color, 16) & 255) / 255.0,
        f(int.ishr(color, 8) & 255) / 255.0,
        f(color & 255) / 255.0,
    };
}

fn anaglyph(c: [3]f32) [3]f32 {
    if (!Minecraft.EntityRenderer.field_28135_a) return c;
    return .{
        (c[0] * 30.0 + c[1] * 59.0 + c[2] * 11.0) / 100.0,
        (c[0] * 30.0 + c[1] * 70.0) / 100.0,
        (c[0] * 30.0 + c[2] * 70.0) / 100.0,
    };
}

fn colorMultiplier(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) i32 {
    return oop.virtual(Block, "colorMultiplier", b, .{ self.access(), x, y, z });
}

/// java: RenderBlocks.renderBlockReed(LBlock;III)Z
pub fn renderBlockReed(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) bool {
    const t = &Tessellator.instance;
    const light = self.brightness(b, x, y, z);
    const c = anaglyph(colorChannels(self.colorMultiplier(b, x, y, z)));
    t.setColorOpaque_F(light * c[0], light * c[1], light * c[2]);
    var px = d(x);
    var py = d(y);
    var pz = d(z);
    if (isBlock(b, Blocks.id.tallGrass)) {
        var seed: i64 = @as(i64, x *% 3129871) ^ (@as(i64, z) *% 116129781) ^ @as(i64, y);
        seed = seed *% seed *% 42317861 +% seed *% 11;
        px += (dd(@as(f32, @floatFromInt(int.lshr(seed, 16) & 15)) / 15.0) - 0.5) * 0.5;
        py += (dd(@as(f32, @floatFromInt(int.lshr(seed, 20) & 15)) / 15.0) - 1.0) * 0.2;
        pz += (dd(@as(f32, @floatFromInt(int.lshr(seed, 24) & 15)) / 15.0) - 0.5) * 0.5;
    }

    self.renderCrossedSquares(b, self.metadata(x, y, z), px, py, pz);
    return true;
}

/// java: RenderBlocks.renderBlockCrops(LBlock;III)Z
pub fn renderBlockCrops(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) bool {
    const t = &Tessellator.instance;
    const light = self.brightness(b, x, y, z);
    t.setColorOpaque_F(light, light, light);
    self.func_1245_b(b, self.metadata(x, y, z), d(x), dd(f(y) - 1.0 / 16.0), d(z));
    return true;
}

/// java: RenderBlocks.renderTorchAtAngle(LBlock;DDDDD)V
pub fn renderTorchAtAngle(self: *RenderBlocks, b: *Block, x_in: f64, y: f64, z_in: f64, lean_x: f64, lean_z: f64) void {
    var x = x_in;
    var z = z_in;
    const t = &Tessellator.instance;
    var tex = textureFromSide(b, 0);
    if (self.override_block_texture >= 0) tex = self.override_block_texture;

    const u = int.ishl(tex & 15, 4);
    const v = tex & 240;
    const ul = f(u) / 256.0;
    const ur = (f(u) + 15.99) / 256.0;
    const v0 = f(v) / 256.0;
    const v1 = (f(v) + 15.99) / 256.0;
    const tul = dd(ul) + 1.75 / 64.0;
    const tv0 = dd(v0) + 6.0 / 256.0;
    const tur = dd(ul) + 9.0 / 256.0;
    const tv1 = dd(v0) + 1.0 / 32.0;
    x += 0.5;
    z += 0.5;
    const x0 = x - 0.5;
    const x1 = x + 0.5;
    const z0 = z - 0.5;
    const z1 = z + 0.5;
    const r: f64 = 1.0 / 16.0;
    const h: f64 = 0.625;
    t.addVertexWithUV(x + lean_x * (1.0 - h) - r, y + h, z + lean_z * (1.0 - h) - r, tul, tv0);
    t.addVertexWithUV(x + lean_x * (1.0 - h) - r, y + h, z + lean_z * (1.0 - h) + r, tul, tv1);
    t.addVertexWithUV(x + lean_x * (1.0 - h) + r, y + h, z + lean_z * (1.0 - h) + r, tur, tv1);
    t.addVertexWithUV(x + lean_x * (1.0 - h) + r, y + h, z + lean_z * (1.0 - h) - r, tur, tv0);
    t.addVertexWithUV(x - r, y + 1.0, z0, ul, v0);
    t.addVertexWithUV(x - r + lean_x, y + 0.0, z0 + lean_z, ul, v1);
    t.addVertexWithUV(x - r + lean_x, y + 0.0, z1 + lean_z, ur, v1);
    t.addVertexWithUV(x - r, y + 1.0, z1, ur, v0);
    t.addVertexWithUV(x + r, y + 1.0, z1, ul, v0);
    t.addVertexWithUV(x + lean_x + r, y + 0.0, z1 + lean_z, ul, v1);
    t.addVertexWithUV(x + lean_x + r, y + 0.0, z0 + lean_z, ur, v1);
    t.addVertexWithUV(x + r, y + 1.0, z0, ur, v0);
    t.addVertexWithUV(x0, y + 1.0, z + r, ul, v0);
    t.addVertexWithUV(x0 + lean_x, y + 0.0, z + r + lean_z, ul, v1);
    t.addVertexWithUV(x1 + lean_x, y + 0.0, z + r + lean_z, ur, v1);
    t.addVertexWithUV(x1, y + 1.0, z + r, ur, v0);
    t.addVertexWithUV(x1, y + 1.0, z - r, ul, v0);
    t.addVertexWithUV(x1 + lean_x, y + 0.0, z - r + lean_z, ul, v1);
    t.addVertexWithUV(x0 + lean_x, y + 0.0, z - r + lean_z, ur, v1);
    t.addVertexWithUV(x0, y + 1.0, z - r, ur, v0);
}

fn metaTexture(self: *const RenderBlocks, b: *Block, meta: i32) Rod {
    var tex = textureFromSideAndMetadata(b, 0, meta);
    if (self.override_block_texture >= 0) tex = self.override_block_texture;

    const u = int.ishl(tex & 15, 4);
    const v = tex & 240;
    return .{
        .ul = dd(f(u) / 256.0),
        .ur = dd((f(u) + 15.99) / 256.0),
        .v0 = dd(f(v) / 256.0),
        .v1 = dd((f(v) + 15.99) / 256.0),
    };
}

fn upright(x0: f64, z0: f64, x1: f64, z1: f64, y: f64, uv: Rod) void {
    const t = &Tessellator.instance;
    t.addVertexWithUV(x0, y + 1.0, z0, uv.ul, uv.v0);
    t.addVertexWithUV(x0, y + 0.0, z0, uv.ul, uv.v1);
    t.addVertexWithUV(x1, y + 0.0, z1, uv.ur, uv.v1);
    t.addVertexWithUV(x1, y + 1.0, z1, uv.ur, uv.v0);
}

/// java: RenderBlocks.renderCrossedSquares(LBlock;IDDD)V
pub fn renderCrossedSquares(self: *RenderBlocks, b: *Block, meta: i32, x: f64, y: f64, z: f64) void {
    const uv = self.metaTexture(b, meta);
    const r = dd(@as(f32, 0.45));
    const x0 = x + 0.5 - r;
    const x1 = x + 0.5 + r;
    const z0 = z + 0.5 - r;
    const z1 = z + 0.5 + r;
    upright(x0, z0, x1, z1, y, uv);
    upright(x1, z1, x0, z0, y, uv);
    upright(x0, z1, x1, z0, y, uv);
    upright(x1, z0, x0, z1, y, uv);
}

/// java: RenderBlocks.func_1245_b(LBlock;IDDD)V
pub fn func_1245_b(self: *RenderBlocks, b: *Block, meta: i32, x: f64, y: f64, z: f64) void {
    const uv = self.metaTexture(b, meta);
    var x0 = x + 0.5 - 0.25;
    var x1 = x + 0.5 + 0.25;
    var z0 = z + 0.5 - 0.5;
    var z1 = z + 0.5 + 0.5;
    upright(x0, z0, x0, z1, y, uv);
    upright(x0, z1, x0, z0, y, uv);
    upright(x1, z1, x1, z0, y, uv);
    upright(x1, z0, x1, z1, y, uv);
    x0 = x + 0.5 - 0.5;
    x1 = x + 0.5 + 0.5;
    z0 = z + 0.5 - 0.25;
    z1 = z + 0.5 + 0.25;
    upright(x0, z0, x1, z0, y, uv);
    upright(x1, z0, x0, z0, y, uv);
    upright(x1, z1, x0, z1, y, uv);
    upright(x0, z1, x1, z1, y, uv);
}

/// java: RenderBlocks.renderBlockFluids(LBlock;III)Z
pub fn renderBlockFluids(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) bool {
    const t = &Tessellator.instance;
    const tint = colorChannels(self.colorMultiplier(b, x, y, z));
    const top = self.sideVisible(b, x, y +% 1, z, 1);
    const bottom = self.sideVisible(b, x, y -% 1, z, 0);
    const sides = [4]bool{ self.sideVisible(b, x, y, z -% 1, 2), self.sideVisible(b, x, y, z +% 1, 3), self.sideVisible(b, x -% 1, y, z, 4), self.sideVisible(b, x +% 1, y, z, 5) };
    if (!top and !bottom and !sides[0] and !sides[1] and !sides[2] and !sides[3]) return false;

    var rendered = false;
    const c_bottom: f32 = 0.5;
    const c_top: f32 = 1.0;
    const c_z: f32 = 0.8;
    const c_x: f32 = 0.6;
    const min_y: f64 = 0.0;
    const max_y: f64 = 1.0;
    const material = b.block_material;
    const meta = self.metadata(x, y, z);
    const h00 = self.func_1224_a(x, y, z, material);
    const h01 = self.func_1224_a(x, y, z +% 1, material);
    const h11 = self.func_1224_a(x +% 1, y, z +% 1, material);
    const h10 = self.func_1224_a(x +% 1, y, z, material);
    if (self.render_all_faces or top) {
        rendered = true;
        var tex = textureFromSideAndMetadata(b, 1, meta);
        var angle: f32 = @floatCast(BlockFluid.func_293_a(self.access(), x, y, z, material));
        if (angle > -999.0) tex = textureFromSideAndMetadata(b, 2, meta);

        const tu = int.ishl(tex & 15, 4);
        const tv = tex & 240;
        var u = (d(tu) + 8.0) / 256.0;
        var v = (d(tv) + 8.0) / 256.0;
        if (angle < -999.0) {
            angle = 0.0;
        } else {
            u = dd(f(tu +% 16) / 256.0);
            v = dd(f(tv +% 16) / 256.0);
        }

        const s = dd(MathHelper.sin(angle) * 8.0 / 256.0);
        const c = dd(MathHelper.cos(angle) * 8.0 / 256.0);
        const light = self.brightness(b, x, y, z);
        t.setColorOpaque_F(c_top * light * tint[0], c_top * light * tint[1], c_top * light * tint[2]);
        t.addVertexWithUV(d(x +% 0), dd(f(y) + h00), d(z +% 0), u - c - s, v - c + s);
        t.addVertexWithUV(d(x +% 0), dd(f(y) + h01), d(z +% 1), u - c + s, v + c + s);
        t.addVertexWithUV(d(x +% 1), dd(f(y) + h11), d(z +% 1), u + c + s, v + c - s);
        t.addVertexWithUV(d(x +% 1), dd(f(y) + h10), d(z +% 0), u + c - s, v - c - s);
    }

    if (self.render_all_faces or bottom) {
        const light = self.brightness(b, x, y -% 1, z);
        t.setColorOpaque_F(c_bottom * light, c_bottom * light, c_bottom * light);
        self.renderBottomFace(b, d(x), d(y), d(z), textureFromSide(b, 0));
        rendered = true;
    }

    var i: i32 = 0;
    while (i < 4) : (i += 1) {
        var nx = x;
        var nz = z;
        if (i == 0) nz = z -% 1;
        if (i == 1) nz +%= 1;
        if (i == 2) nx = x -% 1;
        if (i == 3) nx +%= 1;

        const tex = textureFromSideAndMetadata(b, i + 2, meta);
        const tu = int.ishl(tex & 15, 4);
        const tv = tex & 240;
        if (self.render_all_faces or sides[@intCast(i)]) {
            var ha: f32 = undefined;
            var hb: f32 = undefined;
            var xa: f32 = undefined;
            var xb: f32 = undefined;
            var za: f32 = undefined;
            var zb: f32 = undefined;
            switch (i) {
                0 => {
                    ha = h00;
                    hb = h10;
                    xa = f(x);
                    xb = f(x +% 1);
                    za = f(z);
                    zb = f(z);
                },
                1 => {
                    ha = h11;
                    hb = h01;
                    xa = f(x +% 1);
                    xb = f(x);
                    za = f(z +% 1);
                    zb = f(z +% 1);
                },
                2 => {
                    ha = h01;
                    hb = h00;
                    xa = f(x);
                    xb = f(x);
                    za = f(z +% 1);
                    zb = f(z);
                },
                else => {
                    ha = h10;
                    hb = h11;
                    xa = f(x +% 1);
                    xb = f(x +% 1);
                    za = f(z);
                    zb = f(z +% 1);
                },
            }

            rendered = true;
            const ul = dd(f(tu +% 0) / 256.0);
            const ur = (d(tu +% 16) - 0.01) / 256.0;
            const va = dd((f(tv) + (1.0 - ha) * 16.0) / 256.0);
            const vb = dd((f(tv) + (1.0 - hb) * 16.0) / 256.0);
            const v1 = (d(tv +% 16) - 0.01) / 256.0;
            var light = self.brightness(b, nx, y, nz);
            if (i < 2) {
                light *= c_z;
            } else {
                light *= c_x;
            }

            t.setColorOpaque_F(c_top * light * tint[0], c_top * light * tint[1], c_top * light * tint[2]);
            t.addVertexWithUV(xa, dd(f(y) + ha), za, ul, va);
            t.addVertexWithUV(xb, dd(f(y) + hb), zb, ur, vb);
            t.addVertexWithUV(xb, d(y +% 0), zb, ur, v1);
            t.addVertexWithUV(xa, d(y +% 0), za, ul, v1);
        }
    }

    b.min_y = min_y;
    b.max_y = max_y;
    return rendered;
}

/// java: RenderBlocks.func_1224_a(IIILMaterial;)F
fn func_1224_a(self: *RenderBlocks, x: i32, y: i32, z: i32, material: *Material) f32 {
    var count: i32 = 0;
    var air: f32 = 0.0;

    var i: i32 = 0;
    while (i < 4) : (i += 1) {
        const nx = x -% (i & 1);
        const nz = z -% (int.ishr(i, 1) & 1);
        if (self.access().getBlockMaterial(nx, y +% 1, nz) == material) return 1.0;

        const other = self.access().getBlockMaterial(nx, y, nz);
        if (other != material) {
            if (!oop.virtual(Material, "isSolid", other, .{})) {
                air += 1.0;
                count +%= 1;
            }
        } else {
            const meta = self.metadata(nx, y, nz);
            if (meta >= 8 or meta == 0) {
                air += BlockFluid.getPercentAir(meta) * 10.0;
                count +%= 10;
            }

            air += BlockFluid.getPercentAir(meta);
            count +%= 1;
        }
    }

    return 1.0 - air / f(count);
}

/// java: RenderBlocks.renderBlockFallingSand(LBlock;LWorld;III)V
pub fn renderBlockFallingSand(self: *RenderBlocks, b: *Block, world: *World, x: i32, y: i32, z: i32) void {
    const c_bottom: f32 = 0.5;
    const c_top: f32 = 1.0;
    const c_z: f32 = 0.8;
    const c_x: f32 = 0.6;
    const t = &Tessellator.instance;
    t.startDrawingQuads();
    const own = oop.virtual(Block, "getBlockBrightness", b, .{ world.blockAccess(), x, y, z });
    var light = oop.virtual(Block, "getBlockBrightness", b, .{ world.blockAccess(), x, y -% 1, z });
    if (light < own) light = own;

    t.setColorOpaque_F(c_bottom * light, c_bottom * light, c_bottom * light);
    self.renderBottomFace(b, -0.5, -0.5, -0.5, textureFromSide(b, 0));
    light = oop.virtual(Block, "getBlockBrightness", b, .{ world.blockAccess(), x, y +% 1, z });
    if (light < own) light = own;

    t.setColorOpaque_F(c_top * light, c_top * light, c_top * light);
    self.renderTopFace(b, -0.5, -0.5, -0.5, textureFromSide(b, 1));
    light = oop.virtual(Block, "getBlockBrightness", b, .{ world.blockAccess(), x, y, z -% 1 });
    if (light < own) light = own;

    t.setColorOpaque_F(c_z * light, c_z * light, c_z * light);
    self.renderEastFace(b, -0.5, -0.5, -0.5, textureFromSide(b, 2));
    light = oop.virtual(Block, "getBlockBrightness", b, .{ world.blockAccess(), x, y, z +% 1 });
    if (light < own) light = own;

    t.setColorOpaque_F(c_z * light, c_z * light, c_z * light);
    self.renderWestFace(b, -0.5, -0.5, -0.5, textureFromSide(b, 3));
    light = oop.virtual(Block, "getBlockBrightness", b, .{ world.blockAccess(), x -% 1, y, z });
    if (light < own) light = own;

    t.setColorOpaque_F(c_x * light, c_x * light, c_x * light);
    self.renderNorthFace(b, -0.5, -0.5, -0.5, textureFromSide(b, 4));
    light = oop.virtual(Block, "getBlockBrightness", b, .{ world.blockAccess(), x +% 1, y, z });
    if (light < own) light = own;

    t.setColorOpaque_F(c_x * light, c_x * light, c_x * light);
    self.renderSouthFace(b, -0.5, -0.5, -0.5, textureFromSide(b, 5));
    t.draw();
}

/// java: RenderBlocks.renderStandardBlock(LBlock;III)Z
pub fn renderStandardBlock(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) bool {
    const c = anaglyph(colorChannels(self.colorMultiplier(b, x, y, z)));
    return if (Minecraft.isAmbientOcclusionEnabled()) self.renderStandardBlockWithAmbientOcclusion(b, x, y, z, c[0], c[1], c[2]) else self.renderStandardBlockWithColorMultiplier(b, x, y, z, c[0], c[1], c[2]);
}

fn setCorners(self: *RenderBlocks, red: f32, green: f32, blue: f32) void {
    self.color_red_top_right = red;
    self.color_red_bottom_right = red;
    self.color_red_bottom_left = red;
    self.color_red_top_left = red;
    self.color_green_top_right = green;
    self.color_green_bottom_right = green;
    self.color_green_bottom_left = green;
    self.color_green_top_left = green;
    self.color_blue_top_right = blue;
    self.color_blue_bottom_right = blue;
    self.color_blue_bottom_left = blue;
    self.color_blue_top_left = blue;
}

fn shadeCorners(self: *RenderBlocks, top_left: f32, bottom_left: f32, bottom_right: f32, top_right: f32) void {
    self.color_red_top_left *= top_left;
    self.color_green_top_left *= top_left;
    self.color_blue_top_left *= top_left;
    self.color_red_bottom_left *= bottom_left;
    self.color_green_bottom_left *= bottom_left;
    self.color_blue_bottom_left *= bottom_left;
    self.color_red_bottom_right *= bottom_right;
    self.color_green_bottom_right *= bottom_right;
    self.color_blue_bottom_right *= bottom_right;
    self.color_red_top_right *= top_right;
    self.color_green_top_right *= top_right;
    self.color_blue_top_right *= top_right;
}

fn tintCorners(self: *RenderBlocks, red: f32, green: f32, blue: f32) void {
    self.color_red_top_left *= red;
    self.color_red_bottom_left *= red;
    self.color_red_bottom_right *= red;
    self.color_red_top_right *= red;
    self.color_green_top_left *= green;
    self.color_green_bottom_left *= green;
    self.color_green_bottom_right *= green;
    self.color_green_top_right *= green;
    self.color_blue_top_left *= blue;
    self.color_blue_bottom_left *= blue;
    self.color_blue_bottom_right *= blue;
    self.color_blue_top_right *= blue;
}

fn canBlockGrass(self: *RenderBlocks, x: i32, y: i32, z: i32) bool {
    return Block.canBlockGrass[@intCast(self.blockId(x, y, z))];
}

fn visibleSides(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) @Vector(6, bool) {
    if (self.render_all_faces) return @splat(true);
    return .{
        self.sideVisible(b, x, y -% 1, z, 0),
        self.sideVisible(b, x, y +% 1, z, 1),
        self.sideVisible(b, x, y, z -% 1, 2),
        self.sideVisible(b, x, y, z +% 1, 3),
        self.sideVisible(b, x -% 1, y, z, 4),
        self.sideVisible(b, x +% 1, y, z, 5),
    };
}

const Neighbors = struct {
    x: i32,
    y: i32,
    z: i32,
    known: [27]bool = @splat(false),
    values: [27]f32 = undefined,

    fn at(near: *Neighbors, blocks: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) f32 {
        const i: usize = @intCast((x -% near.x +% 1) * 9 + (y -% near.y +% 1) * 3 + (z -% near.z +% 1));
        if (!near.known[i]) {
            near.values[i] = blocks.brightness(b, x, y, z);
            near.known[i] = true;
        }
        return near.values[i];
    }
};

/// java: RenderBlocks.renderStandardBlockWithAmbientOcclusion(LBlock;IIIFFF)Z
pub fn renderStandardBlockWithAmbientOcclusion(self: *RenderBlocks, b: *Block, x_in: i32, y_in: i32, z_in: i32, red: f32, green: f32, blue: f32) bool {
    var x = x_in;
    var y = y_in;
    var z = z_in;
    const visible = self.visibleSides(b, x, y, z);
    if (!@reduce(.Or, visible) and Chunk.is_lit) return false;
    var near: Neighbors = .{ .x = x, .y = y, .z = z };
    self.enable_ao = true;
    var rendered = false;
    var v9 = self.light_value_own;
    var v10 = self.light_value_own;
    var v11 = self.light_value_own;
    var v12 = self.light_value_own;
    var tint_bottom = true;
    const tint_top = true;
    var tint_east = true;
    var tint_west = true;
    var tint_north = true;
    var tint_south = true;
    self.light_value_own = near.at(self, b, x, y, z);
    self.ao_light_value_x_neg = near.at(self, b, x -% 1, y, z);
    self.ao_light_value_y_neg = near.at(self, b, x, y -% 1, z);
    self.ao_light_value_z_neg = near.at(self, b, x, y, z -% 1);
    self.ao_light_value_x_pos = near.at(self, b, x +% 1, y, z);
    self.ao_light_value_y_pos = near.at(self, b, x, y +% 1, z);
    self.ao_light_value_z_pos = near.at(self, b, x, y, z +% 1);
    if (!@reduce(.Or, visible)) {
        self.enable_ao = false;
        return false;
    }
    self.field_22338_u = self.canBlockGrass(x +% 1, y +% 1, z);
    self.field_22359_ac = self.canBlockGrass(x +% 1, y -% 1, z);
    self.field_22334_y = self.canBlockGrass(x +% 1, y, z +% 1);
    self.field_22363_aa = self.canBlockGrass(x +% 1, y, z -% 1);
    self.field_22337_v = self.canBlockGrass(x -% 1, y +% 1, z);
    self.field_22357_ad = self.canBlockGrass(x -% 1, y -% 1, z);
    self.field_22335_x = self.canBlockGrass(x -% 1, y, z -% 1);
    self.field_22333_z = self.canBlockGrass(x -% 1, y, z +% 1);
    self.field_22336_w = self.canBlockGrass(x, y +% 1, z +% 1);
    self.field_22339_t = self.canBlockGrass(x, y +% 1, z -% 1);
    self.field_22355_ae = self.canBlockGrass(x, y -% 1, z +% 1);
    self.field_22361_ab = self.canBlockGrass(x, y -% 1, z -% 1);
    if (b.block_index_in_texture == 3) {
        tint_south = false;
        tint_north = false;
        tint_west = false;
        tint_east = false;
        tint_bottom = false;
    }

    if (self.override_block_texture >= 0) {
        tint_south = false;
        tint_north = false;
        tint_west = false;
        tint_east = false;
        tint_bottom = false;
    }

    if (visible[0]) {
        if (self.field_22352_g <= 0) {
            v12 = self.ao_light_value_y_neg;
            v11 = v12;
            v10 = v12;
            v9 = v12;
        } else {
            y -%= 1;
            self.field_22376_n = near.at(self, b, x -% 1, y, z);
            self.field_22374_p = near.at(self, b, x, y, z -% 1);
            self.field_22373_q = near.at(self, b, x, y, z +% 1);
            self.field_22371_s = near.at(self, b, x +% 1, y, z);
            if (!self.field_22361_ab and !self.field_22357_ad) {
                self.field_22377_m = self.field_22376_n;
            } else {
                self.field_22377_m = near.at(self, b, x -% 1, y, z -% 1);
            }

            if (!self.field_22355_ae and !self.field_22357_ad) {
                self.field_22375_o = self.field_22376_n;
            } else {
                self.field_22375_o = near.at(self, b, x -% 1, y, z +% 1);
            }

            if (!self.field_22361_ab and !self.field_22359_ac) {
                self.field_22372_r = self.field_22371_s;
            } else {
                self.field_22372_r = near.at(self, b, x +% 1, y, z -% 1);
            }

            if (!self.field_22355_ae and !self.field_22359_ac) {
                self.field_22370_t = self.field_22371_s;
            } else {
                self.field_22370_t = near.at(self, b, x +% 1, y, z +% 1);
            }

            y +%= 1;
            v9 = (self.field_22375_o + self.field_22376_n + self.field_22373_q + self.ao_light_value_y_neg) / 4.0;
            v12 = (self.field_22373_q + self.ao_light_value_y_neg + self.field_22370_t + self.field_22371_s) / 4.0;
            v11 = (self.ao_light_value_y_neg + self.field_22374_p + self.field_22371_s + self.field_22372_r) / 4.0;
            v10 = (self.field_22376_n + self.field_22377_m + self.ao_light_value_y_neg + self.field_22374_p) / 4.0;
        }

        self.setCorners((if (tint_bottom) red else 1.0) * 0.5, (if (tint_bottom) green else 1.0) * 0.5, (if (tint_bottom) blue else 1.0) * 0.5);
        self.shadeCorners(v9, v10, v11, v12);
        self.renderBottomFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 0));
        rendered = true;
    }

    if (visible[1]) {
        if (self.field_22352_g <= 0) {
            v12 = self.ao_light_value_y_pos;
            v11 = v12;
            v10 = v12;
            v9 = v12;
        } else {
            y +%= 1;
            self.field_22368_v = near.at(self, b, x -% 1, y, z);
            self.field_22364_z = near.at(self, b, x +% 1, y, z);
            self.field_22366_x = near.at(self, b, x, y, z -% 1);
            self.field_22362_a = near.at(self, b, x, y, z +% 1);
            if (!self.field_22339_t and !self.field_22337_v) {
                self.field_22369_u = self.field_22368_v;
            } else {
                self.field_22369_u = near.at(self, b, x -% 1, y, z -% 1);
            }

            if (!self.field_22339_t and !self.field_22338_u) {
                self.field_22365_y = self.field_22364_z;
            } else {
                self.field_22365_y = near.at(self, b, x +% 1, y, z -% 1);
            }

            if (!self.field_22336_w and !self.field_22337_v) {
                self.field_22367_w = self.field_22368_v;
            } else {
                self.field_22367_w = near.at(self, b, x -% 1, y, z +% 1);
            }

            if (!self.field_22336_w and !self.field_22338_u) {
                self.field_22360_b = self.field_22364_z;
            } else {
                self.field_22360_b = near.at(self, b, x +% 1, y, z +% 1);
            }

            y -%= 1;
            v12 = (self.field_22367_w + self.field_22368_v + self.field_22362_a + self.ao_light_value_y_pos) / 4.0;
            v9 = (self.field_22362_a + self.ao_light_value_y_pos + self.field_22360_b + self.field_22364_z) / 4.0;
            v10 = (self.ao_light_value_y_pos + self.field_22366_x + self.field_22364_z + self.field_22365_y) / 4.0;
            v11 = (self.field_22368_v + self.field_22369_u + self.ao_light_value_y_pos + self.field_22366_x) / 4.0;
        }

        self.setCorners(if (tint_top) red else 1.0, if (tint_top) green else 1.0, if (tint_top) blue else 1.0);
        self.shadeCorners(v9, v10, v11, v12);
        self.renderTopFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 1));
        rendered = true;
    }

    var tex: i32 = undefined;
    if (visible[2]) {
        if (self.field_22352_g <= 0) {
            v12 = self.ao_light_value_z_neg;
            v11 = v12;
            v10 = v12;
            v9 = v12;
        } else {
            z -%= 1;
            self.field_22358_c = near.at(self, b, x -% 1, y, z);
            self.field_22374_p = near.at(self, b, x, y -% 1, z);
            self.field_22366_x = near.at(self, b, x, y +% 1, z);
            self.field_22356_d = near.at(self, b, x +% 1, y, z);
            if (!self.field_22335_x and !self.field_22361_ab) {
                self.field_22377_m = self.field_22358_c;
            } else {
                self.field_22377_m = near.at(self, b, x -% 1, y -% 1, z);
            }

            if (!self.field_22335_x and !self.field_22339_t) {
                self.field_22369_u = self.field_22358_c;
            } else {
                self.field_22369_u = near.at(self, b, x -% 1, y +% 1, z);
            }

            if (!self.field_22363_aa and !self.field_22361_ab) {
                self.field_22372_r = self.field_22356_d;
            } else {
                self.field_22372_r = near.at(self, b, x +% 1, y -% 1, z);
            }

            if (!self.field_22363_aa and !self.field_22339_t) {
                self.field_22365_y = self.field_22356_d;
            } else {
                self.field_22365_y = near.at(self, b, x +% 1, y +% 1, z);
            }

            z +%= 1;
            v9 = (self.field_22358_c + self.field_22369_u + self.ao_light_value_z_neg + self.field_22366_x) / 4.0;
            v10 = (self.ao_light_value_z_neg + self.field_22366_x + self.field_22356_d + self.field_22365_y) / 4.0;
            v11 = (self.field_22374_p + self.ao_light_value_z_neg + self.field_22372_r + self.field_22356_d) / 4.0;
            v12 = (self.field_22377_m + self.field_22358_c + self.field_22374_p + self.ao_light_value_z_neg) / 4.0;
        }

        self.setCorners((if (tint_east) red else 1.0) * 0.8, (if (tint_east) green else 1.0) * 0.8, (if (tint_east) blue else 1.0) * 0.8);
        self.shadeCorners(v9, v10, v11, v12);
        tex = self.texture(b, x, y, z, 2);
        self.renderEastFace(b, d(x), d(y), d(z), tex);
        if (fancy_grass and tex == 3 and self.override_block_texture < 0) {
            self.tintCorners(red, green, blue);
            self.renderEastFace(b, d(x), d(y), d(z), 38);
        }

        rendered = true;
    }

    if (visible[3]) {
        if (self.field_22352_g <= 0) {
            v12 = self.ao_light_value_z_pos;
            v11 = v12;
            v10 = v12;
            v9 = v12;
        } else {
            z +%= 1;
            self.field_22354_e = near.at(self, b, x -% 1, y, z);
            self.field_22353_f = near.at(self, b, x +% 1, y, z);
            self.field_22373_q = near.at(self, b, x, y -% 1, z);
            self.field_22362_a = near.at(self, b, x, y +% 1, z);
            if (!self.field_22333_z and !self.field_22355_ae) {
                self.field_22375_o = self.field_22354_e;
            } else {
                self.field_22375_o = near.at(self, b, x -% 1, y -% 1, z);
            }

            if (!self.field_22333_z and !self.field_22336_w) {
                self.field_22367_w = self.field_22354_e;
            } else {
                self.field_22367_w = near.at(self, b, x -% 1, y +% 1, z);
            }

            if (!self.field_22334_y and !self.field_22355_ae) {
                self.field_22370_t = self.field_22353_f;
            } else {
                self.field_22370_t = near.at(self, b, x +% 1, y -% 1, z);
            }

            if (!self.field_22334_y and !self.field_22336_w) {
                self.field_22360_b = self.field_22353_f;
            } else {
                self.field_22360_b = near.at(self, b, x +% 1, y +% 1, z);
            }

            z -%= 1;
            v9 = (self.field_22354_e + self.field_22367_w + self.ao_light_value_z_pos + self.field_22362_a) / 4.0;
            v12 = (self.ao_light_value_z_pos + self.field_22362_a + self.field_22353_f + self.field_22360_b) / 4.0;
            v11 = (self.field_22373_q + self.ao_light_value_z_pos + self.field_22370_t + self.field_22353_f) / 4.0;
            v10 = (self.field_22375_o + self.field_22354_e + self.field_22373_q + self.ao_light_value_z_pos) / 4.0;
        }

        self.setCorners((if (tint_west) red else 1.0) * 0.8, (if (tint_west) green else 1.0) * 0.8, (if (tint_west) blue else 1.0) * 0.8);
        self.shadeCorners(v9, v10, v11, v12);
        tex = self.texture(b, x, y, z, 3);
        self.renderWestFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 3));
        if (fancy_grass and tex == 3 and self.override_block_texture < 0) {
            self.tintCorners(red, green, blue);
            self.renderWestFace(b, d(x), d(y), d(z), 38);
        }

        rendered = true;
    }

    if (visible[4]) {
        if (self.field_22352_g <= 0) {
            v12 = self.ao_light_value_x_neg;
            v11 = v12;
            v10 = v12;
            v9 = v12;
        } else {
            x -%= 1;
            self.field_22376_n = near.at(self, b, x, y -% 1, z);
            self.field_22358_c = near.at(self, b, x, y, z -% 1);
            self.field_22354_e = near.at(self, b, x, y, z +% 1);
            self.field_22368_v = near.at(self, b, x, y +% 1, z);
            if (!self.field_22335_x and !self.field_22357_ad) {
                self.field_22377_m = self.field_22358_c;
            } else {
                self.field_22377_m = near.at(self, b, x, y -% 1, z -% 1);
            }

            if (!self.field_22333_z and !self.field_22357_ad) {
                self.field_22375_o = self.field_22354_e;
            } else {
                self.field_22375_o = near.at(self, b, x, y -% 1, z +% 1);
            }

            if (!self.field_22335_x and !self.field_22337_v) {
                self.field_22369_u = self.field_22358_c;
            } else {
                self.field_22369_u = near.at(self, b, x, y +% 1, z -% 1);
            }

            if (!self.field_22333_z and !self.field_22337_v) {
                self.field_22367_w = self.field_22354_e;
            } else {
                self.field_22367_w = near.at(self, b, x, y +% 1, z +% 1);
            }

            x +%= 1;
            v12 = (self.field_22376_n + self.field_22375_o + self.ao_light_value_x_neg + self.field_22354_e) / 4.0;
            v9 = (self.ao_light_value_x_neg + self.field_22354_e + self.field_22368_v + self.field_22367_w) / 4.0;
            v10 = (self.field_22358_c + self.ao_light_value_x_neg + self.field_22369_u + self.field_22368_v) / 4.0;
            v11 = (self.field_22377_m + self.field_22376_n + self.field_22358_c + self.ao_light_value_x_neg) / 4.0;
        }

        self.setCorners((if (tint_north) red else 1.0) * 0.6, (if (tint_north) green else 1.0) * 0.6, (if (tint_north) blue else 1.0) * 0.6);
        self.shadeCorners(v9, v10, v11, v12);
        tex = self.texture(b, x, y, z, 4);
        self.renderNorthFace(b, d(x), d(y), d(z), tex);
        if (fancy_grass and tex == 3 and self.override_block_texture < 0) {
            self.tintCorners(red, green, blue);
            self.renderNorthFace(b, d(x), d(y), d(z), 38);
        }

        rendered = true;
    }

    if (visible[5]) {
        if (self.field_22352_g <= 0) {
            v12 = self.ao_light_value_x_pos;
            v11 = v12;
            v10 = v12;
            v9 = v12;
        } else {
            x +%= 1;
            self.field_22371_s = near.at(self, b, x, y -% 1, z);
            self.field_22356_d = near.at(self, b, x, y, z -% 1);
            self.field_22353_f = near.at(self, b, x, y, z +% 1);
            self.field_22364_z = near.at(self, b, x, y +% 1, z);
            if (!self.field_22359_ac and !self.field_22363_aa) {
                self.field_22372_r = self.field_22356_d;
            } else {
                self.field_22372_r = near.at(self, b, x, y -% 1, z -% 1);
            }

            if (!self.field_22359_ac and !self.field_22334_y) {
                self.field_22370_t = self.field_22353_f;
            } else {
                self.field_22370_t = near.at(self, b, x, y -% 1, z +% 1);
            }

            if (!self.field_22338_u and !self.field_22363_aa) {
                self.field_22365_y = self.field_22356_d;
            } else {
                self.field_22365_y = near.at(self, b, x, y +% 1, z -% 1);
            }

            if (!self.field_22338_u and !self.field_22334_y) {
                self.field_22360_b = self.field_22353_f;
            } else {
                self.field_22360_b = near.at(self, b, x, y +% 1, z +% 1);
            }

            x -%= 1;
            v9 = (self.field_22371_s + self.field_22370_t + self.ao_light_value_x_pos + self.field_22353_f) / 4.0;
            v12 = (self.ao_light_value_x_pos + self.field_22353_f + self.field_22364_z + self.field_22360_b) / 4.0;
            v11 = (self.field_22356_d + self.ao_light_value_x_pos + self.field_22365_y + self.field_22364_z) / 4.0;
            v10 = (self.field_22372_r + self.field_22371_s + self.field_22356_d + self.ao_light_value_x_pos) / 4.0;
        }

        self.setCorners((if (tint_south) red else 1.0) * 0.6, (if (tint_south) green else 1.0) * 0.6, (if (tint_south) blue else 1.0) * 0.6);
        self.shadeCorners(v9, v10, v11, v12);
        tex = self.texture(b, x, y, z, 5);
        self.renderSouthFace(b, d(x), d(y), d(z), tex);
        if (fancy_grass and tex == 3 and self.override_block_texture < 0) {
            self.tintCorners(red, green, blue);
            self.renderSouthFace(b, d(x), d(y), d(z), 38);
        }

        rendered = true;
    }

    self.enable_ao = false;
    return rendered;
}

fn isLiquid(b: *Block) bool {
    return oop.virtual(Material, "getIsLiquid", b.block_material, .{});
}

/// java: RenderBlocks.renderStandardBlockWithColorMultiplier(LBlock;IIIFFF)Z
pub fn renderStandardBlockWithColorMultiplier(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32, red: f32, green: f32, blue: f32) bool {
    self.enable_ao = false;
    const t = &Tessellator.instance;
    var rendered = false;
    const c_bottom: f32 = 0.5;
    const c_top: f32 = 1.0;
    const c_z: f32 = 0.8;
    const c_x: f32 = 0.6;
    const top_r = c_top * red;
    const top_g = c_top * green;
    const top_b = c_top * blue;
    var bottom_r = c_bottom;
    var z_r = c_z;
    var x_r = c_x;
    var bottom_g = c_bottom;
    var z_g = c_z;
    var x_g = c_x;
    var bottom_b = c_bottom;
    var z_b = c_z;
    var x_b = c_x;
    if (!isBlock(b, Blocks.id.grass)) {
        bottom_r = c_bottom * red;
        z_r = c_z * red;
        x_r = c_x * red;
        bottom_g = c_bottom * green;
        z_g = c_z * green;
        x_g = c_x * green;
        bottom_b = c_bottom * blue;
        z_b = c_z * blue;
        x_b = c_x * blue;
    }

    const own = self.brightness(b, x, y, z);
    var light: f32 = undefined;
    if (self.render_all_faces or self.sideVisible(b, x, y -% 1, z, 0)) {
        light = self.brightness(b, x, y -% 1, z);
        t.setColorOpaque_F(bottom_r * light, bottom_g * light, bottom_b * light);
        self.renderBottomFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 0));
        rendered = true;
    }

    if (self.render_all_faces or self.sideVisible(b, x, y +% 1, z, 1)) {
        light = self.brightness(b, x, y +% 1, z);
        if (b.max_y != 1.0 and !isLiquid(b)) light = own;

        t.setColorOpaque_F(top_r * light, top_g * light, top_b * light);
        self.renderTopFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 1));
        rendered = true;
    }

    var tex: i32 = undefined;
    if (self.render_all_faces or self.sideVisible(b, x, y, z -% 1, 2)) {
        light = self.brightness(b, x, y, z -% 1);
        if (b.min_z > 0.0) light = own;

        t.setColorOpaque_F(z_r * light, z_g * light, z_b * light);
        tex = self.texture(b, x, y, z, 2);
        self.renderEastFace(b, d(x), d(y), d(z), tex);
        if (fancy_grass and tex == 3 and self.override_block_texture < 0) {
            t.setColorOpaque_F(z_r * light * red, z_g * light * green, z_b * light * blue);
            self.renderEastFace(b, d(x), d(y), d(z), 38);
        }

        rendered = true;
    }

    if (self.render_all_faces or self.sideVisible(b, x, y, z +% 1, 3)) {
        light = self.brightness(b, x, y, z +% 1);
        if (b.max_z < 1.0) light = own;

        t.setColorOpaque_F(z_r * light, z_g * light, z_b * light);
        tex = self.texture(b, x, y, z, 3);
        self.renderWestFace(b, d(x), d(y), d(z), tex);
        if (fancy_grass and tex == 3 and self.override_block_texture < 0) {
            t.setColorOpaque_F(z_r * light * red, z_g * light * green, z_b * light * blue);
            self.renderWestFace(b, d(x), d(y), d(z), 38);
        }

        rendered = true;
    }

    if (self.render_all_faces or self.sideVisible(b, x -% 1, y, z, 4)) {
        light = self.brightness(b, x -% 1, y, z);
        if (b.min_x > 0.0) light = own;

        t.setColorOpaque_F(x_r * light, x_g * light, x_b * light);
        tex = self.texture(b, x, y, z, 4);
        self.renderNorthFace(b, d(x), d(y), d(z), tex);
        if (fancy_grass and tex == 3 and self.override_block_texture < 0) {
            t.setColorOpaque_F(x_r * light * red, x_g * light * green, x_b * light * blue);
            self.renderNorthFace(b, d(x), d(y), d(z), 38);
        }

        rendered = true;
    }

    if (self.render_all_faces or self.sideVisible(b, x +% 1, y, z, 5)) {
        light = self.brightness(b, x +% 1, y, z);
        if (b.max_x < 1.0) light = own;

        t.setColorOpaque_F(x_r * light, x_g * light, x_b * light);
        tex = self.texture(b, x, y, z, 5);
        self.renderSouthFace(b, d(x), d(y), d(z), tex);
        if (fancy_grass and tex == 3 and self.override_block_texture < 0) {
            t.setColorOpaque_F(x_r * light * red, x_g * light * green, x_b * light * blue);
            self.renderSouthFace(b, d(x), d(y), d(z), 38);
        }

        rendered = true;
    }

    return rendered;
}

/// java: RenderBlocks.renderBlockCactus(LBlock;III)Z
pub fn renderBlockCactus(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) bool {
    const c = anaglyph(colorChannels(self.colorMultiplier(b, x, y, z)));
    return self.func_1230_b(b, x, y, z, c[0], c[1], c[2]);
}

/// java: RenderBlocks.func_1230_b(LBlock;IIIFFF)Z
pub fn func_1230_b(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32, red: f32, green: f32, blue: f32) bool {
    const t = &Tessellator.instance;
    var rendered = false;
    const c_bottom: f32 = 0.5;
    const c_top: f32 = 1.0;
    const c_z: f32 = 0.8;
    const c_x: f32 = 0.6;
    const inset: f32 = 1.0 / 16.0;
    const own = self.brightness(b, x, y, z);
    var light: f32 = undefined;
    if (self.render_all_faces or self.sideVisible(b, x, y -% 1, z, 0)) {
        light = self.brightness(b, x, y -% 1, z);
        t.setColorOpaque_F(c_bottom * red * light, c_bottom * green * light, c_bottom * blue * light);
        self.renderBottomFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 0));
        rendered = true;
    }

    if (self.render_all_faces or self.sideVisible(b, x, y +% 1, z, 1)) {
        light = self.brightness(b, x, y +% 1, z);
        if (b.max_y != 1.0 and !isLiquid(b)) light = own;

        t.setColorOpaque_F(c_top * red * light, c_top * green * light, c_top * blue * light);
        self.renderTopFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 1));
        rendered = true;
    }

    if (self.render_all_faces or self.sideVisible(b, x, y, z -% 1, 2)) {
        light = self.brightness(b, x, y, z -% 1);
        if (b.min_z > 0.0) light = own;

        t.setColorOpaque_F(c_z * red * light, c_z * green * light, c_z * blue * light);
        t.setTranslationF(0.0, 0.0, inset);
        self.renderEastFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 2));
        t.setTranslationF(0.0, 0.0, -inset);
        rendered = true;
    }

    if (self.render_all_faces or self.sideVisible(b, x, y, z +% 1, 3)) {
        light = self.brightness(b, x, y, z +% 1);
        if (b.max_z < 1.0) light = own;

        t.setColorOpaque_F(c_z * red * light, c_z * green * light, c_z * blue * light);
        t.setTranslationF(0.0, 0.0, -inset);
        self.renderWestFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 3));
        t.setTranslationF(0.0, 0.0, inset);
        rendered = true;
    }

    if (self.render_all_faces or self.sideVisible(b, x -% 1, y, z, 4)) {
        light = self.brightness(b, x -% 1, y, z);
        if (b.min_x > 0.0) light = own;

        t.setColorOpaque_F(c_x * red * light, c_x * green * light, c_x * blue * light);
        t.setTranslationF(inset, 0.0, 0.0);
        self.renderNorthFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 4));
        t.setTranslationF(-inset, 0.0, 0.0);
        rendered = true;
    }

    if (self.render_all_faces or self.sideVisible(b, x +% 1, y, z, 5)) {
        light = self.brightness(b, x +% 1, y, z);
        if (b.max_x < 1.0) light = own;

        t.setColorOpaque_F(c_x * red * light, c_x * green * light, c_x * blue * light);
        t.setTranslationF(-inset, 0.0, 0.0);
        self.renderSouthFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 5));
        t.setTranslationF(inset, 0.0, 0.0);
        rendered = true;
    }

    return rendered;
}

/// java: RenderBlocks.renderBlockFence(LBlock;III)Z
pub fn renderBlockFence(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) bool {
    var rendered = false;
    var lo: f32 = 6.0 / 16.0;
    var hi: f32 = 10.0 / 16.0;
    b.setBlockBounds(lo, 0.0, lo, hi, 1.0, hi);
    _ = self.renderStandardBlock(b, x, y, z);
    rendered = true;
    var along_x = false;
    var along_z = false;
    if (self.blockId(x -% 1, y, z) == b.block_id or self.blockId(x +% 1, y, z) == b.block_id) along_x = true;
    if (self.blockId(x, y, z -% 1) == b.block_id or self.blockId(x, y, z +% 1) == b.block_id) along_z = true;

    const west = self.blockId(x -% 1, y, z) == b.block_id;
    const east = self.blockId(x +% 1, y, z) == b.block_id;
    const north = self.blockId(x, y, z -% 1) == b.block_id;
    const south = self.blockId(x, y, z +% 1) == b.block_id;
    if (!along_x and !along_z) along_x = true;

    lo = 7.0 / 16.0;
    hi = 9.0 / 16.0;
    var y0: f32 = 12.0 / 16.0;
    var y1: f32 = 15.0 / 16.0;
    const x0: f32 = if (west) 0.0 else lo;
    const x1: f32 = if (east) 1.0 else hi;
    const z0: f32 = if (north) 0.0 else lo;
    const z1: f32 = if (south) 1.0 else hi;
    if (along_x) {
        b.setBlockBounds(x0, y0, lo, x1, y1, hi);
        _ = self.renderStandardBlock(b, x, y, z);
        rendered = true;
    }

    if (along_z) {
        b.setBlockBounds(lo, y0, z0, hi, y1, z1);
        _ = self.renderStandardBlock(b, x, y, z);
        rendered = true;
    }

    y0 = 6.0 / 16.0;
    y1 = 9.0 / 16.0;
    if (along_x) {
        b.setBlockBounds(x0, y0, lo, x1, y1, hi);
        _ = self.renderStandardBlock(b, x, y, z);
        rendered = true;
    }

    if (along_z) {
        b.setBlockBounds(lo, y0, z0, hi, y1, z1);
        _ = self.renderStandardBlock(b, x, y, z);
        rendered = true;
    }

    b.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 1.0);
    return rendered;
}

fn renderBox(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32, box: [6]f32) void {
    b.setBlockBounds(box[0], box[1], box[2], box[3], box[4], box[5]);
    _ = self.renderStandardBlock(b, x, y, z);
}

/// java: RenderBlocks.renderBlockStairs(LBlock;III)Z
pub fn renderBlockStairs(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) bool {
    var rendered = false;
    const meta = self.metadata(x, y, z);
    switch (meta) {
        0 => {
            self.renderBox(b, x, y, z, .{ 0.0, 0.0, 0.0, 0.5, 0.5, 1.0 });
            self.renderBox(b, x, y, z, .{ 0.5, 0.0, 0.0, 1.0, 1.0, 1.0 });
            rendered = true;
        },
        1 => {
            self.renderBox(b, x, y, z, .{ 0.0, 0.0, 0.0, 0.5, 1.0, 1.0 });
            self.renderBox(b, x, y, z, .{ 0.5, 0.0, 0.0, 1.0, 0.5, 1.0 });
            rendered = true;
        },
        2 => {
            self.renderBox(b, x, y, z, .{ 0.0, 0.0, 0.0, 1.0, 0.5, 0.5 });
            self.renderBox(b, x, y, z, .{ 0.0, 0.0, 0.5, 1.0, 1.0, 1.0 });
            rendered = true;
        },
        3 => {
            self.renderBox(b, x, y, z, .{ 0.0, 0.0, 0.0, 1.0, 1.0, 0.5 });
            self.renderBox(b, x, y, z, .{ 0.0, 0.0, 0.5, 1.0, 0.5, 1.0 });
            rendered = true;
        },
        else => {},
    }

    b.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 1.0);
    return rendered;
}

/// java: RenderBlocks.renderBlockDoor(LBlock;III)Z
pub fn renderBlockDoor(self: *RenderBlocks, b: *Block, x: i32, y: i32, z: i32) bool {
    const t = &Tessellator.instance;
    var rendered = false;
    const c_bottom: f32 = 0.5;
    const c_top: f32 = 1.0;
    const c_z: f32 = 0.8;
    const c_x: f32 = 0.6;
    const own = self.brightness(b, x, y, z);
    var light = self.brightness(b, x, y -% 1, z);
    if (b.min_y > 0.0) light = own;
    if (Block.lightValue[@intCast(b.block_id)] > 0) light = 1.0;

    t.setColorOpaque_F(c_bottom * light, c_bottom * light, c_bottom * light);
    self.renderBottomFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 0));
    rendered = true;
    light = self.brightness(b, x, y +% 1, z);
    if (b.max_y < 1.0) light = own;
    if (Block.lightValue[@intCast(b.block_id)] > 0) light = 1.0;

    t.setColorOpaque_F(c_top * light, c_top * light, c_top * light);
    self.renderTopFace(b, d(x), d(y), d(z), self.texture(b, x, y, z, 1));
    rendered = true;
    light = self.brightness(b, x, y, z -% 1);
    if (b.min_z > 0.0) light = own;
    if (Block.lightValue[@intCast(b.block_id)] > 0) light = 1.0;

    t.setColorOpaque_F(c_z * light, c_z * light, c_z * light);
    var tex = self.texture(b, x, y, z, 2);
    if (tex < 0) {
        self.flip_texture = true;
        tex = -%tex;
    }

    self.renderEastFace(b, d(x), d(y), d(z), tex);
    rendered = true;
    self.flip_texture = false;
    light = self.brightness(b, x, y, z +% 1);
    if (b.max_z < 1.0) light = own;
    if (Block.lightValue[@intCast(b.block_id)] > 0) light = 1.0;

    t.setColorOpaque_F(c_z * light, c_z * light, c_z * light);
    tex = self.texture(b, x, y, z, 3);
    if (tex < 0) {
        self.flip_texture = true;
        tex = -%tex;
    }

    self.renderWestFace(b, d(x), d(y), d(z), tex);
    rendered = true;
    self.flip_texture = false;
    light = self.brightness(b, x -% 1, y, z);
    if (b.min_x > 0.0) light = own;
    if (Block.lightValue[@intCast(b.block_id)] > 0) light = 1.0;

    t.setColorOpaque_F(c_x * light, c_x * light, c_x * light);
    tex = self.texture(b, x, y, z, 4);
    if (tex < 0) {
        self.flip_texture = true;
        tex = -%tex;
    }

    self.renderNorthFace(b, d(x), d(y), d(z), tex);
    rendered = true;
    self.flip_texture = false;
    light = self.brightness(b, x +% 1, y, z);
    if (b.max_x < 1.0) light = own;
    if (Block.lightValue[@intCast(b.block_id)] > 0) light = 1.0;

    t.setColorOpaque_F(c_x * light, c_x * light, c_x * light);
    tex = self.texture(b, x, y, z, 5);
    if (tex < 0) {
        self.flip_texture = true;
        tex = -%tex;
    }

    self.renderSouthFace(b, d(x), d(y), d(z), tex);
    rendered = true;
    self.flip_texture = false;
    return rendered;
}

const Corner = struct { x: f64, y: f64, z: f64, u: f64, v: f64 };

fn emitFace(self: *const RenderBlocks, corners: [4]Corner) void {
    const t = &Tessellator.instance;
    const colors = [4][3]f32{
        .{ self.color_red_top_left, self.color_green_top_left, self.color_blue_top_left },
        .{ self.color_red_bottom_left, self.color_green_bottom_left, self.color_blue_bottom_left },
        .{ self.color_red_bottom_right, self.color_green_bottom_right, self.color_blue_bottom_right },
        .{ self.color_red_top_right, self.color_green_top_right, self.color_blue_top_right },
    };
    for (corners, colors) |c, color| {
        if (self.enable_ao) t.setColorOpaque_F(color[0], color[1], color[2]);
        t.addVertexWithUV(c.x, c.y, c.z, c.u, c.v);
    }
}

/// java: RenderBlocks.renderBottomFace(LBlock;DDDI)V
pub fn renderBottomFace(self: *RenderBlocks, b: *Block, x: f64, y: f64, z: f64, tex_in: i32) void {
    var tex = tex_in;
    if (self.override_block_texture >= 0) tex = self.override_block_texture;

    const tu = int.ishl(tex & 15, 4);
    const tv = tex & 240;
    var var12 = (d(tu) + b.min_x * 16.0) / 256.0;
    var var14 = (d(tu) + b.max_x * 16.0 - 0.01) / 256.0;
    var var16 = (d(tv) + b.min_z * 16.0) / 256.0;
    var var18 = (d(tv) + b.max_z * 16.0 - 0.01) / 256.0;
    if (b.min_x < 0.0 or b.max_x > 1.0) {
        var12 = dd((f(tu) + 0.0) / 256.0);
        var14 = dd((f(tu) + 15.99) / 256.0);
    }

    if (b.min_z < 0.0 or b.max_z > 1.0) {
        var16 = dd((f(tv) + 0.0) / 256.0);
        var18 = dd((f(tv) + 15.99) / 256.0);
    }

    var var20 = var14;
    var var22 = var12;
    var var24 = var16;
    var var26 = var18;
    switch (self.field_31082_l) {
        2 => {
            var12 = (d(tu) + b.min_z * 16.0) / 256.0;
            var16 = (d(tv +% 16) - b.max_x * 16.0) / 256.0;
            var14 = (d(tu) + b.max_z * 16.0) / 256.0;
            var18 = (d(tv +% 16) - b.min_x * 16.0) / 256.0;
            var24 = var16;
            var26 = var18;
            var20 = var12;
            var22 = var14;
            var16 = var18;
            var18 = var24;
        },
        1 => {
            var12 = (d(tu +% 16) - b.max_z * 16.0) / 256.0;
            var16 = (d(tv) + b.min_x * 16.0) / 256.0;
            var14 = (d(tu +% 16) - b.min_z * 16.0) / 256.0;
            var18 = (d(tv) + b.max_x * 16.0) / 256.0;
            var20 = var14;
            var22 = var12;
            var12 = var14;
            var14 = var22;
            var24 = var18;
            var26 = var16;
        },
        3 => {
            var12 = (d(tu +% 16) - b.min_x * 16.0) / 256.0;
            var14 = (d(tu +% 16) - b.max_x * 16.0 - 0.01) / 256.0;
            var16 = (d(tv +% 16) - b.min_z * 16.0) / 256.0;
            var18 = (d(tv +% 16) - b.max_z * 16.0 - 0.01) / 256.0;
            var20 = var14;
            var22 = var12;
            var24 = var16;
            var26 = var18;
        },
        else => {},
    }

    const x0 = x + b.min_x;
    const x1 = x + b.max_x;
    const y0 = y + b.min_y;
    const z0 = z + b.min_z;
    const z1 = z + b.max_z;
    self.emitFace(.{
        .{ .x = x0, .y = y0, .z = z1, .u = var22, .v = var26 },
        .{ .x = x0, .y = y0, .z = z0, .u = var12, .v = var16 },
        .{ .x = x1, .y = y0, .z = z0, .u = var20, .v = var24 },
        .{ .x = x1, .y = y0, .z = z1, .u = var14, .v = var18 },
    });
}

/// java: RenderBlocks.renderTopFace(LBlock;DDDI)V
pub fn renderTopFace(self: *RenderBlocks, b: *Block, x: f64, y: f64, z: f64, tex_in: i32) void {
    var tex = tex_in;
    if (self.override_block_texture >= 0) tex = self.override_block_texture;

    const tu = int.ishl(tex & 15, 4);
    const tv = tex & 240;
    var var12 = (d(tu) + b.min_x * 16.0) / 256.0;
    var var14 = (d(tu) + b.max_x * 16.0 - 0.01) / 256.0;
    var var16 = (d(tv) + b.min_z * 16.0) / 256.0;
    var var18 = (d(tv) + b.max_z * 16.0 - 0.01) / 256.0;
    if (b.min_x < 0.0 or b.max_x > 1.0) {
        var12 = dd((f(tu) + 0.0) / 256.0);
        var14 = dd((f(tu) + 15.99) / 256.0);
    }

    if (b.min_z < 0.0 or b.max_z > 1.0) {
        var16 = dd((f(tv) + 0.0) / 256.0);
        var18 = dd((f(tv) + 15.99) / 256.0);
    }

    var var20 = var14;
    var var22 = var12;
    var var24 = var16;
    var var26 = var18;
    switch (self.field_31083_k) {
        1 => {
            var12 = (d(tu) + b.min_z * 16.0) / 256.0;
            var16 = (d(tv +% 16) - b.max_x * 16.0) / 256.0;
            var14 = (d(tu) + b.max_z * 16.0) / 256.0;
            var18 = (d(tv +% 16) - b.min_x * 16.0) / 256.0;
            var24 = var16;
            var26 = var18;
            var20 = var12;
            var22 = var14;
            var16 = var18;
            var18 = var24;
        },
        2 => {
            var12 = (d(tu +% 16) - b.max_z * 16.0) / 256.0;
            var16 = (d(tv) + b.min_x * 16.0) / 256.0;
            var14 = (d(tu +% 16) - b.min_z * 16.0) / 256.0;
            var18 = (d(tv) + b.max_x * 16.0) / 256.0;
            var20 = var14;
            var22 = var12;
            var12 = var14;
            var14 = var22;
            var24 = var18;
            var26 = var16;
        },
        3 => {
            var12 = (d(tu +% 16) - b.min_x * 16.0) / 256.0;
            var14 = (d(tu +% 16) - b.max_x * 16.0 - 0.01) / 256.0;
            var16 = (d(tv +% 16) - b.min_z * 16.0) / 256.0;
            var18 = (d(tv +% 16) - b.max_z * 16.0 - 0.01) / 256.0;
            var20 = var14;
            var22 = var12;
            var24 = var16;
            var26 = var18;
        },
        else => {},
    }

    const x0 = x + b.min_x;
    const x1 = x + b.max_x;
    const y1 = y + b.max_y;
    const z0 = z + b.min_z;
    const z1 = z + b.max_z;
    self.emitFace(.{
        .{ .x = x1, .y = y1, .z = z1, .u = var14, .v = var18 },
        .{ .x = x1, .y = y1, .z = z0, .u = var20, .v = var24 },
        .{ .x = x0, .y = y1, .z = z0, .u = var12, .v = var16 },
        .{ .x = x0, .y = y1, .z = z1, .u = var22, .v = var26 },
    });
}

/// java: RenderBlocks.renderEastFace(LBlock;DDDI)V
pub fn renderEastFace(self: *RenderBlocks, b: *Block, x: f64, y: f64, z: f64, tex_in: i32) void {
    var tex = tex_in;
    if (self.override_block_texture >= 0) tex = self.override_block_texture;

    const tu = int.ishl(tex & 15, 4);
    const tv = tex & 240;
    var var12 = (d(tu) + b.min_x * 16.0) / 256.0;
    var var14 = (d(tu) + b.max_x * 16.0 - 0.01) / 256.0;
    var var16 = (d(tv +% 16) - b.max_y * 16.0) / 256.0;
    var var18 = (d(tv +% 16) - b.min_y * 16.0 - 0.01) / 256.0;
    if (self.flip_texture) {
        const swap = var12;
        var12 = var14;
        var14 = swap;
    }

    if (b.min_x < 0.0 or b.max_x > 1.0) {
        var12 = dd((f(tu) + 0.0) / 256.0);
        var14 = dd((f(tu) + 15.99) / 256.0);
    }

    if (b.min_y < 0.0 or b.max_y > 1.0) {
        var16 = dd((f(tv) + 0.0) / 256.0);
        var18 = dd((f(tv) + 15.99) / 256.0);
    }

    var var20 = var14;
    var var22 = var12;
    var var24 = var16;
    var var26 = var18;
    switch (self.field_31087_g) {
        2 => {
            var12 = (d(tu) + b.min_y * 16.0) / 256.0;
            var16 = (d(tv +% 16) - b.min_x * 16.0) / 256.0;
            var14 = (d(tu) + b.max_y * 16.0) / 256.0;
            var18 = (d(tv +% 16) - b.max_x * 16.0) / 256.0;
            var24 = var16;
            var26 = var18;
            var20 = var12;
            var22 = var14;
            var16 = var18;
            var18 = var24;
        },
        1 => {
            var12 = (d(tu +% 16) - b.max_y * 16.0) / 256.0;
            var16 = (d(tv) + b.max_x * 16.0) / 256.0;
            var14 = (d(tu +% 16) - b.min_y * 16.0) / 256.0;
            var18 = (d(tv) + b.min_x * 16.0) / 256.0;
            var20 = var14;
            var22 = var12;
            var12 = var14;
            var14 = var22;
            var24 = var18;
            var26 = var16;
        },
        3 => {
            var12 = (d(tu +% 16) - b.min_x * 16.0) / 256.0;
            var14 = (d(tu +% 16) - b.max_x * 16.0 - 0.01) / 256.0;
            var16 = (d(tv) + b.max_y * 16.0) / 256.0;
            var18 = (d(tv) + b.min_y * 16.0 - 0.01) / 256.0;
            var20 = var14;
            var22 = var12;
            var24 = var16;
            var26 = var18;
        },
        else => {},
    }

    const x0 = x + b.min_x;
    const x1 = x + b.max_x;
    const y0 = y + b.min_y;
    const y1 = y + b.max_y;
    const z0 = z + b.min_z;
    self.emitFace(.{
        .{ .x = x0, .y = y1, .z = z0, .u = var20, .v = var24 },
        .{ .x = x1, .y = y1, .z = z0, .u = var12, .v = var16 },
        .{ .x = x1, .y = y0, .z = z0, .u = var22, .v = var26 },
        .{ .x = x0, .y = y0, .z = z0, .u = var14, .v = var18 },
    });
}

/// java: RenderBlocks.renderWestFace(LBlock;DDDI)V
pub fn renderWestFace(self: *RenderBlocks, b: *Block, x: f64, y: f64, z: f64, tex_in: i32) void {
    var tex = tex_in;
    if (self.override_block_texture >= 0) tex = self.override_block_texture;

    const tu = int.ishl(tex & 15, 4);
    const tv = tex & 240;
    var var12 = (d(tu) + b.min_x * 16.0) / 256.0;
    var var14 = (d(tu) + b.max_x * 16.0 - 0.01) / 256.0;
    var var16 = (d(tv +% 16) - b.max_y * 16.0) / 256.0;
    var var18 = (d(tv +% 16) - b.min_y * 16.0 - 0.01) / 256.0;
    if (self.flip_texture) {
        const swap = var12;
        var12 = var14;
        var14 = swap;
    }

    if (b.min_x < 0.0 or b.max_x > 1.0) {
        var12 = dd((f(tu) + 0.0) / 256.0);
        var14 = dd((f(tu) + 15.99) / 256.0);
    }

    if (b.min_y < 0.0 or b.max_y > 1.0) {
        var16 = dd((f(tv) + 0.0) / 256.0);
        var18 = dd((f(tv) + 15.99) / 256.0);
    }

    var var20 = var14;
    var var22 = var12;
    var var24 = var16;
    var var26 = var18;
    switch (self.field_31086_h) {
        1 => {
            var12 = (d(tu) + b.min_y * 16.0) / 256.0;
            var18 = (d(tv +% 16) - b.min_x * 16.0) / 256.0;
            var14 = (d(tu) + b.max_y * 16.0) / 256.0;
            var16 = (d(tv +% 16) - b.max_x * 16.0) / 256.0;
            var24 = var16;
            var26 = var18;
            var20 = var12;
            var22 = var14;
            var16 = var18;
            var18 = var24;
        },
        2 => {
            var12 = (d(tu +% 16) - b.max_y * 16.0) / 256.0;
            var16 = (d(tv) + b.min_x * 16.0) / 256.0;
            var14 = (d(tu +% 16) - b.min_y * 16.0) / 256.0;
            var18 = (d(tv) + b.max_x * 16.0) / 256.0;
            var20 = var14;
            var22 = var12;
            var12 = var14;
            var14 = var22;
            var24 = var18;
            var26 = var16;
        },
        3 => {
            var12 = (d(tu +% 16) - b.min_x * 16.0) / 256.0;
            var14 = (d(tu +% 16) - b.max_x * 16.0 - 0.01) / 256.0;
            var16 = (d(tv) + b.max_y * 16.0) / 256.0;
            var18 = (d(tv) + b.min_y * 16.0 - 0.01) / 256.0;
            var20 = var14;
            var22 = var12;
            var24 = var16;
            var26 = var18;
        },
        else => {},
    }

    const x0 = x + b.min_x;
    const x1 = x + b.max_x;
    const y0 = y + b.min_y;
    const y1 = y + b.max_y;
    const z1 = z + b.max_z;
    self.emitFace(.{
        .{ .x = x0, .y = y1, .z = z1, .u = var12, .v = var16 },
        .{ .x = x0, .y = y0, .z = z1, .u = var22, .v = var26 },
        .{ .x = x1, .y = y0, .z = z1, .u = var14, .v = var18 },
        .{ .x = x1, .y = y1, .z = z1, .u = var20, .v = var24 },
    });
}

/// java: RenderBlocks.renderNorthFace(LBlock;DDDI)V
pub fn renderNorthFace(self: *RenderBlocks, b: *Block, x: f64, y: f64, z: f64, tex_in: i32) void {
    var tex = tex_in;
    if (self.override_block_texture >= 0) tex = self.override_block_texture;

    const tu = int.ishl(tex & 15, 4);
    const tv = tex & 240;
    var var12 = (d(tu) + b.min_z * 16.0) / 256.0;
    var var14 = (d(tu) + b.max_z * 16.0 - 0.01) / 256.0;
    var var16 = (d(tv +% 16) - b.max_y * 16.0) / 256.0;
    var var18 = (d(tv +% 16) - b.min_y * 16.0 - 0.01) / 256.0;
    if (self.flip_texture) {
        const swap = var12;
        var12 = var14;
        var14 = swap;
    }

    if (b.min_z < 0.0 or b.max_z > 1.0) {
        var12 = dd((f(tu) + 0.0) / 256.0);
        var14 = dd((f(tu) + 15.99) / 256.0);
    }

    if (b.min_y < 0.0 or b.max_y > 1.0) {
        var16 = dd((f(tv) + 0.0) / 256.0);
        var18 = dd((f(tv) + 15.99) / 256.0);
    }

    var var20 = var14;
    var var22 = var12;
    var var24 = var16;
    var var26 = var18;
    switch (self.field_31084_j) {
        1 => {
            var12 = (d(tu) + b.min_y * 16.0) / 256.0;
            var16 = (d(tv +% 16) - b.max_z * 16.0) / 256.0;
            var14 = (d(tu) + b.max_y * 16.0) / 256.0;
            var18 = (d(tv +% 16) - b.min_z * 16.0) / 256.0;
            var24 = var16;
            var26 = var18;
            var20 = var12;
            var22 = var14;
            var16 = var18;
            var18 = var24;
        },
        2 => {
            var12 = (d(tu +% 16) - b.max_y * 16.0) / 256.0;
            var16 = (d(tv) + b.min_z * 16.0) / 256.0;
            var14 = (d(tu +% 16) - b.min_y * 16.0) / 256.0;
            var18 = (d(tv) + b.max_z * 16.0) / 256.0;
            var20 = var14;
            var22 = var12;
            var12 = var14;
            var14 = var22;
            var24 = var18;
            var26 = var16;
        },
        3 => {
            var12 = (d(tu +% 16) - b.min_z * 16.0) / 256.0;
            var14 = (d(tu +% 16) - b.max_z * 16.0 - 0.01) / 256.0;
            var16 = (d(tv) + b.max_y * 16.0) / 256.0;
            var18 = (d(tv) + b.min_y * 16.0 - 0.01) / 256.0;
            var20 = var14;
            var22 = var12;
            var24 = var16;
            var26 = var18;
        },
        else => {},
    }

    const x0 = x + b.min_x;
    const y0 = y + b.min_y;
    const y1 = y + b.max_y;
    const z0 = z + b.min_z;
    const z1 = z + b.max_z;
    self.emitFace(.{
        .{ .x = x0, .y = y1, .z = z1, .u = var20, .v = var24 },
        .{ .x = x0, .y = y1, .z = z0, .u = var12, .v = var16 },
        .{ .x = x0, .y = y0, .z = z0, .u = var22, .v = var26 },
        .{ .x = x0, .y = y0, .z = z1, .u = var14, .v = var18 },
    });
}

/// java: RenderBlocks.renderSouthFace(LBlock;DDDI)V
pub fn renderSouthFace(self: *RenderBlocks, b: *Block, x: f64, y: f64, z: f64, tex_in: i32) void {
    var tex = tex_in;
    if (self.override_block_texture >= 0) tex = self.override_block_texture;

    const tu = int.ishl(tex & 15, 4);
    const tv = tex & 240;
    var var12 = (d(tu) + b.min_z * 16.0) / 256.0;
    var var14 = (d(tu) + b.max_z * 16.0 - 0.01) / 256.0;
    var var16 = (d(tv +% 16) - b.max_y * 16.0) / 256.0;
    var var18 = (d(tv +% 16) - b.min_y * 16.0 - 0.01) / 256.0;
    if (self.flip_texture) {
        const swap = var12;
        var12 = var14;
        var14 = swap;
    }

    if (b.min_z < 0.0 or b.max_z > 1.0) {
        var12 = dd((f(tu) + 0.0) / 256.0);
        var14 = dd((f(tu) + 15.99) / 256.0);
    }

    if (b.min_y < 0.0 or b.max_y > 1.0) {
        var16 = dd((f(tv) + 0.0) / 256.0);
        var18 = dd((f(tv) + 15.99) / 256.0);
    }

    var var20 = var14;
    var var22 = var12;
    var var24 = var16;
    var var26 = var18;
    switch (self.field_31085_i) {
        2 => {
            var12 = (d(tu) + b.min_y * 16.0) / 256.0;
            var16 = (d(tv +% 16) - b.min_z * 16.0) / 256.0;
            var14 = (d(tu) + b.max_y * 16.0) / 256.0;
            var18 = (d(tv +% 16) - b.max_z * 16.0) / 256.0;
            var24 = var16;
            var26 = var18;
            var20 = var12;
            var22 = var14;
            var16 = var18;
            var18 = var24;
        },
        1 => {
            var12 = (d(tu +% 16) - b.max_y * 16.0) / 256.0;
            var16 = (d(tv) + b.max_z * 16.0) / 256.0;
            var14 = (d(tu +% 16) - b.min_y * 16.0) / 256.0;
            var18 = (d(tv) + b.min_z * 16.0) / 256.0;
            var20 = var14;
            var22 = var12;
            var12 = var14;
            var14 = var22;
            var24 = var18;
            var26 = var16;
        },
        3 => {
            var12 = (d(tu +% 16) - b.min_z * 16.0) / 256.0;
            var14 = (d(tu +% 16) - b.max_z * 16.0 - 0.01) / 256.0;
            var16 = (d(tv) + b.max_y * 16.0) / 256.0;
            var18 = (d(tv) + b.min_y * 16.0 - 0.01) / 256.0;
            var20 = var14;
            var22 = var12;
            var24 = var16;
            var26 = var18;
        },
        else => {},
    }

    const x1 = x + b.max_x;
    const y0 = y + b.min_y;
    const y1 = y + b.max_y;
    const z0 = z + b.min_z;
    const z1 = z + b.max_z;
    self.emitFace(.{
        .{ .x = x1, .y = y0, .z = z1, .u = var22, .v = var26 },
        .{ .x = x1, .y = y0, .z = z0, .u = var14, .v = var18 },
        .{ .x = x1, .y = y1, .z = z0, .u = var20, .v = var24 },
        .{ .x = x1, .y = y1, .z = z1, .u = var12, .v = var16 },
    });
}

fn inventoryFace(self: *RenderBlocks, b: *Block, face: i32, tex: i32) void {
    const t = &Tessellator.instance;
    switch (face) {
        0 => self.renderBottomFace(b, 0.0, 0.0, 0.0, tex),
        1 => self.renderTopFace(b, 0.0, 0.0, 0.0, tex),
        2 => self.renderEastFace(b, 0.0, 0.0, 0.0, tex),
        3 => self.renderWestFace(b, 0.0, 0.0, 0.0, tex),
        4 => self.renderNorthFace(b, 0.0, 0.0, 0.0, tex),
        else => self.renderSouthFace(b, 0.0, 0.0, 0.0, tex),
    }
    t.draw();
}

fn startFace(face: usize) void {
    const normals = [6][3]f32{ .{ 0.0, -1.0, 0.0 }, .{ 0.0, 1.0, 0.0 }, .{ 0.0, 0.0, -1.0 }, .{ 0.0, 0.0, 1.0 }, .{ -1.0, 0.0, 0.0 }, .{ 1.0, 0.0, 0.0 } };
    const t = &Tessellator.instance;
    t.startDrawingQuads();
    t.setNormal(normals[face][0], normals[face][1], normals[face][2]);
}

fn inventoryCube(self: *RenderBlocks, b: *Block) void {
    GL11.glTranslatef(-0.5, -0.5, -0.5);
    var face: i32 = 0;
    while (face < 6) : (face += 1) {
        startFace(@intCast(face));
        self.inventoryFace(b, face, textureFromSide(b, face));
    }
    GL11.glTranslatef(0.5, 0.5, 0.5);
}

/// java: RenderBlocks.renderBlockOnInventory(LBlock;IF)V
pub fn renderBlockOnInventory(self: *RenderBlocks, b: *Block, meta_in: i32, shade: f32) void {
    var meta = meta_in;
    const t = &Tessellator.instance;
    if (self.field_31088_b) {
        const c = colorChannels(oop.virtual(Block, "getRenderColor", b, .{meta}));
        GL11.glColor4f(c[0] * shade, c[1] * shade, c[2] * shade, 1.0);
    }

    const render_type = oop.virtual(Block, "getRenderType", b, .{});
    if (render_type != 0 and render_type != 16) {
        switch (render_type) {
            1 => {
                startFace(0);
                self.renderCrossedSquares(b, meta, -0.5, -0.5, -0.5);
                t.draw();
            },
            13 => {
                oop.virtual(Block, "setBlockBoundsForItemRender", b, .{});
                GL11.glTranslatef(-0.5, -0.5, -0.5);
                const inset: f32 = 1.0 / 16.0;
                const shifts = [6][3]f32{ .{ 0.0, 0.0, 0.0 }, .{ 0.0, 0.0, 0.0 }, .{ 0.0, 0.0, inset }, .{ 0.0, 0.0, -inset }, .{ inset, 0.0, 0.0 }, .{ -inset, 0.0, 0.0 } };
                var face: i32 = 0;
                while (face < 6) : (face += 1) {
                    const i: usize = @intCast(face);
                    const s = shifts[i];
                    startFace(i);
                    if (face >= 2) t.setTranslationF(s[0], s[1], s[2]);
                    const tex = textureFromSide(b, face);
                    switch (face) {
                        0 => self.renderBottomFace(b, 0.0, 0.0, 0.0, tex),
                        1 => self.renderTopFace(b, 0.0, 0.0, 0.0, tex),
                        2 => self.renderEastFace(b, 0.0, 0.0, 0.0, tex),
                        3 => self.renderWestFace(b, 0.0, 0.0, 0.0, tex),
                        4 => self.renderNorthFace(b, 0.0, 0.0, 0.0, tex),
                        else => self.renderSouthFace(b, 0.0, 0.0, 0.0, tex),
                    }
                    // Java passes 0.0F literals for the two other axes, not negated zeros.
                    if (face >= 2) t.setTranslationF(if (s[0] != 0.0) -s[0] else 0.0, 0.0, if (s[2] != 0.0) -s[2] else 0.0);
                    t.draw();
                }
                GL11.glTranslatef(0.5, 0.5, 0.5);
            },
            6 => {
                startFace(0);
                self.func_1245_b(b, meta, -0.5, -0.5, -0.5);
                t.draw();
            },
            2 => {
                startFace(0);
                self.renderTorchAtAngle(b, -0.5, -0.5, -0.5, 0.0, 0.0);
                t.draw();
            },
            10 => {
                var i: i32 = 0;
                while (i < 2) : (i += 1) {
                    if (i == 0) b.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 0.5);
                    if (i == 1) b.setBlockBounds(0.0, 0.0, 0.5, 1.0, 0.5, 1.0);

                    self.inventoryCube(b);
                }
            },
            11 => {
                var i: i32 = 0;
                while (i < 4) : (i += 1) {
                    var r: f32 = 2.0 / 16.0;
                    const half: f32 = 0.5;
                    const one: f32 = 1.0;
                    if (i == 0) b.setBlockBounds(half - r, 0.0, 0.0, half + r, 1.0, r * 2.0);
                    if (i == 1) b.setBlockBounds(half - r, 0.0, one - r * 2.0, half + r, 1.0, 1.0);

                    r = 1.0 / 16.0;
                    if (i == 2) b.setBlockBounds(half - r, one - r * 3.0, -r * 2.0, half + r, one - r, one + r * 2.0);
                    if (i == 3) b.setBlockBounds(half - r, half - r * 3.0, -r * 2.0, half + r, half - r, one + r * 2.0);

                    self.inventoryCube(b);
                }

                b.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 1.0);
            },
            else => {},
        }
    } else {
        if (render_type == 16) meta = 1;

        oop.virtual(Block, "setBlockBoundsForItemRender", b, .{});
        GL11.glTranslatef(-0.5, -0.5, -0.5);
        var face: i32 = 0;
        while (face < 6) : (face += 1) {
            startFace(@intCast(face));
            self.inventoryFace(b, face, textureFromSideAndMetadata(b, face, meta));
        }
        GL11.glTranslatef(0.5, 0.5, 0.5);
    }
}

/// java: RenderBlocks.renderItemIn3d(I)Z
pub fn renderItemIn3d(render_type: i32) bool {
    return switch (render_type) {
        0, 10, 11, 13, 16 => true,
        else => false,
    };
}
