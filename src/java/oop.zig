//! Java class hierarchies in Zig, without hand-written vtables.
//!
//! A Java class is a struct. A subclass embeds its superclass as the field
//! `base` and declares `pub const Base = Super;`. The root of a hierarchy
//! (Entity, Block, Item, TileEntity, ...) has a `kind: Kind` field, where `Kind`
//! is an enum of the *concrete* classes with `pub fn Type(comptime k: Kind) type`.
//!
//! A method declared in a class with the same name as one in an ancestor is an
//! override, exactly like Java (Java overloads get distinct Zig names, see
//! port/PORTING.md). Virtual calls resolve at comptime per concrete kind:
//!
//!     oop.virtual(Entity, "onUpdate", entity, .{});           // this.onUpdate()
//!     oop.super(EntityZombie, "onLivingUpdate", self, .{});    // super.onLivingUpdate()
//!     const z = oop.cast(EntityZombie, entity);                // (EntityZombie) entity
//!     const e = oop.cast(Entity, zombie);                      // upcast
//!     if (oop.instanceOf(EntityMob, entity)) ...               // entity instanceof EntityMob
const std = @import("std");

/// Nearest class in T's ancestry (T, T.Base, ...) that declares `name`.
pub fn Declaring(comptime T: type, comptime name: []const u8) type {
    if (@hasDecl(T, name)) return T;
    if (!@hasDecl(T, "Base")) @compileError("no class in the hierarchy of " ++ @typeName(T) ++ " declares " ++ name);
    return Declaring(T.Base, name);
}

pub fn isAncestor(comptime A: type, comptime T: type) bool {
    if (A == T) return true;
    return @hasDecl(T, "Base") and isAncestor(A, T.Base);
}

/// Upcast or downcast along `base` fields. A downcast is unchecked, like a Java
/// cast after an instanceof test.
pub fn cast(comptime T: type, ptr: anytype) *T {
    const P = std.meta.Child(@TypeOf(ptr));
    if (T == P) return ptr;
    if (comptime isAncestor(T, P)) return cast(T, &ptr.base);
    const parent = cast(T.Base, ptr);
    return @fieldParentPtr("base", parent);
}

fn Root(comptime T: type) type {
    return if (@hasDecl(T, "Base")) Root(T.Base) else T;
}

/// `obj instanceof T`, for any object reachable through the hierarchy root.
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

/// Java virtual call `obj.name(args...)`: runs the most derived override for
/// obj's concrete kind. `C` is the static type the call is made through.
pub fn virtual(comptime C: type, comptime name: []const u8, obj: *C, args: anytype) Return(C, name) {
    const R = Root(C);
    const root = cast(R, obj);
    switch (root.kind) {
        inline else => |k| {
            const T = k.Type();
            if (comptime !isAncestor(C, T)) unreachable; // obj is not a C: Java would have thrown ClassCastException earlier
            const D = Declaring(T, name);
            return @call(.auto, @field(D, name), .{cast(D, root)} ++ args);
        },
    }
}

/// Java `super.name(args...)` from inside class T.
pub fn super(comptime T: type, comptime name: []const u8, self: *T, args: anytype) Return(T.Base, name) {
    const D = Declaring(T.Base, name);
    return @call(.auto, @field(D, name), .{cast(D, self)} ++ args);
}

test "virtual dispatch, super, casts, instanceof" {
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
    // virtual call through a subclass-typed reference
    virtual(E.Living, "onUpdate", cast(E.Living, &z), .{});
    try std.testing.expectEqual(@as(i32, -2), z.base.health);
}
