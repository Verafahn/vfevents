const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    if (target.result.os.tag != .windows) {
        @panic("the Windows polling example requires a Windows target");
    }

    const vfevents = b.dependency("vfevents", .{
        .target = target,
        .optimize = optimize,
        .windows = true,
    });

    const module = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });
    module.addImport("vfevents", vfevents.module("vfevents"));
    module.addImport("vfevents_windows", vfevents.module("vfevents_windows"));

    const executable = b.addExecutable(.{
        .name = "windows_polling",
        .root_module = module,
    });
    b.installArtifact(executable);

    const run = b.addRunArtifact(executable);
    run.step.dependOn(b.getInstallStep());

    const run_step = b.step("run", "Run the Windows polling example");
    run_step.dependOn(&run.step);
}
