//! What the lines of a Zig file come from that is generated from another file,
//! the source. Debug info then has the lines of the source, and its path. The
//! language is Acton there, for the whole module or object that has such a file.
//!
//! The line map of a file is in the file next to it that has ".lines" added to
//! its name. The first line is the path of the source, as seen from there. The
//! others are for the lines of the Zig file, each with the line and the column
//! in the source that it comes from, as "12:5", both counted from one.
//!
//! A cached build notices when the line map changes or goes away, but not when
//! a file that had none gets one: the file itself has to change with it.

const std = @import("std");
const LineColumn = std.zig.AstGen.LineColumn;
const Path = Compilation.Path;

const Compilation = @import("Compilation.zig");
const LineMap = @This();

/// Of the line map itself.
path: Path,
/// The absolute path of the source.
source: []const u8,
/// By the lines of the Zig file.
lines: []const LineColumn,
hash: u32,

/// Returns null if the Zig file at `zig_path` has no line map.
pub fn load(comp: *Compilation, zig_path: Path) !?LineMap {
    const gpa = comp.gpa;
    const io = comp.io;

    const name = try std.mem.concat(gpa, u8, &.{ std.fs.path.basename(zig_path.sub_path), ".lines" });
    defer gpa.free(name);
    const path = try zig_path.upJoin(gpa, comp.dirs, name);
    errdefer path.deinit(gpa);

    const dir, const sub_path = path.openInfo(comp.dirs);
    const text = dir.readFileAlloc(io, sub_path, gpa, .limited(std.math.maxInt(u32))) catch |err| switch (err) {
        error.FileNotFound => {
            path.deinit(gpa);
            return null;
        },
        else => |e| return e,
    };
    defer gpa.free(text);

    var rows = std.mem.splitScalar(u8, std.mem.trimEnd(u8, text, "\n"), '\n');
    const map_path = try path.toAbsolute(&comp.dirs, gpa);
    defer gpa.free(map_path);
    const source_path = rows.first();
    if (source_path.len == 0) return error.InvalidLineMap;
    const source = try std.fs.path.resolve(gpa, &.{ map_path, "..", source_path });
    errdefer gpa.free(source);

    var lines: std.ArrayList(LineColumn) = .empty;
    errdefer lines.deinit(gpa);
    while (rows.next()) |row| {
        const line, const column = std.mem.cutScalar(u8, row, ':') orelse return error.InvalidLineMap;
        try lines.append(gpa, .{ try number(line), try number(column) });
    }

    return .{
        .path = path,
        .source = source,
        .lines = try lines.toOwnedSlice(gpa),
        .hash = @truncate(std.hash.Wyhash.hash(0, text)),
    };
}

pub fn deinit(map: *LineMap, gpa: std.mem.Allocator) void {
    map.path.deinit(gpa);
    gpa.free(map.source);
    gpa.free(map.lines);
    map.* = undefined;
}

/// From one in the file, from zero in the compiler.
fn number(digits: []const u8) error{InvalidLineMap}!u32 {
    const n = std.fmt.parseInt(u32, digits, 10) catch return error.InvalidLineMap;
    return std.math.sub(u32, n, 1) catch error.InvalidLineMap;
}
