const std = @import("std");

const string = @import("string.zig");

const Allocator = std.mem.Allocator;

pub const StringContext = struct {
    pub fn hashCode(key: []const u8) i32 {
        return string.hashCode(key);
    }
    pub fn equals(a: []const u8, b: []const u8) bool {
        return std.mem.eql(u8, a, b);
    }
    pub fn compareTo(a: []const u8, b: []const u8) std.math.Order {
        var ia: string.Utf16Iterator = .{ .bytes = a };
        var ib: string.Utf16Iterator = .{ .bytes = b };
        while (true) {
            const ca = ia.next() orelse return if (ib.next() == null) .eq else .lt;
            const cb = ib.next() orelse return .gt;
            if (ca != cb) return std.math.order(ca, cb);
        }
    }
};

pub const IntegerContext = struct {
    pub fn hashCode(key: i32) i32 {
        return key;
    }
    pub fn equals(a: i32, b: i32) bool {
        return a == b;
    }
};

// java.util.HashMap of JDK 8: same iteration order, including treeified bins. `Context` has
// `hashCode(K) i32`, `equals(K, K) bool` and, when the Java key is Comparable, `compareTo`.
// Keys are not copied. In a treeified bin, distinct keys with the same hash that are not
// Comparable are ordered by identity hash in Java (arbitrary); here the newer goes left.
pub fn HashMap(comptime K: type, comptime V: type, comptime Context: type) type {
    return struct {
        const Self = @This();

        pub const Node = struct {
            hash: u32,
            key: K,
            value: V,
            next: ?*Node = null,
            prev: ?*Node = null,
            parent: ?*Node = null,
            child: [2]?*Node = .{ null, null },
            red: bool = false,
            tree: bool = false,

            fn root(n: *Node) *Node {
                var r = n;
                while (r.parent) |p| r = p;
                return r;
            }

            fn isRed(n: ?*Node) bool {
                return if (n) |x| x.red else false;
            }
        };

        table: []?*Node = &.{},
        size: usize = 0,
        initial_capacity: usize = 16,

        pub const empty: Self = .{};

        pub fn initCapacity(capacity: usize) Self {
            return .{ .initial_capacity = std.math.ceilPowerOfTwoAssert(usize, @max(capacity, 1)) };
        }

        pub fn deinit(self: *Self, gpa: Allocator) void {
            self.clear(gpa);
            gpa.free(self.table);
            self.* = undefined;
        }

        // Keeps the table, as Java does.
        pub fn clear(self: *Self, gpa: Allocator) void {
            for (self.table) |*bin| {
                var it = bin.*;
                while (it) |n| {
                    it = n.next;
                    gpa.destroy(n);
                }
                bin.* = null;
            }
            self.size = 0;
        }

        pub fn count(self: *const Self) usize {
            return self.size;
        }

        fn spread(key: K) u32 {
            const h: u32 = @bitCast(Context.hashCode(key));
            return h ^ (h >> 16);
        }

        fn indexOf(self: *const Self, hash: u32) usize {
            return hash & (self.table.len - 1);
        }

        fn getNode(self: *const Self, hash: u32, key: K) ?*Node {
            if (self.table.len == 0) return null;
            const first = self.table[self.indexOf(hash)] orelse return null;
            if (first.tree) return findTree(first.root(), hash, key);
            var it: ?*Node = first;
            while (it) |n| : (it = n.next) {
                if (n.hash == hash and Context.equals(n.key, key)) return n;
            }
            return null;
        }

        fn findTree(from: *Node, hash: u32, key: K) ?*Node {
            var it: ?*Node = from;
            while (it) |p| {
                if (p.hash != hash) {
                    it = p.child[@intFromBool(signed(p.hash) < signed(hash))];
                } else if (Context.equals(p.key, key)) {
                    return p;
                } else {
                    if (p.child[1]) |r| if (findTree(r, hash, key)) |found| return found;
                    it = p.child[0];
                }
            }
            return null;
        }

        fn signed(h: u32) i32 {
            return @bitCast(h);
        }

        pub fn get(self: *const Self, key: K) ?V {
            return if (self.getNode(spread(key), key)) |n| n.value else null;
        }

        pub fn getPtr(self: *const Self, key: K) ?*V {
            return if (self.getNode(spread(key), key)) |n| &n.value else null;
        }

        pub fn containsKey(self: *const Self, key: K) bool {
            return self.getNode(spread(key), key) != null;
        }

        // Returns the previous value. The key already in the map stays.
        pub fn put(self: *Self, gpa: Allocator, key: K, value: V) Allocator.Error!?V {
            const hash = spread(key);
            if (self.getNode(hash, key)) |n| {
                defer n.value = value;
                return n.value;
            }
            if (self.table.len == 0) try self.resize(gpa);
            // Grow first, so that a failed allocation leaves the map as it was.
            const node = try gpa.create(Node);
            errdefer gpa.destroy(node);
            node.* = .{ .hash = hash, .key = key, .value = value };

            const i = self.indexOf(hash);
            if (self.table[i]) |first| {
                if (first.tree) {
                    self.insertTree(first, node);
                } else {
                    var last = first;
                    var n: usize = 1;
                    while (last.next) |next| : (n += 1) last = next;
                    last.next = node;
                    if (n >= 8) {
                        if (self.table.len < 64) {
                            self.resize(gpa) catch |err| {
                                last.next = null;
                                return err;
                            };
                        } else {
                            link(first);
                            self.treeify(first);
                        }
                    }
                }
            } else self.table[i] = node;
            self.size += 1;
            if (self.size > self.threshold()) self.resize(gpa) catch |err| {
                self.unlink(node, true);
                return err;
            };
            return null;
        }

        fn threshold(self: *const Self) usize {
            return self.table.len * 3 / 4;
        }

        pub fn remove(self: *Self, gpa: Allocator, key: K) ?V {
            const node = self.getNode(spread(key), key) orelse return null;
            const value = node.value;
            self.unlink(node, true);
            gpa.destroy(node);
            return value;
        }

        fn unlink(self: *Self, node: *Node, movable: bool) void {
            self.size -= 1;
            if (node.tree) return self.removeTree(node, movable);
            var at: *?*Node = &self.table[self.indexOf(node.hash)];
            while (at.* != node) at = &at.*.?.next;
            at.* = node.next;
        }

        fn resize(self: *Self, gpa: Allocator) Allocator.Error!void {
            if (self.table.len == 0) {
                self.table = try gpa.alloc(?*Node, self.initial_capacity);
                @memset(self.table, null);
                return;
            }
            const old = self.table;
            const bit = old.len;
            self.table = try gpa.alloc(?*Node, bit * 2);
            defer gpa.free(old);
            @memset(self.table, null);
            for (old, 0..) |bin, j| {
                const first = bin orelse continue;
                var tails: [2]?*Node = .{ null, null };
                var counts: [2]usize = .{ 0, 0 };
                var it: ?*Node = first;
                while (it) |n| {
                    it = n.next;
                    const hi = @intFromBool(n.hash & bit != 0);
                    n.next = null;
                    n.prev = tails[hi];
                    if (tails[hi]) |t| t.next = n else self.table[j + hi * bit] = n;
                    tails[hi] = n;
                    counts[hi] += 1;
                }
                if (!first.tree) continue;
                for (0..2) |hi| {
                    const head = self.table[j + hi * bit] orelse continue;
                    if (counts[hi] <= 6) untreeify(head) else if (counts[1 - hi] != 0) self.treeify(head);
                }
            }
        }

        fn link(first: *Node) void {
            first.prev = null;
            var n = first;
            while (n.next) |next| : (n = next) next.prev = n;
        }

        fn untreeify(head: *Node) void {
            var it: ?*Node = head;
            while (it) |n| : (it = n.next) {
                n.tree = false;
                n.prev = null;
                n.parent = null;
                n.child = .{ null, null };
                n.red = false;
            }
        }

        fn side(node: *const Node, p: *const Node) u1 {
            if (p.hash != node.hash) return @intFromBool(signed(p.hash) < signed(node.hash));
            if (@hasDecl(Context, "compareTo")) return @intFromBool(Context.compareTo(node.key, p.key) == .gt);
            return 0;
        }

        fn treeify(self: *Self, head: *Node) void {
            var root: ?*Node = null;
            var it: ?*Node = head;
            while (it) |x| : (it = x.next) {
                x.tree = true;
                x.child = .{ null, null };
                x.parent = null;
                if (root) |r| {
                    var p = r;
                    while (p.child[side(x, p)]) |c| p = c;
                    x.parent = p;
                    p.child[side(x, p)] = x;
                    root = balanceInsertion(r, x);
                } else {
                    x.red = false;
                    root = x;
                }
            }
            self.moveRootToFront(root.?);
        }

        fn insertTree(self: *Self, first: *Node, x: *Node) void {
            const root = first.root();
            var p = root;
            while (p.child[side(x, p)]) |c| p = c;
            x.tree = true;
            x.next = p.next;
            x.prev = p;
            x.parent = p;
            p.child[side(x, p)] = x;
            p.next = x;
            if (x.next) |n| n.prev = x;
            self.moveRootToFront(balanceInsertion(root, x));
        }

        fn moveRootToFront(self: *Self, root: *Node) void {
            const i = self.indexOf(root.hash);
            const first = self.table[i];
            if (first == root) return;
            self.table[i] = root;
            if (root.next) |n| n.prev = root.prev;
            if (root.prev) |p| p.next = root.next;
            if (first) |f| f.prev = root;
            root.next = first;
            root.prev = null;
        }

        fn removeTree(self: *Self, p: *Node, movable: bool) void {
            const i = self.indexOf(p.hash);
            var root = self.table[i].?.root();
            if (p.prev) |prev| prev.next = p.next else self.table[i] = p.next;
            if (p.next) |next| next.prev = p.prev;
            const first = self.table[i] orelse return;
            if (movable and (root.child[1] == null or root.child[0] == null or root.child[0].?.child[0] == null)) {
                return untreeify(first);
            }

            var replacement = p;
            if (p.child[0] != null and p.child[1] != null) {
                const pl = p.child[0].?;
                const pr = p.child[1].?;
                var s = pr;
                while (s.child[0]) |sl| s = sl;
                std.mem.swap(bool, &s.red, &p.red);
                const sr = s.child[1];
                const pp = p.parent;
                if (s == pr) {
                    p.parent = s;
                    s.child[1] = p;
                } else {
                    const sp = s.parent.?;
                    p.parent = sp;
                    sp.child[@intFromBool(s != sp.child[0])] = p;
                    s.child[1] = pr;
                    pr.parent = s;
                }
                p.child = .{ null, sr };
                if (sr) |n| n.parent = p;
                s.child[0] = pl;
                pl.parent = s;
                s.parent = pp;
                if (pp) |n| n.child[@intFromBool(p != n.child[0])] = s else root = s;
                if (sr) |n| replacement = n;
            } else if (p.child[0] orelse p.child[1]) |only| replacement = only;

            if (replacement != p) {
                replacement.parent = p.parent;
                if (p.parent) |pp| {
                    pp.child[@intFromBool(p != pp.child[0])] = replacement;
                } else {
                    root = replacement;
                    root.red = false;
                }
                p.child = .{ null, null };
                p.parent = null;
            }
            const r = if (p.red) root else balanceDeletion(root, replacement);
            if (replacement == p) {
                if (p.parent) |pp| {
                    p.parent = null;
                    if (pp.child[0] == p) pp.child[0] = null else if (pp.child[1] == p) pp.child[1] = null;
                }
            }
            if (movable) self.moveRootToFront(r);
        }

        // rotateLeft for dir 0, rotateRight for dir 1.
        fn rotate(root: *Node, p: *Node, dir: u1) *Node {
            var new_root = root;
            const r = p.child[1 - dir] orelse return root;
            p.child[1 - dir] = r.child[dir];
            if (r.child[dir]) |c| c.parent = p;
            r.parent = p.parent;
            if (p.parent) |pp| {
                pp.child[@intFromBool(pp.child[0] != p)] = r;
            } else {
                new_root = r;
                r.red = false;
            }
            r.child[dir] = p;
            p.parent = r;
            return new_root;
        }

        fn balanceInsertion(root_in: *Node, x_in: *Node) *Node {
            var root = root_in;
            var x = x_in;
            x.red = true;
            while (true) {
                var xp = x.parent orelse {
                    x.red = false;
                    return x;
                };
                if (!xp.red) return root;
                var xpp = xp.parent orelse return root;
                const dir: u1 = @intFromBool(xpp.child[0] != xp);
                const uncle = xpp.child[1 - dir];
                if (Node.isRed(uncle)) {
                    uncle.?.red = false;
                    xp.red = false;
                    xpp.red = true;
                    x = xpp;
                    continue;
                }
                if (x == xp.child[1 - dir]) {
                    x = xp;
                    root = rotate(root, x, dir);
                    xp = x.parent.?;
                    xpp = xp.parent.?;
                }
                xp.red = false;
                xpp.red = true;
                root = rotate(root, xpp, 1 - dir);
            }
        }

        fn balanceDeletion(root_in: *Node, x_in: *Node) *Node {
            var root = root_in;
            var x = x_in;
            while (true) {
                if (x == root) return root;
                var xp = x.parent orelse {
                    x.red = false;
                    return x;
                };
                if (x.red) {
                    x.red = false;
                    return root;
                }
                const dir: u1 = @intFromBool(xp.child[0] != x);
                if (Node.isRed(xp.child[1 - dir])) {
                    xp.child[1 - dir].?.red = false;
                    xp.red = true;
                    root = rotate(root, xp, dir);
                    xp = x.parent.?;
                }
                var sibling = xp.child[1 - dir] orelse {
                    x = xp;
                    continue;
                };
                if (!Node.isRed(sibling.child[0]) and !Node.isRed(sibling.child[1])) {
                    sibling.red = true;
                    x = xp;
                    continue;
                }
                if (!Node.isRed(sibling.child[1 - dir])) {
                    sibling.child[dir].?.red = false;
                    sibling.red = true;
                    root = rotate(root, sibling, 1 - dir);
                    xp = x.parent.?;
                    sibling = xp.child[1 - dir].?;
                }
                sibling.red = xp.red;
                if (sibling.child[1 - dir]) |far| far.red = false;
                xp.red = false;
                root = rotate(root, xp, dir);
                x = root;
            }
        }

        pub const Iterator = struct {
            map: *Self,
            index: usize = 0,
            upcoming: ?*Node = null,
            current: ?*Node = null,

            fn advance(it: *Iterator) void {
                while (it.upcoming == null and it.index < it.map.table.len) : (it.index += 1) {
                    it.upcoming = it.map.table[it.index];
                }
            }

            pub fn next(it: *Iterator) ?*Node {
                it.current = it.upcoming;
                const n = it.current orelse return null;
                it.upcoming = n.next;
                it.advance();
                return n;
            }

            // Iterator.remove(): drops the entry `next` returned last.
            pub fn remove(it: *Iterator, gpa: Allocator) void {
                const n = it.current.?;
                it.current = null;
                it.map.unlink(n, false);
                gpa.destroy(n);
            }
        };

        // No other change to the map is allowed while iterating (Java throws).
        pub fn iterator(self: *Self) Iterator {
            var it: Iterator = .{ .map = self };
            it.advance();
            return it;
        }
    };
}

pub fn HashSet(comptime K: type, comptime Context: type) type {
    return struct {
        const Self = @This();
        const Map = HashMap(K, void, Context);

        map: Map = .empty,

        pub const empty: Self = .{};

        pub fn deinit(self: *Self, gpa: Allocator) void {
            self.map.deinit(gpa);
        }

        pub fn add(self: *Self, gpa: Allocator, key: K) Allocator.Error!bool {
            return try self.map.put(gpa, key, {}) == null;
        }

        pub fn remove(self: *Self, gpa: Allocator, key: K) bool {
            return self.map.remove(gpa, key) != null;
        }

        pub fn contains(self: *const Self, key: K) bool {
            return self.map.containsKey(key);
        }

        pub fn clear(self: *Self, gpa: Allocator) void {
            self.map.clear(gpa);
        }

        pub fn count(self: *const Self) usize {
            return self.map.size;
        }

        pub fn iterator(self: *Self) Map.Iterator {
            return self.map.iterator();
        }
    };
}

test "a failed allocation leaves the map as it was" {
    try std.testing.checkAllAllocationFailures(std.testing.allocator, struct {
        fn run(gpa: Allocator) !void {
            var map: HashMap(i32, i32, IntegerContext) = .empty;
            defer map.deinit(gpa);
            for (0..60) |i| {
                const key: i32 = @intCast(i << 7);
                errdefer {
                    std.debug.assert(!map.containsKey(key));
                    std.debug.assert(map.count() == i);
                }
                _ = try map.put(gpa, key, 1);
            }
        }
    }.run, .{});
}
