pub noinline fn apply(comptime M: type, x: u32) u32 {
    return M.twice(x);
}
