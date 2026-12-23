const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const BlockDoor = @import("../block/BlockDoor.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const MathHelper = @import("../util/MathHelper.zig");
const MCHash = @import("../util/MCHash.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const Entity = @import("Entity.zig");
const Path = @import("Path.zig");
const PathEntity = @import("PathEntity.zig");
const PathPoint = @import("PathPoint.zig");

const Pathfinder = @This();

gpa: std.mem.Allocator,
world_map: IBlockAccess,
path: Path,
point_map: MCHash,
points: std.heap.ArenaAllocator,
path_options: [32]*PathPoint = undefined,

/// java: Pathfinder.<init>(LIBlockAccess;)V
pub fn init(gpa: std.mem.Allocator, world_map: IBlockAccess) !Pathfinder {
    var path = try Path.init(gpa);
    errdefer path.deinit(gpa);
    const point_map = try MCHash.init(gpa);
    return .{ .gpa = gpa, .world_map = world_map, .path = path, .point_map = point_map, .points = .init(gpa) };
}

pub fn deinit(self: *Pathfinder) void {
    self.path.deinit(self.gpa);
    self.point_map.deinit(self.gpa);
    self.points.deinit();
}

/// java: Pathfinder.createEntityPathTo(LEntity;LEntity;F)LPathEntity;
pub fn createEntityPathTo(self: *Pathfinder, entity: *Entity, target: *Entity, range: f32) !?*PathEntity {
    return self.createPathTo(entity, target.pos_x, target.bounding_box.min_y, target.pos_z, range);
}

/// java: Pathfinder.createEntityPathTo(LEntity;IIIF)LPathEntity;
pub fn createEntityPathToXYZ(self: *Pathfinder, entity: *Entity, x: i32, y: i32, z: i32, range: f32) !?*PathEntity {
    const tx: f32 = @as(f32, @floatFromInt(x)) + 0.5;
    const ty: f32 = @as(f32, @floatFromInt(y)) + 0.5;
    const tz: f32 = @as(f32, @floatFromInt(z)) + 0.5;
    return self.createPathTo(entity, tx, ty, tz, range);
}

/// java: Pathfinder.createEntityPathTo(LEntity;DDDF)LPathEntity;
fn createPathTo(self: *Pathfinder, entity: *Entity, x: f64, y: f64, z: f64, range: f32) !?*PathEntity {
    self.path.clearPath();
    self.point_map.clearMap(self.gpa);
    _ = self.points.reset(.retain_capacity);
    const box = &entity.bounding_box;
    const start = try self.openPoint(MathHelper.floorDouble(box.min_x), MathHelper.floorDouble(box.min_y), MathHelper.floorDouble(box.min_z));
    const half: f64 = entity.width / 2.0;
    const end = try self.openPoint(MathHelper.floorDouble(x - half), MathHelper.floorDouble(y), MathHelper.floorDouble(z - half));
    const size = PathPoint.init(MathHelper.floorFloat(entity.width + 1.0), MathHelper.floorFloat(entity.height + 1.0), MathHelper.floorFloat(entity.width + 1.0));
    return self.addToPath(entity, start, end, &size, range);
}

/// java: Pathfinder.addToPath(LEntity;LPathPoint;LPathPoint;LPathPoint;F)LPathEntity;
fn addToPath(self: *Pathfinder, entity: *Entity, start: *PathPoint, end: *PathPoint, size: *const PathPoint, range: f32) !?*PathEntity {
    start.total_path_distance = 0.0;
    start.distance_to_next = start.distanceTo(end);
    start.distance_to_target = start.distance_to_next;
    self.path.clearPath();
    _ = try self.path.addPoint(self.gpa, start);
    var closest = start;

    while (!self.path.isPathEmpty()) {
        const current = self.path.dequeue();
        if (current.equals(end)) return try self.createEntityPath(start, end);

        if (current.distanceTo(end) < closest.distanceTo(end)) closest = current;

        current.is_first = true;
        const count = try self.findPathOptions(entity, current, size, end, range);

        for (self.path_options[0..count]) |option| {
            const total = current.total_path_distance + current.distanceTo(option);
            if (!option.isAssigned() or total < option.total_path_distance) {
                option.previous = current;
                option.total_path_distance = total;
                option.distance_to_next = option.distanceTo(end);
                if (option.isAssigned()) {
                    self.path.changeDistance(option, option.total_path_distance + option.distance_to_next);
                } else {
                    option.distance_to_target = option.total_path_distance + option.distance_to_next;
                    _ = try self.path.addPoint(self.gpa, option);
                }
            }
        }
    }

    if (closest == start) return null;
    return try self.createEntityPath(start, closest);
}

/// java: Pathfinder.findPathOptions(LEntity;LPathPoint;LPathPoint;LPathPoint;F)I
fn findPathOptions(self: *Pathfinder, entity: *Entity, current: *PathPoint, size: *const PathPoint, end: *const PathPoint, range: f32) !usize {
    var count: usize = 0;
    var step: i32 = 0;
    if (self.getVerticalOffset(entity, current.x_coord, current.y_coord +% 1, current.z_coord, size) == 1) step = 1;

    const south = try self.getSafePoint(entity, current.x_coord, current.y_coord, current.z_coord +% 1, size, step);
    const west = try self.getSafePoint(entity, current.x_coord -% 1, current.y_coord, current.z_coord, size, step);
    const east = try self.getSafePoint(entity, current.x_coord +% 1, current.y_coord, current.z_coord, size, step);
    const north = try self.getSafePoint(entity, current.x_coord, current.y_coord, current.z_coord -% 1, size, step);
    for ([_]?*PathPoint{ south, west, east, north }) |maybe| {
        const point = maybe orelse continue;
        if (!point.is_first and point.distanceTo(end) < range) {
            self.path_options[count] = point;
            count += 1;
        }
    }
    return count;
}

/// java: Pathfinder.getSafePoint(LEntity;IIILPathPoint;I)LPathPoint;
fn getSafePoint(self: *Pathfinder, entity: *Entity, x: i32, y_in: i32, z: i32, size: *const PathPoint, step: i32) !?*PathPoint {
    var y = y_in;
    var point: ?*PathPoint = null;
    if (self.getVerticalOffset(entity, x, y, z, size) == 1) point = try self.openPoint(x, y, z);

    if (point == null and step > 0 and self.getVerticalOffset(entity, x, y +% step, z, size) == 1) {
        point = try self.openPoint(x, y +% step, z);
        y +%= step;
    }

    if (point != null) {
        var fallen: i32 = 0;
        var below: i32 = 0;
        while (y > 0) {
            below = self.getVerticalOffset(entity, x, y - 1, z, size);
            if (below != 1) break;

            fallen += 1;
            if (fallen >= 4) return null;

            y -= 1;
            if (y > 0) point = try self.openPoint(x, y, z);
        }

        if (below == -2) return null;
    }

    return point;
}

/// java: Pathfinder.openPoint(III)LPathPoint;
fn openPoint(self: *Pathfinder, x: i32, y: i32, z: i32) !*PathPoint {
    const key = PathPoint.func_22329_a(x, y, z);
    if (self.point_map.lookup(key)) |found| return @ptrCast(@alignCast(found));
    const point = try self.points.allocator().create(PathPoint);
    point.* = .init(x, y, z);
    try self.point_map.addKey(self.gpa, key, point);
    return point;
}

/// java: Pathfinder.getVerticalOffset(LEntity;IIILPathPoint;)I
fn getVerticalOffset(self: *Pathfinder, _: *Entity, x0: i32, y0: i32, z0: i32, size: *const PathPoint) i32 {
    var x = x0;
    while (x < x0 +% size.x_coord) : (x +%= 1) {
        var y = y0;
        while (y < y0 +% size.y_coord) : (y +%= 1) {
            var z = z0;
            while (z < z0 +% size.z_coord) : (z +%= 1) {
                const id = self.world_map.getBlockId(x, y, z);
                if (id > 0) {
                    if (id != Blocks.id.doorSteel and id != Blocks.id.doorWood) {
                        const material = Block.blocksList[@intCast(id)].?.block_material;
                        if (oop.virtual(Material, "getIsSolid", material, .{})) return 0;
                        if (material == Material.water) return -1;
                        if (material == Material.lava) return -2;
                    } else {
                        const meta = self.world_map.getBlockMetadata(x, y, z);
                        if (!BlockDoor.isOpen(meta)) return 0;
                    }
                }
            }
        }
    }
    return 1;
}

/// java: Pathfinder.createEntityPath(LPathPoint;LPathPoint;)LPathEntity;
fn createEntityPath(self: *Pathfinder, _: *PathPoint, end: *PathPoint) !*PathEntity {
    var length: usize = 1;
    var point = end;
    while (point.previous) |previous| : (point = previous) length += 1;

    const points = try self.gpa.alloc(*PathPoint, length);
    defer self.gpa.free(points);
    point = end;
    length -= 1;
    points[length] = end;
    while (point.previous) |previous| {
        point = previous;
        length -= 1;
        points[length] = point;
    }
    return PathEntity.create(self.gpa, points);
}
