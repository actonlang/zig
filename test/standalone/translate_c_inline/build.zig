const std = @import("std");

pub fn build(b: *std.Build) void {
    const test_step = b.step("test", "Test it");
    b.default_step = test_step;

    const target = b.graph.host;
    const translated = b.addTranslateC(.{
        .root_source_file = b.path("inline.h"),
        .target = target,
        .optimize = .Debug,
    });
    const tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("main.zig"),
        .target = target,
        .optimize = .Debug,
        .imports = &.{.{ .name = "c", .module = translated.createModule() }},
    }) });
    test_step.dependOn(&b.addRunArtifact(tests).step);
}
