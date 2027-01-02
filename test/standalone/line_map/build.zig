const std = @import("std");

/// `generated/count.zig` has a line map, which says where in `count.txt` its
/// lines come from: debug info has the lines of `count.txt`, and Acton as the
/// language.
pub fn build(b: *std.Build) void {
    const test_step = b.step("test", "Test it");
    b.default_step = test_step;

    for ([_]?bool{ null, true }) |use_llvm| {
        const exe = b.addExecutable(.{
            .name = "main",
            .root_module = b.createModule(.{
                .root_source_file = b.path("main.zig"),
                .target = b.graph.host,
                .optimize = .debug,
            }),
            .use_llvm = use_llvm,
        });

        const run = b.addRunArtifact(exe);
        run.expectExitCode(0);
        test_step.dependOn(&run.step);

        if (use_llvm == true) {
            const language = b.fmt("language: {d},", .{std.dwarf.LANG.Acton});
            const check = b.addCheckFile(exe.getEmittedLlvmIr(), .{ .expected_matches = &.{language} });
            test_step.dependOn(&check.step);
        }
    }
}
