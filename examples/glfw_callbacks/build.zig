const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const vfevents = b.dependency("vfevents", .{
        .target = target,
        .optimize = optimize,
        .glfw = true,
    });

    const module = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });
    module.addImport("vfevents", vfevents.module("vfevents"));
    module.addImport("vfevents_glfw", vfevents.module("vfevents_glfw"));

    const executable = b.addExecutable(.{
        .name = "glfw_callbacks",
        .root_module = module,
    });
    b.installArtifact(executable);

    const run = b.addRunArtifact(executable);
    run.step.dependOn(b.getInstallStep());

    const run_step = b.step("run", "Run the GLFW callback example");
    run_step.dependOn(&run.step);
}
