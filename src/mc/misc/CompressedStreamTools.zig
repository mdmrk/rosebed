const std = @import("std");

const NBTBase = @import("../nbt/NBTBase.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");

const CompressedStreamTools = @This();

const flate = std.compress.flate;

pub const ReadError = NBTBase.ReadError || error{IOException};

/// java: CompressedStreamTools.func_1138_a(Ljava/io/InputStream;)LNBTTagCompound;
pub fn func_1138_a(gpa: std.mem.Allocator, in: *std.Io.Reader) ReadError!*NBTTagCompound {
    try readGzipHeader(in);
    var window: [flate.max_window_len]u8 = undefined;
    // The trailer (crc, size) is never read: Java closes the stream as soon as the compound is parsed.
    var gzip: flate.Decompress = .init(in, .raw, &window);
    return func_1141_a(gpa, &gzip.reader);
}

// GZIPInputStream.readHeader
pub fn readGzipHeader(in: *std.Io.Reader) ReadError!void {
    var crc: std.hash.Crc32 = .init();
    const fixed = try in.takeArray(10);
    crc.update(fixed);
    if (std.mem.readInt(u16, fixed[0..2], .little) != 0x8b1f) return error.IOException;
    if (fixed[2] != 8) return error.IOException;
    const flg = fixed[3];
    if (flg & 4 != 0) {
        const len_bytes = try in.takeArray(2);
        crc.update(len_bytes);
        const len = std.mem.readInt(u16, len_bytes, .little);
        const extra = try in.take(len);
        crc.update(extra);
    }
    if (flg & 8 != 0) try skipZeroTerminated(in, &crc);
    if (flg & 16 != 0) try skipZeroTerminated(in, &crc);
    if (flg & 2 != 0) {
        const stored = try in.takeInt(u16, .little);
        if (stored != @as(u16, @truncate(crc.final()))) return error.IOException;
    }
}

fn skipZeroTerminated(in: *std.Io.Reader, crc: *std.hash.Crc32) ReadError!void {
    while (true) {
        const b = try in.takeByte();
        crc.update(&.{b});
        if (b == 0) return;
    }
}

/// java: CompressedStreamTools.writeGzippedCompoundToOutputStream(LNBTTagCompound;Ljava/io/OutputStream;)V
pub fn writeGzippedCompoundToOutputStream(tag: *NBTTagCompound, out: *std.Io.Writer) NBTBase.WriteError!void {
    var window: [flate.max_window_len]u8 = undefined;
    var gzip = try flate.Compress.init(out, &window, .gzip, .default);
    // `finally { close() }`: the stream is finished even when the body failed.
    func_1139_a(tag, &gzip.writer) catch |e| {
        gzip.finish() catch {};
        return e;
    };
    try gzip.finish();
}

/// java: CompressedStreamTools.func_1141_a(Ljava/io/DataInput;)LNBTTagCompound;
pub fn func_1141_a(gpa: std.mem.Allocator, in: *std.Io.Reader) ReadError!*NBTTagCompound {
    const tag = try NBTBase.readTag(gpa, in);
    if (tag.kind == .compound) {
        return @fieldParentPtr("base", tag);
    } else {
        tag.deinit();
        return error.IOException;
    }
}

/// java: CompressedStreamTools.func_1139_a(LNBTTagCompound;Ljava/io/DataOutput;)V
pub fn func_1139_a(tag: *NBTTagCompound, out: *std.Io.Writer) NBTBase.WriteError!void {
    return NBTBase.writeTag(&tag.base, out);
}
