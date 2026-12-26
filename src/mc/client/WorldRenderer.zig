const std = @import("std");

const java = @import("java");

const int = java.int;
const oop = java.oop;

const Block = @import("../block/Block.zig");
const TileEntity = @import("../block/TileEntity.zig");
const Entity = @import("../entity/Entity.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Chunk = @import("../world/Chunk.zig");
const ChunkCache = @import("../world/ChunkCache.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const ICamera = @import("ICamera.zig");
const Render = @import("Render.zig");
const RenderBlocks = @import("RenderBlocks.zig");
const Tessellator = @import("Tessellator.zig");
const TileEntityRenderer = @import("TileEntityRenderer.zig");

const WorldRenderer = @This();

const gl11 = @import("GL11.zig");

pub const GL11 = struct {
    pub const GL_COMPILE: i32 = 4864;

    pub const Call = union(enum) {
        new_list: struct { list: i32, mode: i32 },
        end_list,
        call_list: i32,
        push_matrix,
        pop_matrix,
        translatef: [3]f32,
        scalef: [3]f32,
    };

    // Receives the calls in place of the GL context.
    pub var sink: ?*const fn (Call) void = null;

    fn emit(call: Call) void {
        const f = sink orelse {
            _ = gl11.dispatch(call);
            return;
        };
        f(call);
    }
};

/// java: WorldRenderer.<clinit>()V
pub var chunks_updated: i32 = 0;
const tessellator = &Tessellator.instance;

world_obj: ?*World = null,
gl_render_list: i32 = -1,
pos_x: i32 = 0,
pos_y: i32 = 0,
pos_z: i32 = 0,
size_width: i32 = 0,
size_height: i32 = 0,
size_depth: i32 = 0,
pos_x_minus: i32 = 0,
pos_y_minus: i32 = 0,
pos_z_minus: i32 = 0,
pos_x_clip: i32 = 0,
pos_y_clip: i32 = 0,
pos_z_clip: i32 = 0,
is_in_frustum: bool = false,
skip_render_pass: [2]bool = @splat(false),
pos_x_plus: i32 = 0,
pos_y_plus: i32 = 0,
pos_z_plus: i32 = 0,
renderer_radius: f32 = 0,
needs_update: bool = false,
renderer_bounding_box: ?AxisAlignedBB = null,
chunk_index: i32 = 0,
is_visible: bool = true,
is_waiting_on_occlusion_query: bool = false,
gl_occlusion_query: i32 = 0,
is_chunk_lit: bool = false,
is_initialized: bool = false,
tile_entity_renderers: std.ArrayList(*TileEntity) = .empty,
// The list RenderGlobal shares between all its renderers.
tile_entities: ?*std.ArrayList(*TileEntity) = null,

/// java: WorldRenderer.<init>(LWorld;Ljava/util/List;IIIII)V
pub fn init(world: ?*World, tile_entities: *std.ArrayList(*TileEntity), x: i32, y: i32, z: i32, size: i32, render_list: i32) WorldRenderer {
    var self: WorldRenderer = .{};
    self.world_obj = world;
    self.tile_entities = tile_entities;
    self.size_depth = size;
    self.size_height = size;
    self.size_width = size;
    self.renderer_radius = MathHelper.sqrtFloat(@floatFromInt(self.size_width *% self.size_width +% self.size_height *% self.size_height +% self.size_depth *% self.size_depth)) / 2.0;
    self.gl_render_list = render_list;
    self.pos_x = -999;
    self.setPosition(x, y, z);
    self.needs_update = false;
    return self;
}

pub fn deinit(self: *WorldRenderer, gpa: std.mem.Allocator) void {
    self.tile_entity_renderers.deinit(gpa);
}

/// java: WorldRenderer.setPosition(III)V
pub fn setPosition(self: *WorldRenderer, x: i32, y: i32, z: i32) void {
    if (x != self.pos_x or y != self.pos_y or z != self.pos_z) {
        self.setDontDraw();
        self.pos_x = x;
        self.pos_y = y;
        self.pos_z = z;
        self.pos_x_plus = x +% int.idiv(self.size_width, 2);
        self.pos_y_plus = y +% int.idiv(self.size_height, 2);
        self.pos_z_plus = z +% int.idiv(self.size_depth, 2);
        self.pos_x_clip = x & 1023;
        self.pos_y_clip = y;
        self.pos_z_clip = z & 1023;
        self.pos_x_minus = x -% self.pos_x_clip;
        self.pos_y_minus = y -% self.pos_y_clip;
        self.pos_z_minus = z -% self.pos_z_clip;
        const margin: f32 = 6.0;
        self.renderer_bounding_box = AxisAlignedBB.getBoundingBox(below(x, margin), below(y, margin), below(z, margin), above(x, self.size_width, margin), above(y, self.size_height, margin), above(z, self.size_depth, margin));
        GL11.emit(.{ .new_list = .{ .list = self.gl_render_list +% 2, .mode = GL11.GL_COMPILE } });
        Render.renderAABB(AxisAlignedBB.getBoundingBoxFromPool(below(self.pos_x_clip, margin), below(self.pos_y_clip, margin), below(self.pos_z_clip, margin), above(self.pos_x_clip, self.size_width, margin), above(self.pos_y_clip, self.size_height, margin), above(self.pos_z_clip, self.size_depth, margin)));
        GL11.emit(.end_list);
        self.markDirty();
    }
}

// `(double)((float)v - margin)`
fn below(v: i32, margin: f32) f64 {
    return @as(f32, @floatFromInt(v)) - margin;
}

// `(double)((float)(v + size) + margin)`
fn above(v: i32, size: i32, margin: f32) f64 {
    return @as(f32, @floatFromInt(v +% size)) + margin;
}

/// java: WorldRenderer.setupGLTranslation()V
fn setupGLTranslation(self: *WorldRenderer) void {
    GL11.emit(.{ .translatef = .{ @floatFromInt(self.pos_x_clip), @floatFromInt(self.pos_y_clip), @floatFromInt(self.pos_z_clip) } });
}

/// java: WorldRenderer.updateRenderer()V
pub fn updateRenderer(self: *WorldRenderer, gpa: std.mem.Allocator) std.mem.Allocator.Error!void {
    if (self.needs_update) {
        chunks_updated +%= 1;
        const x0 = self.pos_x;
        const y0 = self.pos_y;
        const z0 = self.pos_z;
        const x1 = self.pos_x +% self.size_width;
        const y1 = self.pos_y +% self.size_height;
        const z1 = self.pos_z +% self.size_depth;

        for (0..2) |i| {
            self.skip_render_pass[i] = true;
        }

        Chunk.is_lit = false;
        const old = try gpa.dupe(*TileEntity, self.tile_entity_renderers.items);
        defer gpa.free(old);
        self.tile_entity_renderers.clearRetainingCapacity();
        const margin: i32 = 1;
        var cache = try ChunkCache.init(gpa, self.world_obj.?, x0 -% margin, y0 -% margin, z0 -% margin, x1 +% margin, y1 +% margin, z1 +% margin);
        defer cache.deinit(gpa);
        var render_blocks: RenderBlocks = .init(IBlockAccess.from(ChunkCache, &cache));

        var pass: i32 = 0;
        while (pass < 2) : (pass += 1) {
            var has_other_pass = false;
            var rendered = false;
            var started = false;

            var y = y0;
            while (y < y1) : (y +%= 1) {
                var z = z0;
                while (z < z1) : (z +%= 1) {
                    var x = x0;
                    while (x < x1) : (x +%= 1) {
                        const id = cache.getBlockId(x, y, z);
                        if (id > 0) {
                            if (!started) {
                                started = true;
                                GL11.emit(.{ .new_list = .{ .list = self.gl_render_list +% pass, .mode = GL11.GL_COMPILE } });
                                GL11.emit(.push_matrix);
                                self.setupGLTranslation();
                                const scale: f32 = 1.000001;
                                // X is offset by the depth, not the width (b1.7.3 bug).
                                GL11.emit(.{ .translatef = .{ @as(f32, @floatFromInt(-%self.size_depth)) / 2.0, @as(f32, @floatFromInt(-%self.size_height)) / 2.0, @as(f32, @floatFromInt(-%self.size_depth)) / 2.0 } });
                                GL11.emit(.{ .scalef = .{ scale, scale, scale } });
                                GL11.emit(.{ .translatef = .{ @as(f32, @floatFromInt(self.size_depth)) / 2.0, @as(f32, @floatFromInt(self.size_height)) / 2.0, @as(f32, @floatFromInt(self.size_depth)) / 2.0 } });
                                tessellator.startDrawingQuads();
                                tessellator.setTranslationD(@floatFromInt(-%self.pos_x), @floatFromInt(-%self.pos_y), @floatFromInt(-%self.pos_z));
                            }

                            if (pass == 0 and Block.isBlockContainer[@intCast(id)]) {
                                const tile = cache.getBlockTileEntity(x, y, z);
                                TileEntityRenderer.clinit();
                                if (TileEntityRenderer.instance.hasSpecialRenderer(tile)) {
                                    try self.tile_entity_renderers.append(gpa, tile.?);
                                }
                            }

                            const block = Block.blocksList[@intCast(id)].?;
                            const block_pass = oop.virtual(Block, "getRenderBlockPass", block, .{});
                            if (block_pass != pass) {
                                has_other_pass = true;
                            } else if (block_pass == pass) {
                                const drawn = render_blocks.renderBlockByRenderType(block, x, y, z);
                                rendered = rendered or drawn;
                            }
                        }
                    }
                }
            }

            if (started) {
                tessellator.draw();
                GL11.emit(.pop_matrix);
                GL11.emit(.end_list);
                tessellator.setTranslationD(0.0, 0.0, 0.0);
            } else {
                rendered = false;
            }

            if (rendered) {
                self.skip_render_pass[@intCast(pass)] = false;
            }

            if (!has_other_pass) {
                break;
            }
        }

        // Java adds and removes through HashSets ordered by identity hashes, so any order is faithful.
        // The recorded sessions pin the order the tiles were found in (`Boot` in ../oracle).
        const shared = self.tile_entities.?;
        const new = self.tile_entity_renderers.items;
        for (new, 0..) |tile, i| {
            if (contains(old, tile) or contains(new[0..i], tile)) continue;
            try shared.append(gpa, tile);
        }
        var kept: usize = 0;
        for (shared.items) |tile| {
            if (contains(old, tile) and !contains(new, tile)) continue;
            shared.items[kept] = tile;
            kept += 1;
        }
        shared.shrinkRetainingCapacity(kept);
        self.is_chunk_lit = Chunk.is_lit;
        self.is_initialized = true;
    }
}

fn contains(tiles: []const *TileEntity, tile: *TileEntity) bool {
    return std.mem.findScalar(*TileEntity, tiles, tile) != null;
}

/// java: WorldRenderer.distanceToEntitySquared(LEntity;)F
pub fn distanceToEntitySquared(self: *const WorldRenderer, entity: *const Entity) f32 {
    const dx: f32 = @floatCast(entity.pos_x - @as(f64, @floatFromInt(self.pos_x_plus)));
    const dy: f32 = @floatCast(entity.pos_y - @as(f64, @floatFromInt(self.pos_y_plus)));
    const dz: f32 = @floatCast(entity.pos_z - @as(f64, @floatFromInt(self.pos_z_plus)));
    return dx * dx + dy * dy + dz * dz;
}

/// java: WorldRenderer.setDontDraw()V
pub fn setDontDraw(self: *WorldRenderer) void {
    for (0..2) |i| {
        self.skip_render_pass[i] = true;
    }

    self.is_in_frustum = false;
    self.is_initialized = false;
}

/// java: WorldRenderer.func_1204_c()V
pub fn func_1204_c(self: *WorldRenderer) void {
    self.setDontDraw();
    self.world_obj = null;
}

/// java: WorldRenderer.getGLCallListForPass(I)I
pub fn getGLCallListForPass(self: *const WorldRenderer, pass: i32) i32 {
    return if (!self.is_in_frustum) -1 else if (!self.skip_render_pass[@intCast(pass)]) self.gl_render_list +% pass else -1;
}

/// java: WorldRenderer.updateInFrustrum(LICamera;)V
pub fn updateInFrustrum(self: *WorldRenderer, camera: ICamera) void {
    self.is_in_frustum = camera.isBoundingBoxInFrustum(&self.renderer_bounding_box.?);
}

/// java: WorldRenderer.callOcclusionQueryList()V
pub fn callOcclusionQueryList(self: *const WorldRenderer) void {
    GL11.emit(.{ .call_list = self.gl_render_list +% 2 });
}

/// java: WorldRenderer.skipAllRenderPasses()Z
pub fn skipAllRenderPasses(self: *const WorldRenderer) bool {
    return if (!self.is_initialized) false else self.skip_render_pass[0] and self.skip_render_pass[1];
}

/// java: WorldRenderer.markDirty()V
pub fn markDirty(self: *WorldRenderer) void {
    self.needs_update = true;
}
