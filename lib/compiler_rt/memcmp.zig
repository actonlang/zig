//! memcmp and bcmp.
//!
//! Two loads per input, one of the first bytes and one of the last, cover
//! every length from the size of a load to twice that. With loads of 2 to
//! 128 bytes they compare 2 to 256 bytes without a loop. Longer inputs take
//! a loop of blocks with the loads from `a` aligned, then the block that ends
//! at the last byte. No load reads outside the inputs.

const std = @import("std");
const builtin = @import("builtin");
const compiler_rt = @import("../compiler_rt.zig");
const symbol = compiler_rt.symbol;

comptime {
    if (builtin.object_format != .c) {
        symbol(&memcmp, "memcmp");
        symbol(&bcmp, "bcmp");
    }
}

const Ptr = [*]allowzero const u8;

fn memcmp(a: Ptr, b: Ptr, n: usize) callconv(.c) c_int {
    return compare(.order, a, b, n);
}

fn bcmp(a: Ptr, b: Ptr, n: usize) callconv(.c) c_int {
    return compare(.equality, a, b, n);
}

/// memcmp returns the order of the inputs, bcmp only whether they differ.
const Kind = enum { order, equality };

/// A vector that fills a register, or `usize` on targets whose vectors are no
/// wider than a `u64` and so gain nothing over it.
const Element = element: {
    const Vector = compiler_rt.PreferredLoadStoreElement;
    break :element if (@sizeOf(Vector) > 8) Vector else usize;
};

/// ReleaseSmall, backends without vectors and targets with a 16-bit usize
/// compare one byte at a time.
const byte_by_byte = builtin.mode == .small or @sizeOf(usize) < 4 or switch (builtin.zig_backend) {
    // These backends don't support vectors yet.
    .stage2_aarch64, .stage2_loongarch, .stage2_powerpc, .stage2_riscv64 => true,
    else => false,
};

inline fn compare(comptime kind: Kind, a: Ptr, b: Ptr, n: usize) c_int {
    @setRuntimeSafety(compiler_rt.test_safety);
    if (byte_by_byte) return compareBytes(a, b, n);
    if (n <= 16) {
        if (n < 4) return compareUpTo3(kind, a, b, n);
        if (n <= 8) return compareEnds(kind, u32, a, b, n);
        return compareEnds(kind, u64, a, b, n);
    }
    if (Element == usize) return compareLong(kind, usize, a, b, n);
    inline for (.{ 16, 32, 64, 128 }) |size| {
        if (n <= 2 * size) return compareEnds(kind, @Vector(size, u8), a, b, n);
    }
    return compareLong(kind, @Vector(@min(4 * @sizeOf(Element), 256), u8), a, b, n);
}

inline fn compareBytes(a: Ptr, b: Ptr, n: usize) c_int {
    @setRuntimeSafety(compiler_rt.test_safety);
    for (0..n) |i| {
        if (a[i] != b[i]) return @as(c_int, a[i]) - b[i];
    }
    return 0;
}

/// n <= 3.
inline fn compareUpTo3(comptime kind: Kind, a: Ptr, b: Ptr, n: usize) c_int {
    @setRuntimeSafety(compiler_rt.test_safety);
    if (n >= 2) return compareEnds(kind, u16, a, b, n);
    return if (n == 0) 0 else byteOrder(a, b, 0);
}

/// @sizeOf(T) <= n <= 2 * @sizeOf(T).
inline fn compareEnds(comptime kind: Kind, comptime T: type, a: Ptr, b: Ptr, n: usize) c_int {
    @setRuntimeSafety(compiler_rt.test_safety);
    const tail = n - @sizeOf(T);
    if (kind == .equality) {
        const diff = (load(T, a) ^ load(T, b)) | (load(T, a + tail) ^ load(T, b + tail));
        return switch (T) {
            u16 => diff,
            u32 => @bitCast(diff),
            else => @intFromBool(anyBit(diff)),
        };
    }
    // The tails count only when the heads are equal.
    if (@typeInfo(T) == .int) {
        const a_head = loadBig(T, a);
        const b_head = loadBig(T, b);
        const a_tail = loadBig(T, a + tail);
        const b_tail = loadBig(T, b + tail);
        const in_head = a_head != b_head;
        return orderOf(T, if (in_head) a_head else a_tail, if (in_head) b_head else b_tail);
    }
    const head_mask = diffMask(T, a, b);
    const tail_mask = diffMask(T, a + tail, b + tail);
    if (@sizeOf(T) <= 32) {
        const mask = @as(u64, head_mask) | (@as(u64, tail_mask) << @intCast(tail));
        return if (mask == 0) 0 else byteOrder(a, b, @ctz(mask));
    }
    const in_head = head_mask != 0;
    const mask = if (in_head) head_mask else tail_mask;
    const start = if (in_head) 0 else tail;
    return if (mask == 0) 0 else byteOrder(a, b, start + @ctz(mask));
}

/// n >= @sizeOf(T).
inline fn compareLong(comptime kind: Kind, comptime T: type, a: Ptr, b: Ptr, n: usize) c_int {
    @setRuntimeSafety(compiler_rt.test_safety);
    if (anyBit(load(T, a) ^ load(T, b))) return compareBlock(kind, T, a, b);
    const last = n - @sizeOf(T);
    // The loop starts where `a` is aligned, inside or right after the first
    // block.
    const alignment = @min(@sizeOf(Element), @sizeOf(T));
    var i: usize = @sizeOf(T) - @intFromPtr(a) % alignment;
    while (i < last) : (i += @sizeOf(T)) {
        const x: *allowzero align(alignment) const T = @ptrCast(@alignCast(a + i));
        if (anyBit(x.* ^ load(T, b + i))) break;
    } else i = last;
    return compareBlock(kind, T, a + i, b + i);
}

/// Compares @sizeOf(T) bytes.
inline fn compareBlock(comptime kind: Kind, comptime T: type, a: Ptr, b: Ptr) c_int {
    @setRuntimeSafety(compiler_rt.test_safety);
    if (kind == .equality) return @intFromBool(anyBit(load(T, a) ^ load(T, b)));
    if (@typeInfo(T) == .int) return orderOf(T, loadBig(T, a), loadBig(T, b));
    const mask = diffMask(T, a, b);
    return if (mask == 0) 0 else byteOrder(a, b, @ctz(mask));
}

inline fn load(comptime T: type, p: Ptr) T {
    return @as(*allowzero align(1) const T, @ptrCast(p)).*;
}

inline fn anyBit(x: anytype) bool {
    const T = @TypeOf(x);
    if (@typeInfo(T) == .int) return x != 0;
    if (@sizeOf(T) <= @sizeOf(Element)) return @reduce(.Or, x) != 0;
    // On aarch64 LLVM makes one mask per register of a wider vector, so fold
    // it to one register first. std.simd.extract would do, but it takes most
    // of the comptime branch quota.
    const len = @sizeOf(Element);
    const indices = comptime std.simd.iota(i32, len);
    var folded: @Vector(len, u8) = @splat(0);
    inline for (0..@sizeOf(T) / len) |i| {
        folded |= @shuffle(u8, x, undefined, indices + @as(@Vector(len, i32), @splat(i * len)));
    }
    return @reduce(.Or, folded) != 0;
}

/// Bit `i` is set when byte `i` at `a` and `b` differs.
inline fn diffMask(comptime V: type, a: Ptr, b: Ptr) @Int(.unsigned, @sizeOf(V)) {
    return @bitCast(load(V, a) != load(V, b));
}

inline fn byteOrder(a: Ptr, b: Ptr, i: usize) c_int {
    return @as(c_int, a[i]) - b[i];
}

/// The first byte is the most significant, so integer order is byte order.
inline fn loadBig(comptime T: type, p: Ptr) T {
    return std.mem.nativeToBig(T, load(T, p));
}

inline fn orderOf(comptime T: type, x: T, y: T) c_int {
    if (T == u16) return @as(c_int, x) - y;
    return @as(c_int, @intFromBool(x > y)) - @intFromBool(x < y);
}

fn expectCompare(a: [*]const u8, b: [*]const u8, n: usize) !void {
    const expected = std.mem.order(u8, a[0..n], b[0..n]);
    try std.testing.expectEqual(expected, std.math.order(memcmp(a, b, n), 0));
    try std.testing.expectEqual(expected == .eq, bcmp(a, b, n) == 0);
}

/// Compares `n` equal bytes, then inputs whose first difference is at each
/// of `positions`. The bytes of `a` are neither 0 nor 0xff.
fn expectEachDifference(a: [*]const u8, b: [*]u8, n: usize, positions: []const usize) !void {
    @memcpy(b, a[0..n]);
    try expectCompare(a, b, n);
    for (positions) |p| {
        if (p >= n) continue;
        for ([_][2]u8{ .{ 0, 0xff }, .{ 0xff, 0 } }) |bytes| {
            // One byte differs.
            b[p] = bytes[0];
            try expectCompare(a, b, n);
            // So do all bytes after it, in the opposite order.
            @memset(b[p + 1 .. n], bytes[1]);
            try expectCompare(a, b, n);
            @memcpy(b[p..n], a[p..n]);
        }
    }
}

test "memcmp and bcmp at every length, offset and difference" {
    const max_len = 260;
    var a_buf: [max_len + 16]u8 = undefined;
    var b_buf: [max_len + 16]u8 = undefined;
    var positions: [max_len]usize = undefined;
    for (&positions, 0..) |*p, i| p.* = i;
    for (&a_buf, 0..) |*x, i| x.* = @intCast(1 + (i * 7) % 254);
    for ([_]usize{ 0, 1, 15 }) |a_offset| {
        for ([_]usize{ 0, 3 }) |b_offset| {
            for (0..max_len + 1) |n| {
                // The bytes past the end differ, so they must not count.
                @memset(&b_buf, 0xff);
                const a = a_buf[a_offset..].ptr;
                try expectEachDifference(a, b_buf[b_offset..].ptr, n, &positions);
            }
        }
    }
}

test "memcmp and bcmp at every length and alignment of the loop" {
    const alignment = @min(@sizeOf(Element), 256);
    const block = @min(4 * alignment, 256);
    const max_len = 256 + 3 * block + 1;
    var a_buf: [max_len + alignment]u8 align(alignment) = undefined;
    var b_buf: [max_len + alignment]u8 = undefined;
    for (&a_buf, 0..) |*x, i| x.* = @intCast(1 + (i * 7) % 254);
    for (0..alignment) |a_offset| {
        const loop = block - a_offset;
        for (257..max_len + 1) |n| {
            @memset(&b_buf, 0xff);
            try expectEachDifference(a_buf[a_offset..].ptr, b_buf[n % alignment ..].ptr, n, &.{
                0, loop - 1, loop, loop + block - 1, loop + block, n - block - 1, n - block, n - 1,
            });
        }
    }
}

test "memcmp and bcmp of no bytes" {
    const null_ptr: Ptr = @ptrFromInt(0);
    try std.testing.expect(memcmp(null_ptr, null_ptr, 0) == 0);
    try std.testing.expect(bcmp(null_ptr, null_ptr, 0) == 0);
}

test "memcmp and bcmp read no byte outside the inputs" {
    switch (builtin.os.tag) {
        .linux, .macos => {},
        else => return error.SkipZigTest,
    }
    // Each input is at the start or the end of a page with the pages around
    // it unmapped.
    const page_size = std.heap.pageSize();
    var pages: [2][]align(std.heap.page_size_min) u8 = undefined;
    for (&pages) |*page| {
        const map = try std.posix.mmap(
            null,
            3 * page_size,
            .{ .READ = true, .WRITE = true },
            .{ .TYPE = .PRIVATE, .ANONYMOUS = true },
            -1,
            0,
        );
        std.posix.munmap(map[0..page_size]);
        std.posix.munmap(@alignCast(map[2 * page_size ..]));
        page.* = @alignCast(map[page_size..][0..page_size]);
        @memset(page.*, 0x5a);
    }
    defer for (pages) |page| std.posix.munmap(page);
    for (0..1100) |n| {
        for ([_]usize{ 0, page_size - n }) |a_offset| {
            for ([_]usize{ 0, page_size - n }) |b_offset| {
                const a = pages[0][a_offset..].ptr;
                const b = pages[1][b_offset..].ptr;
                try expectEachDifference(a, b, n, &.{ 0, n / 2, n -| 1 });
            }
        }
    }
}
