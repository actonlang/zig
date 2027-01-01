const std = @import("std");

/// `stripped.zig` has no debug info. Its functions that are inlined into
/// `main.zig`, which has some, count as the line of the call there.
pub fn build(b: *std.Build) void {
    const test_step = b.step("test", "Test it");
    b.default_step = test_step;

    for ([_]?bool{ null, true }) |use_llvm| {
        const stripped = b.createModule(.{
            .root_source_file = b.path("stripped.zig"),
            .strip = true,
        });
        const exe = b.addExecutable(.{
            .name = "main",
            .root_module = b.createModule(.{
                .root_source_file = b.path("main.zig"),
                .target = b.graph.host,
                .optimize = .debug,
            }),
            .use_llvm = use_llvm,
        });
        exe.root_module.addImport("stripped", stripped);

        const run = b.addRunArtifact(exe);
        run.expectExitCode(0);
        test_step.dependOn(&run.step);
    }
}
