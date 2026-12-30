const std = @import("std");

pub fn Declaring(comptime T: type, comptime name: []const u8) type {
    if (@hasDecl(T, name)) return T;
    if (!@hasDecl(T, "Base")) @compileError("no class in the hierarchy of " ++ @typeName(T) ++ " declares " ++ name);
    return Declaring(T.Base, name);
}

pub fn isAncestor(comptime A: type, comptime T: type) bool {
    if (A == T) return true;
    return @hasDecl(T, "Base") and isAncestor(A, T.Base);
}

pub fn cast(comptime T: type, ptr: anytype) *T {
    const P = std.meta.Child(@TypeOf(ptr));
    if (T == P) return ptr;
    if (comptime isAncestor(T, P)) return cast(T, &ptr.base);
    if (std.debug.runtime_safety and @hasField(Root(P), "kind")) std.debug.assert(instanceOf(T, ptr));
    return downcast(T, ptr);
}

fn downcast(comptime T: type, ptr: anytype) *T {
    if (T == std.meta.Child(@TypeOf(ptr))) return ptr;
    const parent = downcast(T.Base, ptr);
    // A root with small fields only is less aligned than a subclass; parent sits in a whole C.
    return @alignCast(@fieldParentPtr("base", parent));
}

fn Root(comptime T: type) type {
    return if (@hasDecl(T, "Base")) Root(T.Base) else T;
}

pub fn instanceOf(comptime T: type, obj: anytype) bool {
    const R = Root(std.meta.Child(@TypeOf(obj)));
    const root = cast(R, obj);
    switch (root.kind) {
        inline else => |k| return comptime isAncestor(T, k.Type()),
    }
}

fn Return(comptime T: type, comptime name: []const u8) type {
    return @typeInfo(@TypeOf(@field(Declaring(T, name), name))).@"fn".return_type.?;
}

pub inline fn virtual(comptime C: type, comptime name: []const u8, obj: *C, args: anytype) Return(C, name) {
    const few = comptime @typeInfo(Root(C).Kind).@"enum".field_values.len <= 2;
    return @call(if (few) .always_inline else .auto, dispatch, .{ C, name, obj, args });
}

fn dispatch(comptime C: type, comptime name: []const u8, obj: *C, args: anytype) Return(C, name) {
    const R = Root(C);
    const root = cast(R, obj);
    switch (root.kind) {
        inline else => |k| {
            const T = k.Type();
            if (comptime !isAncestor(C, T)) unreachable;
            const D = Declaring(T, name);
            return @call(.auto, @field(D, name), .{downcast(D, root)} ++ args);
        },
    }
}

pub fn super(comptime T: type, comptime name: []const u8, self: *T, args: anytype) Return(T.Base, name) {
    const D = Declaring(T.Base, name);
    return @call(.auto, @field(D, name), .{cast(D, self)} ++ args);
}

test "an override runs for its own kind, super reaches the parent and casts walk the base chain" {
    const Entity = struct {
        kind: Kind,
        x: f64 = 0,
        const Kind = enum {
            pig,
            zombie,
            fn Type(comptime k: Kind) type {
                return switch (k) {
                    .pig => Pig,
                    .zombie => Zombie,
                };
            }
        };
        pub fn onUpdate(self: *@This()) void {
            self.x += 1;
        }
        pub fn getName(_: *@This()) []const u8 {
            return "entity";
        }
        const Living = struct {
            pub const Base = Entity;
            base: Entity,
            health: i32 = 20,
            pub fn onUpdate(self: *Living) void {
                super(Living, "onUpdate", self, .{});
                self.health -= 1;
            }
        };
        const Pig = struct {
            pub const Base = Living;
            base: Living,
            pub fn getName(_: *Pig) []const u8 {
                return "pig";
            }
        };
        const Zombie = struct {
            pub const Base = Living;
            base: Living,
            pub fn onUpdate(self: *Zombie) void {
                super(Zombie, "onUpdate", self, .{});
                self.base.health -= 10;
            }
        };
        const Entity = @This();
    };
    const E = Entity;
    var p: E.Pig = .{ .base = .{ .base = .{ .kind = .pig } } };
    var z: E.Zombie = .{ .base = .{ .base = .{ .kind = .zombie } } };
    const all = [_]*E{ cast(E, &p), cast(E, &z) };
    for (all) |e| virtual(E, "onUpdate", e, .{});
    try std.testing.expectEqual(@as(i32, 19), p.base.health);
    try std.testing.expectEqual(@as(i32, 9), z.base.health);
    try std.testing.expectEqual(@as(f64, 1), z.base.base.x);
    try std.testing.expectEqualStrings("pig", virtual(E, "getName", all[0], .{}));
    try std.testing.expectEqualStrings("entity", virtual(E, "getName", all[1], .{}));
    try std.testing.expect(cast(E.Zombie, all[1]) == &z);
    try std.testing.expect(instanceOf(E.Living, all[0]));
    try std.testing.expect(!instanceOf(E.Zombie, all[0]));
    virtual(E.Living, "onUpdate", cast(E.Living, &z), .{});
    try std.testing.expectEqual(@as(i32, -2), z.base.health);
}
