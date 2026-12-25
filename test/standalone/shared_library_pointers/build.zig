const std = @import("std");

pub fn build(b: *std.Build) void {
    const test_step = b.step("test", "Test it");
    b.default_step = test_step;

    const target = b.graph.host;
    // A pointer to data of a DLL is not a constant.
    if (target.result.os.tag == .windows) return;

    const lib = b.addLibrary(.{
        .linkage = .dynamic,
        .name = "table",
        .root_module = b.createModule(.{
            .root_source_file = null,
            .target = target,
            .optimize = .debug,
            .link_libc = true,
        }),
    });
    lib.root_module.addCSourceFile(.{ .file = b.path("table.c"), .flags = &.{} });

    const exe = b.addExecutable(.{
        .name = "main",
        .root_module = b.createModule(.{
            .root_source_file = null,
            .target = target,
            .optimize = .debug,
            .link_libc = true,
        }),
    });
    exe.root_module.addCSourceFile(.{ .file = b.path("main.c"), .flags = &.{} });
    exe.root_module.linkLibrary(lib);

    const run = b.addRunArtifact(exe);
    run.expectExitCode(0);
    test_step.dependOn(&run.step);
}
