const std = @import("std");

/// `stripped.zig` has no debug info and inlines a function of `main.zig`,
/// which has some.
pub fn build(b: *std.Build) void {
    const test_step = b.step("test", "Test it");
    b.default_step = test_step;

    const target = b.standardTargetOptions(.{});

    for ([_]std.builtin.OptimizeMode{ .debug, .fast }) |optimize| {
        const stripped = b.createModule(.{
            .root_source_file = b.path("stripped.zig"),
            .target = target,
            .optimize = optimize,
            .strip = true,
        });
        const exe = b.addExecutable(.{
            .name = "main",
            .root_module = b.createModule(.{
                .root_source_file = b.path("main.zig"),
                .target = target,
                .optimize = optimize,
                .strip = false,
            }),
            .use_llvm = true,
        });
        exe.root_module.addImport("stripped", stripped);

        const run = b.addRunArtifact(exe);
        run.expectExitCode(0);
        test_step.dependOn(&run.step);
    }
}
