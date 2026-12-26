const std = @import("std");
const c = @import("c");

// The translation of inline.h fails if one of its static assertions fails
test "__builtin_classify_type" {
    _ = c.struct_inner;
}
