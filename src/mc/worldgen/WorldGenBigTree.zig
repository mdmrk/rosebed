const java = @import("java");

const Blocks = @import("../block/Blocks.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenBigTree = @This();

pub const Base = WorldGenerator;

/// java: WorldGenBigTree.<clinit>()V
const other_axes = [6]u8{ 2, 0, 0, 1, 2, 1 };

// Java sizes this per tree; the game's parameters (height <= 16, density 1) need at most 32.
const max_leaf_nodes = 128;

base: WorldGenerator,
random: java.Random,
world: *World,
base_pos: [3]i32,
height_limit: i32,
height: i32,
height_attenuation: f64,
branch_density: f64,
branch_slope: f64,
scale_width: f64,
leaf_density: f64,
trunk_size: i32,
height_limit_limit: i32,
leaf_distance_limit: i32,
leaf_nodes: [max_leaf_nodes][4]i32,
leaf_node_count: usize,

/// java: WorldGenBigTree.<init>()V
pub fn init(self: *WorldGenBigTree) void {
    self.base.init();
    self.base.kind = .big_tree;
    self.random = java.Random.init(0);
    self.world = undefined;
    self.base_pos = .{ 0, 0, 0 };
    self.height_limit = 0;
    self.height = 0;
    self.height_attenuation = 0.618;
    self.branch_density = 1.0;
    self.branch_slope = 0.381;
    self.scale_width = 1.0;
    self.leaf_density = 1.0;
    self.trunk_size = 1;
    self.height_limit_limit = 12;
    self.leaf_distance_limit = 4;
    self.leaf_node_count = 0;
}

/// java: WorldGenBigTree.func_521_a()V
fn generateLeafNodeList(self: *WorldGenBigTree) void {
    self.height = java.int.d2i(@as(f64, @floatFromInt(self.height_limit)) * self.height_attenuation);
    if (self.height >= self.height_limit) {
        self.height = self.height_limit -% 1;
    }

    var per_layer: i32 = java.int.d2i(1.382 + java.Math.pow(self.leaf_density * @as(f64, @floatFromInt(self.height_limit)) / 13.0, 2.0));
    if (per_layer < 1) {
        per_layer = 1;
    }

    var y: i32 = self.base_pos[1] +% self.height_limit -% self.leaf_distance_limit;
    var count: usize = 1;
    const trunk_top: i32 = self.base_pos[1] +% self.height;
    var layer: i32 = y -% self.base_pos[1];
    self.leaf_nodes[0] = .{ self.base_pos[0], y, self.base_pos[2], trunk_top };
    y -%= 1;

    while (layer >= 0) {
        var i: i32 = 0;
        const size: f32 = self.layerSize(layer);
        if (size < 0.0) {
            y -%= 1;
            layer -= 1;
        } else {
            const half: f64 = 0.5;
            while (i < per_layer) : (i += 1) {
                const distance: f64 = self.scale_width * @as(f64, size) * (@as(f64, self.random.nextFloat()) + 0.328);
                const angle: f64 = @as(f64, self.random.nextFloat()) * 2.0 * 3.14159;
                const x: i32 = MathHelper.floorDouble(distance * java.Math.sin(angle) + @as(f64, @floatFromInt(self.base_pos[0])) + half);
                const z: i32 = MathHelper.floorDouble(distance * java.Math.cos(angle) + @as(f64, @floatFromInt(self.base_pos[2])) + half);
                const node = [3]i32{ x, y, z };
                const node_top = [3]i32{ x, y +% self.leaf_distance_limit, z };
                if (self.checkBlockLine(node, node_top) == -1) {
                    var branch_base = [3]i32{ self.base_pos[0], self.base_pos[1], self.base_pos[2] };
                    const dx: f64 = @floatFromInt(java.Math.abs(self.base_pos[0] -% node[0]));
                    const dz: f64 = @floatFromInt(java.Math.abs(self.base_pos[2] -% node[2]));
                    const horizontal: f64 = java.Math.sqrt(java.Math.pow(dx, 2.0) + java.Math.pow(dz, 2.0));
                    const drop: f64 = horizontal * self.branch_slope;
                    if (@as(f64, @floatFromInt(node[1])) - drop > @as(f64, @floatFromInt(trunk_top))) {
                        branch_base[1] = trunk_top;
                    } else {
                        branch_base[1] = java.int.d2i(@as(f64, @floatFromInt(node[1])) - drop);
                    }

                    if (self.checkBlockLine(branch_base, node) == -1) {
                        self.leaf_nodes[count] = .{ x, y, z, branch_base[1] };
                        count += 1;
                    }
                }
            }

            y -%= 1;
            layer -= 1;
        }
    }

    self.leaf_node_count = count;
}

/// java: WorldGenBigTree.func_523_a(IIIFBI)V
fn genTreeLayer(self: *WorldGenBigTree, x: i32, y: i32, z: i32, radius: f32, axis: u8, block_id: i32) void {
    const reach: i32 = java.int.d2i(@as(f64, radius) + 0.618);
    const axis_a = other_axes[axis];
    const axis_b = other_axes[axis + 3];
    const center = [3]i32{ x, y, z };
    var pos = [3]i32{ 0, 0, 0 };
    var a: i32 = -%reach;

    pos[axis] = center[axis];
    while (a <= reach) : (a += 1) {
        pos[axis_a] = center[axis_a] +% a;
        var b: i32 = -%reach;
        while (b <= reach) {
            const da: f64 = @floatFromInt(java.Math.abs(a));
            const db: f64 = @floatFromInt(java.Math.abs(b));
            const distance: f64 = java.Math.sqrt(java.Math.pow(da + 0.5, 2.0) + java.Math.pow(db + 0.5, 2.0));
            if (distance > @as(f64, radius)) {
                b += 1;
            } else {
                pos[axis_b] = center[axis_b] +% b;
                const existing = self.world.getBlockId(pos[0], pos[1], pos[2]);
                if (existing != 0 and existing != Blocks.id.leaves) {
                    b += 1;
                } else {
                    _ = self.world.setBlock(pos[0], pos[1], pos[2], block_id);
                    b += 1;
                }
            }
        }
    }
}

/// java: WorldGenBigTree.func_528_a(I)F
fn layerSize(self: *WorldGenBigTree, layer: i32) f32 {
    if (@as(f64, @floatFromInt(layer)) < @as(f64, @as(f32, @floatFromInt(self.height_limit))) * 0.3) {
        return -1.618;
    } else {
        const half: f32 = @as(f32, @floatFromInt(self.height_limit)) / 2.0;
        const offset: f32 = @as(f32, @floatFromInt(self.height_limit)) / 2.0 - @as(f32, @floatFromInt(layer));
        var size: f32 = undefined;
        if (offset == 0.0) {
            size = half;
        } else if (java.Math.abs(offset) >= half) {
            size = 0.0;
        } else {
            const half_squared: f64 = java.Math.pow(java.Math.abs(half), 2.0);
            const offset_squared: f64 = java.Math.pow(java.Math.abs(offset), 2.0);
            size = @floatCast(java.Math.sqrt(half_squared - offset_squared));
        }

        size *= 0.5;
        return size;
    }
}

/// java: WorldGenBigTree.func_526_b(I)F
fn leafSize(self: *WorldGenBigTree, layer: i32) f32 {
    if (layer >= 0 and layer < self.leaf_distance_limit) {
        return if (layer != 0 and layer != self.leaf_distance_limit -% 1) 3.0 else 2.0;
    }
    return -1.0;
}

/// java: WorldGenBigTree.func_520_a(III)V
fn generateLeafNode(self: *WorldGenBigTree, x: i32, y: i32, z: i32) void {
    var yy: i32 = y;
    const end: i32 = y +% self.leaf_distance_limit;
    while (yy < end) : (yy += 1) {
        const radius: f32 = self.leafSize(yy -% y);
        self.genTreeLayer(x, yy, z, radius, 1, Blocks.id.leaves);
    }
}

/// java: WorldGenBigTree.func_522_a([I[II)V
fn placeBlockLine(self: *WorldGenBigTree, from: [3]i32, to: [3]i32, block_id: i32) void {
    var delta = [3]i32{ 0, 0, 0 };
    var i: u8 = 0;
    var major: u8 = 0;
    while (i < 3) : (i += 1) {
        delta[i] = to[i] -% from[i];
        if (java.Math.abs(delta[i]) > java.Math.abs(delta[major])) {
            major = i;
        }
    }

    if (delta[major] != 0) {
        const axis_a = other_axes[major];
        const axis_b = other_axes[major + 3];
        const direction: i32 = if (delta[major] > 0) 1 else -1;
        const slope_a: f64 = @as(f64, @floatFromInt(delta[axis_a])) / @as(f64, @floatFromInt(delta[major]));
        const slope_b: f64 = @as(f64, @floatFromInt(delta[axis_b])) / @as(f64, @floatFromInt(delta[major]));
        var pos = [3]i32{ 0, 0, 0 };
        var step: i32 = 0;

        const end: i32 = delta[major] +% direction;
        while (step != end) : (step +%= direction) {
            pos[major] = MathHelper.floorDouble(@as(f64, @floatFromInt(from[major] +% step)) + 0.5);
            pos[axis_a] = MathHelper.floorDouble(@as(f64, @floatFromInt(from[axis_a])) + @as(f64, @floatFromInt(step)) * slope_a + 0.5);
            pos[axis_b] = MathHelper.floorDouble(@as(f64, @floatFromInt(from[axis_b])) + @as(f64, @floatFromInt(step)) * slope_b + 0.5);
            _ = self.world.setBlock(pos[0], pos[1], pos[2], block_id);
        }
    }
}

/// java: WorldGenBigTree.func_518_b()V
fn generateLeaves(self: *WorldGenBigTree) void {
    for (self.leaf_nodes[0..self.leaf_node_count]) |node| {
        self.generateLeafNode(node[0], node[1], node[2]);
    }
}

/// java: WorldGenBigTree.func_527_c(I)Z
fn leafNodeNeedsBase(self: *WorldGenBigTree, layer: i32) bool {
    return !(@as(f64, @floatFromInt(layer)) < @as(f64, @floatFromInt(self.height_limit)) * 0.2);
}

/// java: WorldGenBigTree.func_529_c()V
fn generateTrunk(self: *WorldGenBigTree) void {
    const x = self.base_pos[0];
    const y = self.base_pos[1];
    const top = self.base_pos[1] +% self.height;
    const z = self.base_pos[2];
    var from = [3]i32{ x, y, z };
    var to = [3]i32{ x, top, z };
    self.placeBlockLine(from, to, Blocks.id.wood);
    if (self.trunk_size == 2) {
        from[0] +%= 1;
        to[0] +%= 1;
        self.placeBlockLine(from, to, Blocks.id.wood);
        from[2] +%= 1;
        to[2] +%= 1;
        self.placeBlockLine(from, to, Blocks.id.wood);
        from[0] +%= -1;
        to[0] +%= -1;
        self.placeBlockLine(from, to, Blocks.id.wood);
    }
}

/// java: WorldGenBigTree.func_525_d()V
fn generateLeafNodeBases(self: *WorldGenBigTree) void {
    var from = [3]i32{ self.base_pos[0], self.base_pos[1], self.base_pos[2] };
    for (self.leaf_nodes[0..self.leaf_node_count]) |node| {
        const to = [3]i32{ node[0], node[1], node[2] };
        from[1] = node[3];
        const layer: i32 = from[1] -% self.base_pos[1];
        if (self.leafNodeNeedsBase(layer)) {
            self.placeBlockLine(from, to, Blocks.id.wood);
        }
    }
}

/// java: WorldGenBigTree.func_524_a([I[I)I
fn checkBlockLine(self: *WorldGenBigTree, from: [3]i32, to: [3]i32) i32 {
    var delta = [3]i32{ 0, 0, 0 };
    var i: u8 = 0;
    var major: u8 = 0;
    while (i < 3) : (i += 1) {
        delta[i] = to[i] -% from[i];
        if (java.Math.abs(delta[i]) > java.Math.abs(delta[major])) {
            major = i;
        }
    }

    if (delta[major] == 0) {
        return -1;
    } else {
        const axis_a = other_axes[major];
        const axis_b = other_axes[major + 3];
        const direction: i32 = if (delta[major] > 0) 1 else -1;
        const slope_a: f64 = @as(f64, @floatFromInt(delta[axis_a])) / @as(f64, @floatFromInt(delta[major]));
        const slope_b: f64 = @as(f64, @floatFromInt(delta[axis_b])) / @as(f64, @floatFromInt(delta[major]));
        var pos = [3]i32{ 0, 0, 0 };
        var step: i32 = 0;

        const end: i32 = delta[major] +% direction;
        while (step != end) : (step +%= direction) {
            pos[major] = from[major] +% step;
            pos[axis_a] = MathHelper.floorDouble(@as(f64, @floatFromInt(from[axis_a])) + @as(f64, @floatFromInt(step)) * slope_a);
            pos[axis_b] = MathHelper.floorDouble(@as(f64, @floatFromInt(from[axis_b])) + @as(f64, @floatFromInt(step)) * slope_b);
            const existing = self.world.getBlockId(pos[0], pos[1], pos[2]);
            if (existing != 0 and existing != Blocks.id.leaves) {
                break;
            }
        }

        return if (step == end) -1 else java.Math.abs(step);
    }
}

/// java: WorldGenBigTree.func_519_e()Z
fn validTreeLocation(self: *WorldGenBigTree) bool {
    const from = [3]i32{ self.base_pos[0], self.base_pos[1], self.base_pos[2] };
    const to = [3]i32{ self.base_pos[0], self.base_pos[1] +% self.height_limit -% 1, self.base_pos[2] };
    const ground = self.world.getBlockId(self.base_pos[0], self.base_pos[1] -% 1, self.base_pos[2]);
    if (ground != Blocks.id.grass and ground != Blocks.id.dirt) {
        return false;
    } else {
        const clear = self.checkBlockLine(from, to);
        if (clear == -1) {
            return true;
        } else if (clear < 6) {
            return false;
        } else {
            self.height_limit = clear;
            return true;
        }
    }
}

/// java: WorldGenBigTree.func_517_a(DDD)V
pub fn setGeneratorPosition(self: *WorldGenBigTree, height_scale: f64, width: f64, density: f64) void {
    self.height_limit_limit = java.int.d2i(height_scale * 12.0);
    if (height_scale > 0.5) {
        self.leaf_distance_limit = 5;
    }

    self.scale_width = width;
    self.leaf_density = density;
}

/// java: WorldGenBigTree.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenBigTree, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    self.world = world;
    const seed: i64 = rand.nextLong();
    self.random.setSeed(seed);
    self.base_pos[0] = x;
    self.base_pos[1] = y;
    self.base_pos[2] = z;
    if (self.height_limit == 0) {
        self.height_limit = 5 +% self.random.nextIntBound(self.height_limit_limit);
    }

    if (!self.validTreeLocation()) {
        return false;
    } else {
        self.generateLeafNodeList();
        self.generateLeaves();
        self.generateTrunk();
        self.generateLeafNodeBases();
        return true;
    }
}
