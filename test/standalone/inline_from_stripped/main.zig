const std = @import("std");
const fatal = std.process.fatal;
const stripped = @import("stripped");

pub fn main(init: std.process.Init) void {
    const first_line = @src().line + 1;
    const first = stripped.locate();
    expectLocation(init.io, first, first_line);

    expectLocation(init.io, stripped.call(inlined), inlined_line);
}

const inlined_line = 17;

/// Has debug info, unlike the function that it is inlined into.
inline fn inlined() usize {
    return stripped.here();
}

/// Of the call that returns to `address`.
fn expectLocation(io: std.Io, address: usize, line: u64) void {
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
    if (!std.mem.eql(u8, std.fs.path.basename(location.file_name), "main.zig") or location.line != line)
        fatal("{s}:{d} instead of main.zig:{d}", .{ location.file_name, location.line, line });
}
