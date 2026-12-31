const std = @import("std");
const stripped = @import("stripped");

pub inline fn twice(x: u32) u32 {
    var y = x;
    y += x;
    return y;
}

pub fn main() void {
    var x: u32 = 21;
    _ = &x;
    std.debug.assert(stripped.apply(@This(), x) == 42);
}
