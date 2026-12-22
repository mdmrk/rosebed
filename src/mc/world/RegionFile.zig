const std = @import("std");

const java = @import("java");

const CompressedStreamTools = @import("../misc/CompressedStreamTools.zig");
const RegionFileChunkBuffer = @import("RegionFileChunkBuffer.zig");

const RegionFile = @This();

const flate = std.compress.flate;

/// java: RegionFile.<clinit>()V
const empty_sector: [4096]u8 = @splat(0);

gpa: std.mem.Allocator,
io: std.Io,
file_name: []u8,
// null: never opened, or closed.
data_file: ?std.Io.File = null,
// The file pointer of RandomAccessFile.
pointer: u64 = 0,
offsets: [1024]i32 = @splat(0),
field_22217_e: [1024]i32 = @splat(0),
sector_free: ?std.ArrayList(bool) = null,
size_delta: i32 = 0,
field_22214_h: i64 = 0,
mutex: std.Io.Mutex = .init,
// Stands in for the garbage collector: the cache and every open output stream hold one.
refs: u32 = 1,

/// java: RegionFile.<init>(Ljava/io/File;)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, path: []const u8) !*RegionFile {
    const self = try gpa.create(RegionFile);
    errdefer gpa.destroy(self);
    self.* = .{ .gpa = gpa, .io = io, .file_name = try gpa.dupe(u8, path) };
    errdefer self.dispose();
    self.debugln("REGION LOAD ");
    self.size_delta = 0;

    self.load() catch |e| switch (e) {
        error.OutOfMemory, error.IndexOutOfBounds => return e,
        else => std.debug.print("{s}\n", .{@errorName(e)}),
    };
    return self;
}

// The body of the `try` in the constructor.
fn load(self: *RegionFile) !void {
    const io = self.io;
    const cwd = std.Io.Dir.cwd();
    if (cwd.statFile(io, self.file_name, .{})) |stat| {
        self.field_22214_h = @intCast(@divFloor(stat.mtime.nanoseconds, std.time.ns_per_ms));
    } else |_| {}

    self.data_file = try cwd.createFile(io, self.file_name, .{ .read = true, .truncate = false });
    if (try self.length() < 4096) {
        var i: i32 = 0;
        while (i < 1024) : (i += 1) try self.writeInt(0);
        i = 0;
        while (i < 1024) : (i += 1) try self.writeInt(0);
        self.size_delta +%= 8192;
    }

    if ((try self.length() & 4095) != 0) {
        // b1.7.3 writes these at the file pointer, not at the end: over the header.
        var i: i32 = 0;
        while (i < (try self.length() & 4095)) : (i += 1) try self.writeBytes(&.{0});
    }

    const sectors = java.int.idiv(java.int.l2i(try self.length()), 4096);
    self.sector_free = .empty;
    const free = &self.sector_free.?;
    var i: i32 = 0;
    while (i < sectors) : (i += 1) try free.append(self.gpa, true);

    try setSector(free, 0, false);
    try setSector(free, 1, false);
    try self.seek(0);

    var index: usize = 0;
    while (index < 1024) : (index += 1) {
        const offset = try self.readInt();
        self.offsets[index] = offset;
        if (offset != 0 and (offset >> 8) + (offset & 255) <= @as(i32, @intCast(free.items.len))) {
            var j: i32 = 0;
            while (j < (offset & 255)) : (j += 1) try setSector(free, (offset >> 8) + j, false);
        }
    }

    index = 0;
    while (index < 1024) : (index += 1) self.field_22217_e[index] = try self.readInt();
}

pub fn retain(self: *RegionFile) void {
    self.refs += 1;
}

pub fn release(self: *RegionFile) void {
    self.refs -= 1;
    if (self.refs != 0) return;
    const gpa = self.gpa;
    self.dispose();
    gpa.destroy(self);
}

fn dispose(self: *RegionFile) void {
    if (self.data_file) |file| file.close(self.io);
    self.data_file = null;
    if (self.sector_free) |*free| free.deinit(self.gpa);
    self.sector_free = null;
    self.gpa.free(self.file_name);
}

// ArrayList.set
fn setSector(free: *std.ArrayList(bool), index: i32, value: bool) error{IndexOutOfBounds}!void {
    if (index < 0 or index >= free.items.len) return error.IndexOutOfBounds;
    free.items[@intCast(index)] = value;
}

// RandomAccessFile, whose failures are all IOExceptions.
fn handle(self: *const RegionFile) error{IOException}!std.Io.File {
    return self.data_file orelse error.IOException;
}

fn length(self: *RegionFile) error{IOException}!i64 {
    const size = (try self.handle()).length(self.io) catch return error.IOException;
    return @intCast(size);
}

fn seek(self: *RegionFile, position: i64) error{IOException}!void {
    _ = try self.handle();
    if (position < 0) return error.IOException;
    self.pointer = @intCast(position);
}

fn writeBytes(self: *RegionFile, bytes: []const u8) error{IOException}!void {
    const file = try self.handle();
    file.writePositionalAll(self.io, bytes, self.pointer) catch return error.IOException;
    self.pointer += bytes.len;
}

fn writeInt(self: *RegionFile, value: i32) error{IOException}!void {
    var bytes: [4]u8 = undefined;
    std.mem.writeInt(i32, &bytes, value, .big);
    try self.writeBytes(&bytes);
}

fn read(self: *RegionFile, out: []u8) error{IOException}!usize {
    const file = try self.handle();
    const n = file.readPositionalAll(self.io, out, self.pointer) catch return error.IOException;
    self.pointer += n;
    return n;
}

fn readInt(self: *RegionFile) error{IOException}!i32 {
    var bytes: [4]u8 = undefined;
    if (try self.read(&bytes) < 4) return error.IOException;
    return std.mem.readInt(i32, &bytes, .big);
}

fn readByte(self: *RegionFile) error{IOException}!i8 {
    var bytes: [1]u8 = undefined;
    if (try self.read(&bytes) < 1) return error.IOException;
    return @bitCast(bytes[0]);
}

/// java: RegionFile.func_22209_a()I
pub fn func_22209_a(self: *RegionFile) i32 {
    self.mutex.lockUncancelable(self.io);
    defer self.mutex.unlock(self.io);
    const delta = self.size_delta;
    self.size_delta = 0;
    return delta;
}

/// java: RegionFile.func_22211_a(Ljava/lang/String;)V
fn func_22211_a(_: *RegionFile, _: []const u8) void {}

/// java: RegionFile.debugln(Ljava/lang/String;)V
fn debugln(self: *RegionFile, message: []const u8) void {
    self.func_22211_a(message);
}

/// java: RegionFile.func_22199_a(Ljava/lang/String;IILjava/lang/String;)V
fn func_22199_a(self: *RegionFile, action: []const u8, _: i32, _: i32, _: []const u8) void {
    self.func_22211_a(action);
}

/// java: RegionFile.func_22197_a(Ljava/lang/String;IIILjava/lang/String;)V
fn func_22197_a(self: *RegionFile, action: []const u8, _: i32, _: i32, _: i32, _: []const u8) void {
    self.func_22211_a(action);
}

/// java: RegionFile.debugln(Ljava/lang/String;IILjava/lang/String;)V
fn debuglnChunk(self: *RegionFile, action: []const u8, x: i32, z: i32, message: []const u8) void {
    self.func_22199_a(action, x, z, message);
}

/// What getChunkDataInputStream returns: a DataInputStream over an inflating stream.
pub const DataInput = struct {
    gpa: std.mem.Allocator,
    data: []u8,
    fixed: std.Io.Reader,
    window: [flate.max_window_len]u8,
    inflate: flate.Decompress,

    pub fn reader(self: *DataInput) *std.Io.Reader {
        return &self.inflate.reader;
    }

    pub fn destroy(self: *DataInput) void {
        const gpa = self.gpa;
        gpa.free(self.data);
        gpa.destroy(self);
    }

    // Takes `data`. GZIPInputStream reads its header at once, InflaterInputStream on the first read.
    fn create(gpa: std.mem.Allocator, data: []u8, gzip: bool) !*DataInput {
        errdefer gpa.free(data);
        const self = try gpa.create(DataInput);
        errdefer gpa.destroy(self);
        self.gpa = gpa;
        self.data = data;
        self.fixed = .fixed(data);
        if (gzip) try CompressedStreamTools.readGzipHeader(&self.fixed);
        self.inflate = .init(&self.fixed, if (gzip) .raw else .zlib, &self.window);
        return self;
    }
};

// The caller destroys the stream.
/// java: RegionFile.getChunkDataInputStream(II)Ljava/io/DataInputStream;
pub fn getChunkDataInputStream(self: *RegionFile, x: i32, z: i32) !?*DataInput {
    self.mutex.lockUncancelable(self.io);
    defer self.mutex.unlock(self.io);
    if (self.outOfBounds(x, z)) {
        self.debuglnChunk("READ", x, z, "out of bounds");
        return null;
    }
    return self.readStream(x, z) catch |e| switch (e) {
        error.OutOfMemory, error.NegativeArraySize, error.NullPointerException => return e,
        else => {
            self.debuglnChunk("READ", x, z, "exception");
            return null;
        },
    };
}

// The body of the `try` in getChunkDataInputStream.
fn readStream(self: *RegionFile, x: i32, z: i32) !?*DataInput {
    const offset = self.getOffset(x, z);
    if (offset == 0) return null;

    const sector = offset >> 8;
    const count = offset & 255;
    const free = self.sector_free orelse return error.NullPointerException;
    if (sector +% count > @as(i32, @intCast(free.items.len))) {
        self.debuglnChunk("READ", x, z, "invalid sector");
        return null;
    }

    try self.seek(sector *% 4096);
    const len = try self.readInt();
    if (len > 4096 * count) {
        self.debuglnChunk("READ", x, z, "invalid length");
        return null;
    }

    const version = try self.readByte();
    if (version == 1 or version == 2) {
        const size = len -% 1;
        if (size < 0) return error.NegativeArraySize;
        // A length of Integer.MIN_VALUE asks Java for more than it can allocate.
        if (size == std.math.maxInt(i32)) return error.OutOfMemory;
        const data = try self.gpa.alloc(u8, @intCast(size));
        @memset(data, 0);
        {
            errdefer self.gpa.free(data);
            _ = try self.read(data);
        }
        return try DataInput.create(self.gpa, data, version == 1);
    }

    self.debuglnChunk("READ", x, z, "unknown version");
    return null;
}

/// What getChunkDataOutputStream returns: a DataOutputStream over a deflating stream over the
/// chunk buffer.
pub const DataOutput = struct {
    gpa: std.mem.Allocator,
    buffer: RegionFileChunkBuffer,
    window: [flate.max_window_len]u8,
    deflate: flate.Compress,

    pub fn writer(self: *DataOutput) *std.Io.Writer {
        return &self.deflate.writer;
    }

    pub fn close(self: *DataOutput) !void {
        self.deflate.finish() catch return error.OutOfMemory;
        try self.buffer.close();
    }

    // Without a close nothing reaches the file.
    pub fn destroy(self: *DataOutput) void {
        const gpa = self.gpa;
        self.buffer.deinit();
        gpa.destroy(self);
    }
};

// The caller destroys the stream.
/// java: RegionFile.getChunkDataOutputStream(II)Ljava/io/DataOutputStream;
pub fn getChunkDataOutputStream(self: *RegionFile, x: i32, z: i32) !?*DataOutput {
    if (self.outOfBounds(x, z)) return null;
    const out = try self.gpa.create(DataOutput);
    errdefer self.gpa.destroy(out);
    out.gpa = self.gpa;
    out.buffer = try .init(self.gpa, self, x, z);
    errdefer out.buffer.deinit();
    out.deflate = flate.Compress.init(&out.buffer.buf.writer, &out.window, .zlib, .default) catch return error.OutOfMemory;
    return out;
}

// `count` is the length of `data`, as ByteArrayOutputStream passes its buffer and size.
/// java: RegionFile.write(II[BI)V
pub fn write(self: *RegionFile, x: i32, z: i32, data: []const u8, count: i32) !void {
    self.mutex.lockUncancelable(self.io);
    defer self.mutex.unlock(self.io);
    self.writeChunk(x, z, data, count) catch |e| switch (e) {
        error.IOException => std.debug.print("{s}\n", .{@errorName(e)}),
        else => return e,
    };
}

// The body of the `try` in write.
fn writeChunk(self: *RegionFile, x: i32, z: i32, data: []const u8, count: i32) !void {
    const offset = self.getOffset(x, z);
    var sector = offset >> 8;
    const old_sectors = offset & 255;
    const sectors = java.int.idiv(count +% 5, 4096) +% 1;
    if (sectors >= 256) return;

    if (sector != 0 and old_sectors == sectors) {
        self.func_22197_a("SAVE", x, z, count, "rewrite");
        try self.writeSector(sector, data, count);
    } else {
        const free = if (self.sector_free) |*list| list else return error.NullPointerException;
        var i: i32 = 0;
        while (i < old_sectors) : (i += 1) try setSector(free, sector +% i, true);

        var start: i32 = if (std.mem.indexOfScalar(bool, free.items, true)) |at| @intCast(at) else -1;
        var run: i32 = 0;
        if (start != -1) {
            var j = start;
            while (j < @as(i32, @intCast(free.items.len))) : (j += 1) {
                if (run != 0) {
                    if (free.items[@intCast(j)]) {
                        run += 1;
                    } else {
                        run = 0;
                    }
                } else if (free.items[@intCast(j)]) {
                    start = j;
                    run = 1;
                }

                if (run >= sectors) break;
            }
        }

        if (run >= sectors) {
            self.func_22197_a("SAVE", x, z, count, "reuse");
            sector = start;
            try self.setOffset(x, z, java.int.ishl(start, 8) | sectors);

            var j: i32 = 0;
            while (j < sectors) : (j += 1) try setSector(free, sector + j, false);

            try self.writeSector(sector, data, count);
        } else {
            self.func_22197_a("SAVE", x, z, count, "grow");
            try self.seek(try self.length());
            sector = @intCast(free.items.len);

            var j: i32 = 0;
            while (j < sectors) : (j += 1) {
                try self.writeBytes(&empty_sector);
                try free.append(self.gpa, false);
            }

            self.size_delta +%= 4096 *% sectors;
            try self.writeSector(sector, data, count);
            try self.setOffset(x, z, java.int.ishl(sector, 8) | sectors);
        }
    }

    const millis = @divFloor(std.Io.Clock.now(.real, self.io).nanoseconds, std.time.ns_per_ms);
    try self.func_22208_b(x, z, java.int.l2i(@intCast(@divTrunc(millis, 1000))));
}

/// java: RegionFile.write(I[BI)V
fn writeSector(self: *RegionFile, sector: i32, data: []const u8, count: i32) error{IOException}!void {
    self.debugln(" ");
    try self.seek(sector *% 4096);
    try self.writeInt(count +% 1);
    try self.writeBytes(&.{2});
    try self.writeBytes(data[0..@intCast(count)]);
}

/// java: RegionFile.outOfBounds(II)Z
fn outOfBounds(_: *const RegionFile, x: i32, z: i32) bool {
    return x < 0 or x >= 32 or z < 0 or z >= 32;
}

// Every caller has checked the bounds, or masked them.
fn slot(x: i32, z: i32) usize {
    return @intCast(x +% z *% 32);
}

/// java: RegionFile.getOffset(II)I
fn getOffset(self: *const RegionFile, x: i32, z: i32) i32 {
    return self.offsets[slot(x, z)];
}

/// java: RegionFile.func_22202_c(II)Z
pub fn func_22202_c(self: *const RegionFile, x: i32, z: i32) bool {
    return self.getOffset(x, z) != 0;
}

/// java: RegionFile.setOffset(III)V
fn setOffset(self: *RegionFile, x: i32, z: i32, offset: i32) error{IOException}!void {
    self.offsets[slot(x, z)] = offset;
    try self.seek((x +% z *% 32) *% 4);
    try self.writeInt(offset);
}

/// java: RegionFile.func_22208_b(III)V
fn func_22208_b(self: *RegionFile, x: i32, z: i32, time: i32) error{IOException}!void {
    self.field_22217_e[slot(x, z)] = time;
    try self.seek(4096 +% (x +% z *% 32) *% 4);
    try self.writeInt(time);
}

/// java: RegionFile.func_22196_b()V
pub fn func_22196_b(self: *RegionFile) void {
    if (self.data_file) |file| file.close(self.io);
    self.data_file = null;
}
