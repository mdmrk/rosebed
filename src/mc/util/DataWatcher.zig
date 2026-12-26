const std = @import("std");

const Packet = @import("../net/Packet.zig");
const WatchableObject = @import("WatchableObject.zig");

const DataWatcher = @This();

pub const Object = WatchableObject.Object;
pub const List = std.ArrayList(?WatchableObject);

const max_id = 31;
const end_of_list = 127;

// Java keeps a HashMap<Integer, WatchableObject>. These are kept in insertion order and
// `values()` walks them in Java 8's bucket order, using the HashMap's table size.
watched_objects: std.ArrayList(WatchableObject) = .empty,
capacity: u32 = 16,
object_changed: bool = false,
live: ?*Live = null,

/// java: DataWatcher.<init>()V
pub const empty: DataWatcher = .{};

pub fn deinit(self: *DataWatcher, gpa: std.mem.Allocator) void {
    if (self.live) |live| live.release();
    for (self.watched_objects.items) |watchable| watchable.watched_object.deinit(gpa);
    self.watched_objects.deinit(gpa);
}

/// What `writeWatchableObjects` writes, kept up to date by the watcher. A packet in the queue holds it
/// in place of Java's reference to the watcher: it outlives the entity, and other threads may read it.
pub const Live = struct {
    gpa: std.mem.Allocator,
    refs: std.atomic.Value(u32) = .init(1),
    lock: std.atomic.Mutex = .unlocked,
    bytes: []u8,

    fn acquire(self: *Live) void {
        while (!self.lock.tryLock()) std.atomic.spinLoopHint();
    }

    pub fn release(self: *Live) void {
        if (self.refs.fetchSub(1, .acq_rel) != 1) return;
        const gpa = self.gpa;
        gpa.free(self.bytes);
        gpa.destroy(self);
    }

    pub fn write(self: *Live, w: *std.Io.Writer) !void {
        // Copied first, so that the lock is not held while a socket blocks.
        self.acquire();
        const copy = self.gpa.dupe(u8, self.bytes);
        self.lock.unlock();
        const bytes = try copy;
        defer self.gpa.free(bytes);
        try w.writeAll(bytes);
    }
};

fn encode(self: *DataWatcher, gpa: std.mem.Allocator) ![]u8 {
    var bytes: std.Io.Writer.Allocating = .init(gpa);
    defer bytes.deinit();
    try self.writeWatchableObjects(&bytes.writer);
    return bytes.toOwnedSlice();
}

/// The caller owns a reference to the result.
pub fn share(self: *DataWatcher, gpa: std.mem.Allocator) !*Live {
    const live = self.live orelse made: {
        const bytes = try self.encode(gpa);
        errdefer gpa.free(bytes);
        const made = try gpa.create(Live);
        made.* = .{ .gpa = gpa, .bytes = bytes };
        self.live = made;
        break :made made;
    };
    _ = live.refs.fetchAdd(1, .monotonic);
    return live;
}

fn refreshLive(self: *DataWatcher) !void {
    const live = self.live orelse return;
    const bytes = try self.encode(live.gpa);
    live.acquire();
    const old = live.bytes;
    live.bytes = bytes;
    live.lock.unlock();
    live.gpa.free(old);
}

pub fn deinitList(gpa: std.mem.Allocator, list: *List) void {
    for (list.items) |maybe| if (maybe) |watchable| watchable.watched_object.deinit(gpa);
    list.deinit(gpa);
}

/// java: DataWatcher.addObject(ILjava/lang/Object;)V
pub fn addObject(self: *DataWatcher, gpa: std.mem.Allocator, id: i32, object: Object) !void {
    // An unknown data type cannot be expressed: Object only holds the registered ones.
    const data_type = object.dataType();
    if (id > max_id) {
        std.debug.panic("Data value id is too big with {d}! (Max is {d})", .{ id, max_id });
    } else if (self.find(id) != null) {
        std.debug.panic("Duplicate id value for {d}!", .{id});
    } else {
        const owned = try object.dupe(gpa);
        errdefer owned.deinit(gpa);
        var in_bucket: usize = 0;
        for (self.watched_objects.items) |watchable| {
            if (bucketOf(watchable.data_value_id, self.capacity) == bucketOf(id, self.capacity)) in_bucket += 1;
        }
        try self.watched_objects.append(gpa, .init(data_type, id, owned));
        // HashMap.putVal: a 9th entry in one bucket calls treeifyBin, which only resizes the
        // table below 64. Treeified bins are not reproduced (DIVERGENCES.md).
        if (in_bucket >= 8 and self.capacity < 64) self.capacity *= 2;
        if (self.watched_objects.items.len > self.capacity / 4 * 3) self.capacity *= 2;
    }
    try self.refreshLive();
}

/// java: DataWatcher.getWatchableObjectByte(I)B
pub fn getWatchableObjectByte(self: *DataWatcher, id: i32) i8 {
    return self.find(id).?.getObject().byte;
}

/// java: DataWatcher.getWatchableObjectInt(I)I
pub fn getWatchableObjectInt(self: *DataWatcher, id: i32) i32 {
    return self.find(id).?.getObject().int;
}

/// java: DataWatcher.getWatchableObjectString(I)Ljava/lang/String;
pub fn getWatchableObjectString(self: *DataWatcher, id: i32) []const u8 {
    return self.find(id).?.getObject().string;
}

/// java: DataWatcher.updateObject(ILjava/lang/Object;)V
pub fn updateObject(self: *DataWatcher, gpa: std.mem.Allocator, id: i32, object: Object) !void {
    const watchable = self.find(id).?;
    if (!object.equals(watchable.getObject())) {
        const old = watchable.getObject();
        watchable.setObject(try object.dupe(gpa));
        old.deinit(gpa);
        watchable.setWatching(true);
        self.object_changed = true;
        try self.refreshLive();
    }
}

/// java: DataWatcher.hasObjectChanged()Z
pub fn hasObjectChanged(self: DataWatcher) bool {
    return self.object_changed;
}

/// java: DataWatcher.writeObjectsInListToStream(Ljava/util/List;Ljava/io/DataOutputStream;)V
pub fn writeObjectsInListToStream(list: ?[]const ?WatchableObject, w: *std.Io.Writer) !void {
    if (list) |objects| {
        for (objects) |watchable| {
            // An entry of unknown type reads as null.
            try writeWatchableObject(w, watchable orelse return error.NullPointer);
        }
    }

    try w.writeInt(i8, end_of_list, .big);
}

/// java: DataWatcher.getChangedObjects()Ljava/util/ArrayList;
pub fn getChangedObjects(self: *DataWatcher, gpa: std.mem.Allocator) !?List {
    var list: ?List = null;
    errdefer if (list) |*l| deinitList(gpa, l);
    if (self.object_changed) {
        var it = self.values();
        while (it.next()) |watchable| {
            if (watchable.getWatching()) {
                watchable.setWatching(false);
                if (list == null) {
                    list = .empty;
                }

                // Java hands out the live objects and the packet is written on the network
                // thread right after; a snapshot is what that thread normally sees.
                var snapshot = watchable.*;
                snapshot.watched_object = try watchable.getObject().dupe(gpa);
                errdefer snapshot.watched_object.deinit(gpa);
                try list.?.append(gpa, snapshot);
            }
        }
    }

    self.object_changed = false;
    return list;
}

/// java: DataWatcher.writeWatchableObjects(Ljava/io/DataOutputStream;)V
pub fn writeWatchableObjects(self: *DataWatcher, w: *std.Io.Writer) !void {
    var it = self.values();
    while (it.next()) |watchable| {
        try writeWatchableObject(w, watchable.*);
    }

    try w.writeInt(i8, end_of_list, .big);
}

/// java: DataWatcher.writeWatchableObject(Ljava/io/DataOutputStream;LWatchableObject;)V
fn writeWatchableObject(w: *std.Io.Writer, watchable: WatchableObject) !void {
    const header = ((watchable.getObjectType() << 5) | (watchable.getDataValueId() & 31)) & 255;
    try w.writeInt(u8, @intCast(header), .big);
    switch (watchable.getObjectType()) {
        0 => try w.writeInt(i8, watchable.getObject().byte, .big),
        1 => try w.writeInt(i16, watchable.getObject().short, .big),
        2 => try w.writeInt(i32, watchable.getObject().int, .big),
        3 => try w.writeInt(u32, Object.floatToIntBits(watchable.getObject().float), .big),
        4 => try Packet.writeString(watchable.getObject().string, w),
        5 => {
            const stack = watchable.getObject().item_stack;
            // TODO(port: Item): Java writes getItem().shiftedIndex, which equals itemID for any
            // registered item (and throws for an unregistered one).
            try w.writeInt(i16, @truncate(stack.item_id), .big);
            try w.writeInt(i8, @truncate(stack.stack_size), .big);
            try w.writeInt(i16, @truncate(stack.getItemDamage()), .big);
        },
        6 => {
            const coords = watchable.getObject().chunk_coordinates;
            try w.writeInt(i32, coords.x, .big);
            try w.writeInt(i32, coords.y, .big);
            try w.writeInt(i32, coords.z, .big);
        },
        else => {},
    }
}

/// java: DataWatcher.readWatchableObjects(Ljava/io/DataInputStream;)Ljava/util/List;
pub fn readWatchableObjects(gpa: std.mem.Allocator, r: *std.Io.Reader) !?List {
    var list: ?List = null;
    errdefer if (list) |*l| deinitList(gpa, l);

    var header = try r.takeInt(i8, .big);
    while (header != end_of_list) : (header = try r.takeInt(i8, .big)) {
        if (list == null) {
            list = .empty;
        }

        const object_type = (@as(i32, header) & 224) >> 5;
        const id = @as(i32, header) & 31;
        var watchable: ?WatchableObject = null;
        switch (object_type) {
            0 => watchable = .init(object_type, id, .{ .byte = try r.takeInt(i8, .big) }),
            1 => watchable = .init(object_type, id, .{ .short = try r.takeInt(i16, .big) }),
            2 => watchable = .init(object_type, id, .{ .int = try r.takeInt(i32, .big) }),
            3 => watchable = .init(object_type, id, .{ .float = @bitCast(try r.takeInt(u32, .big)) }),
            4 => watchable = .init(object_type, id, .{ .string = try Packet.readString(gpa, r, 64) }),
            5 => {
                const item_id = try r.takeInt(i16, .big);
                const stack_size = try r.takeInt(i8, .big);
                const item_damage = try r.takeInt(i16, .big);
                watchable = .init(object_type, id, .{ .item_stack = .init(item_id, stack_size, item_damage) });
            },
            6 => {
                const x = try r.takeInt(i32, .big);
                const y = try r.takeInt(i32, .big);
                const z = try r.takeInt(i32, .big);
                watchable = .init(object_type, id, .{ .chunk_coordinates = .init(x, y, z) });
            },
            else => {},
        }

        errdefer if (watchable) |o| o.watched_object.deinit(gpa);
        try list.?.append(gpa, watchable);
    }

    return list;
}

/// java: DataWatcher.updateWatchedObjectsFromList(Ljava/util/List;)V
pub fn updateWatchedObjectsFromList(self: *DataWatcher, gpa: std.mem.Allocator, list: []const ?WatchableObject) !void {
    for (list) |maybe| {
        const watchable = maybe.?;
        if (self.find(watchable.getDataValueId())) |watched| {
            const old = watched.getObject();
            watched.setObject(try watchable.getObject().dupe(gpa));
            old.deinit(gpa);
        }
    }
    try self.refreshLive();
}

fn find(self: *DataWatcher, id: i32) ?*WatchableObject {
    for (self.watched_objects.items) |*watchable| {
        if (watchable.data_value_id == id) return watchable;
    }
    return null;
}

// HashMap.values() order on Java 8: bucket by bucket, each bucket in insertion order (put
// appends to the chain and resize splits it keeping the order). Exact until a bucket is
// treeified, which takes 9 ids sharing a bucket of a table of 64.
const ValueIterator = struct {
    objects: []WatchableObject,
    capacity: u32,
    bucket: u32 = 0,
    index: usize = 0,

    fn next(it: *ValueIterator) ?*WatchableObject {
        while (it.bucket < it.capacity) {
            while (it.index < it.objects.len) {
                const watchable = &it.objects[it.index];
                it.index += 1;
                if (bucketOf(watchable.data_value_id, it.capacity) == it.bucket) return watchable;
            }
            it.bucket += 1;
            it.index = 0;
        }
        return null;
    }
};

fn bucketOf(id: i32, capacity: u32) u32 {
    const h: u32 = @bitCast(id);
    return (h ^ (h >> 16)) & (capacity - 1);
}

fn values(self: *DataWatcher) ValueIterator {
    return .{ .objects = self.watched_objects.items, .capacity = self.capacity };
}
