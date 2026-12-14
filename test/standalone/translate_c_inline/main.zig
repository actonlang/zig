const std = @import("std");
const c = @import("c");

// The translation of inline.h fails if one of its static assertions fails
test "__builtin_classify_type" {
    _ = c.struct_inner;
}

test "an asm memory barrier" {
    var slot: c_int = 0;
    try std.testing.expectEqual(7, c.publish(&slot, 7));
    try std.testing.expectEqual(7, slot);
}

test "a vector at a runtime index" {
    const v: c.vec4 = .{ 1.5, 2.5, 3.5, 4.5 };
    var i: c_int = 2;
    _ = &i;
    try std.testing.expectEqual(3.5, c.lane(v, i));
    try std.testing.expectEqual(13.5, c.lane_sum(v));
}

test "an unsigned integer to a signed type of the same width" {
    // unsigned long and long long have the same width on LP64 targets
    const max = std.math.maxInt(c_ulong);
    const expected: c_longlong = if (@bitSizeOf(c_ulong) == @bitSizeOf(c_longlong)) -1 else max;
    try std.testing.expectEqual(expected, c.cast_unsigned_long(max));
    try std.testing.expectEqual(expected, c.return_unsigned_long(max));
    try std.testing.expectEqual(5, c.cast_unsigned_long(5));
    try std.testing.expectEqual(5, c.return_unsigned_int(5));
}
