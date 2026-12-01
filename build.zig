const std = @import("std");
const translate_c = @import("translate_c");

pub fn build(b: *std.Build) !void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const glfw_zig = b.dependency("glfw_zig", .{});
    const glfw = translate_c.Translator.init(
        b.dependency("translate_c", .{}),
        .{
            .c_source_file = glfw_zig.path("glfw/include/GLFW/glfw3.h"),
            .target = target,
            .optimize = optimize,
        },
    );

    _ = glfw.mod;
}
