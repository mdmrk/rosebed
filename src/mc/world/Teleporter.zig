const java = @import("java");
const oop = java.oop;

const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const Entity = @import("../entity/Entity.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("World.zig");

const Teleporter = @This();

field_4232_a: java.Random,

/// java: Teleporter.<init>()V
pub fn init() Teleporter {
    return .{ .field_4232_a = .initUnseeded() };
}

/// java: Teleporter.func_4107_a(LWorld;LEntity;)V
pub fn func_4107_a(self: *Teleporter, world: *World, entity: *Entity) void {
    if (!self.func_4106_b(world, entity)) {
        _ = self.func_4108_c(world, entity);
        _ = self.func_4106_b(world, entity);
    }
}

fn half(v: i32) f64 {
    return @as(f64, @floatFromInt(v)) + 0.5;
}

/// java: Teleporter.func_4106_b(LWorld;LEntity;)Z
pub fn func_4106_b(_: *Teleporter, world: *World, entity: *Entity) bool {
    const portal = Blocks.id.portal;
    const range: i32 = 128;
    var best: f64 = -1.0;
    var best_x: i32 = 0;
    var best_y: i32 = 0;
    var best_z: i32 = 0;
    const ex = MathHelper.floorDouble(entity.pos_x);
    const ez = MathHelper.floorDouble(entity.pos_z);

    var x = ex -% range;
    while (x <= ex +% range) : (x +%= 1) {
        const dx = half(x) - entity.pos_x;
        var z = ez -% range;
        while (z <= ez +% range) : (z +%= 1) {
            const dz = half(z) - entity.pos_z;
            var y: i32 = 127;
            while (y >= 0) : (y -%= 1) {
                if (world.getBlockId(x, y, z) == portal) {
                    while (world.getBlockId(x, y -% 1, z) == portal) {
                        y -%= 1;
                    }

                    const dy = half(y) - entity.pos_y;
                    const distance = dx * dx + dy * dy + dz * dz;
                    if (best < 0.0 or distance < best) {
                        best = distance;
                        best_x = x;
                        best_y = y;
                        best_z = z;
                    }
                }
            }
        }
    }

    if (best >= 0.0) {
        var px = half(best_x);
        const py = half(best_y);
        var pz = half(best_z);
        if (world.getBlockId(best_x -% 1, best_y, best_z) == portal) px -= 0.5;
        if (world.getBlockId(best_x +% 1, best_y, best_z) == portal) px += 0.5;
        if (world.getBlockId(best_x, best_y, best_z -% 1) == portal) pz -= 0.5;
        if (world.getBlockId(best_x, best_y, best_z +% 1) == portal) pz += 0.5;

        entity.setLocationAndAngles(px, py, pz, entity.rotation_yaw, 0.0);
        entity.motion_x = 0.0;
        entity.motion_y = 0.0;
        entity.motion_z = 0.0;
        return true;
    } else {
        return false;
    }
}

/// java: Teleporter.func_4108_c(LWorld;LEntity;)Z
pub fn func_4108_c(self: *Teleporter, world: *World, entity: *Entity) bool {
    const range: i32 = 16;
    var best: f64 = -1.0;
    const ex = MathHelper.floorDouble(entity.pos_x);
    const ey = MathHelper.floorDouble(entity.pos_y);
    const ez = MathHelper.floorDouble(entity.pos_z);
    var best_x = ex;
    var best_y = ey;
    var best_z = ez;
    var best_dir: i32 = 0;
    const first_dir = self.field_4232_a.nextIntBound(4);

    var x = ex -% range;
    while (x <= ex +% range) : (x +%= 1) {
        const dx = half(x) - entity.pos_x;
        var z = ez -% range;
        while (z <= ez +% range) : (z +%= 1) {
            const dz = half(z) - entity.pos_z;
            var y: i32 = 127;
            column: while (y >= 0) : (y -%= 1) {
                if (world.isAirBlock(x, y, z)) {
                    while (y > 0 and world.isAirBlock(x, y -% 1, z)) {
                        y -%= 1;
                    }

                    var dir = first_dir;
                    while (dir < first_dir + 4) : (dir += 1) {
                        var ax = java.int.irem(dir, 2);
                        var az = 1 - ax;
                        if (java.int.irem(dir, 4) >= 2) {
                            ax = -ax;
                            az = -az;
                        }

                        var side: i32 = 0;
                        while (side < 3) : (side += 1) {
                            var along: i32 = 0;
                            while (along < 4) : (along += 1) {
                                var up: i32 = -1;
                                while (up < 4) : (up += 1) {
                                    const bx = x +% (along - 1) * ax +% side * az;
                                    const by = y +% up;
                                    const bz = z +% (along - 1) * az -% side * ax;
                                    if (up < 0 and !oop.virtual(Material, "isSolid", world.getBlockMaterial(bx, by, bz), .{}) or up >= 0 and !world.isAirBlock(bx, by, bz)) {
                                        continue :column;
                                    }
                                }
                            }
                        }

                        const dy = half(y) - entity.pos_y;
                        const distance = dx * dx + dy * dy + dz * dz;
                        if (best < 0.0 or distance < best) {
                            best = distance;
                            best_x = x;
                            best_y = y;
                            best_z = z;
                            best_dir = java.int.irem(dir, 4);
                        }
                    }
                }
            }
        }
    }

    if (best < 0.0) {
        x = ex -% range;
        while (x <= ex +% range) : (x +%= 1) {
            const dx = half(x) - entity.pos_x;
            var z = ez -% range;
            while (z <= ez +% range) : (z +%= 1) {
                const dz = half(z) - entity.pos_z;
                var y: i32 = 127;
                column: while (y >= 0) : (y -%= 1) {
                    if (world.isAirBlock(x, y, z)) {
                        while (world.isAirBlock(x, y -% 1, z)) {
                            y -%= 1;
                        }

                        var dir = first_dir;
                        while (dir < first_dir + 2) : (dir += 1) {
                            const ax = java.int.irem(dir, 2);
                            const az = 1 - ax;

                            var along: i32 = 0;
                            while (along < 4) : (along += 1) {
                                var up: i32 = -1;
                                while (up < 4) : (up += 1) {
                                    const bx = x +% (along - 1) * ax;
                                    const by = y +% up;
                                    const bz = z +% (along - 1) * az;
                                    if (up < 0 and !oop.virtual(Material, "isSolid", world.getBlockMaterial(bx, by, bz), .{}) or up >= 0 and !world.isAirBlock(bx, by, bz)) {
                                        continue :column;
                                    }
                                }
                            }

                            const dy = half(y) - entity.pos_y;
                            const distance = dx * dx + dy * dy + dz * dz;
                            if (best < 0.0 or distance < best) {
                                best = distance;
                                best_x = x;
                                best_y = y;
                                best_z = z;
                                best_dir = java.int.irem(dir, 2);
                            }
                        }
                    }
                }
            }
        }
    }

    const px = best_x;
    var py = best_y;
    const pz = best_z;
    var ax = java.int.irem(best_dir, 2);
    var az = 1 - ax;
    if (java.int.irem(best_dir, 4) >= 2) {
        ax = -ax;
        az = -az;
    }

    if (best < 0.0) {
        if (best_y < 70) best_y = 70;
        if (best_y > 118) best_y = 118;
        py = best_y;

        var side: i32 = -1;
        while (side <= 1) : (side += 1) {
            var along: i32 = 1;
            while (along < 3) : (along += 1) {
                var up: i32 = -1;
                while (up < 3) : (up += 1) {
                    const bx = px +% (along - 1) * ax +% side * az;
                    const by = py +% up;
                    const bz = pz +% (along - 1) * az -% side * ax;
                    const floor = up < 0;
                    _ = world.setBlockWithNotify(bx, by, bz, if (floor) Blocks.id.obsidian else 0);
                }
            }
        }
    }

    var pass: i32 = 0;
    while (pass < 4) : (pass += 1) {
        world.editing_blocks = true;

        var along: i32 = 0;
        while (along < 4) : (along += 1) {
            var up: i32 = -1;
            while (up < 4) : (up += 1) {
                const bx = px +% (along - 1) * ax;
                const by = py +% up;
                const bz = pz +% (along - 1) * az;
                const frame = along == 0 or along == 3 or up == -1 or up == 3;
                _ = world.setBlockWithNotify(bx, by, bz, if (frame) Blocks.id.obsidian else Blocks.id.portal);
            }
        }

        world.editing_blocks = false;

        along = 0;
        while (along < 4) : (along += 1) {
            var up: i32 = -1;
            while (up < 4) : (up += 1) {
                const bx = px +% (along - 1) * ax;
                const by = py +% up;
                const bz = pz +% (along - 1) * az;
                world.notifyBlocksOfNeighborChange(bx, by, bz, world.getBlockId(bx, by, bz));
            }
        }
    }

    return true;
}
