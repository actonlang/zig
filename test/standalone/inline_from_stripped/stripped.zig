pub inline fn locate() usize {
    return here();
}

pub inline fn call(comptime function: anytype) usize {
    return function();
}

pub noinline fn here() usize {
    return @returnAddress();
}
