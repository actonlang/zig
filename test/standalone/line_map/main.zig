const std = @import("std");
const fatal = std.process.fatal;
const count = @import("generated/count.zig").count;

pub fn main(init: std.process.Init) void {
    var total: u32 = 0;
    var addresses: [2]usize = undefined;
    count(&total, 2, &addresses);
    if (total != 3) fatal("counted to {d}", .{total});

    expectLocation(init.io, addresses[0], 2, 3);
    expectLocation(init.io, addresses[1], 4, 4);
}

/// Of the call that returns to `address`.
fn expectLocation(io: std.Io, address: usize, line: u64, column: u64) void {
    var info: std.debug.SelfInfo = .init;
    defer info.deinit(io);

    const gpa = std.debug.getDebugInfoAllocator();
    var symbols: std.ArrayList(std.debug.Symbol) = .empty;
    defer symbols.deinit(gpa);
    var text_arena: std.heap.ArenaAllocator = .init(gpa);
    defer text_arena.deinit();

    info.getSymbols(io, gpa, text_arena.allocator(), address - 1, false, &symbols) catch |err|
        fatal("no symbol: {t}", .{err});
    const location = symbols.items[0].source_location orelse fatal("no source location", .{});
    if (!std.mem.eql(u8, std.fs.path.basename(location.file_name), "count.txt"))
        fatal("wrong file {s}", .{location.file_name});
    if (location.line != line or location.column != column)
        fatal("{d}:{d} instead of {d}:{d}", .{ location.line, location.column, line, column });
}
