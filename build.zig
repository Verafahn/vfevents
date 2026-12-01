const std = @import("std");

pub fn build(b: *std.Build) !void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const build_options = b.addOptions();

    const use_glfw = b.option(
        bool,
        "glfw",
        "",
    ) orelse b.isRoot();
    build_options.addOption(bool, "enable_glfw", use_glfw);

    if (use_glfw) {
        const glfw_zig = b.dependency("glfw_zig", .{});

        const translate_c = b.lazyImport(@This(), "translate_c").?;
        const glfw = translate_c.Translator.init(
            b.dependency("translate_c", .{}),
            .{
                .c_source_file = glfw_zig.path("glfw/include/GLFW/glfw3.h"),
                .target = target,
                .optimize = optimize,
            },
        );

        _ = glfw;
    }
}
