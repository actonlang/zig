// Generated from count.txt
pub noinline fn count(total: *u32, n: u32, addresses: *[2]usize) void {
    total.* += 1;
    addresses[0] = here();
    total.* += n;
    addresses[1] = here();
}

noinline fn here() usize {
    return @returnAddress();
}
