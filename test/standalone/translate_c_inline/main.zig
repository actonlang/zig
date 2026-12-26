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
