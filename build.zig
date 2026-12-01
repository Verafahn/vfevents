const std = @import("std");

pub fn build(b: *std.Build) !void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const options = parseOptions(b, target);
    if (options.windows and target.result.os.tag != .windows) {
        @panic("the Windows backend can only be built for Windows targets");
    }

    const core = addCoreModule(b, .{
        .target = target,
        .optimize = optimize,
    });

    var glfw_module: ?*std.Build.Module = null;
    if (options.glfw) {
        glfw_module = try addGlfwBackend(b, .{
            .target = target,
            .optimize = optimize,
            .core = core,
        });
    }

    var windows_module: ?*std.Build.Module = null;
    if (options.windows and target.result.os.tag == .windows) {
        windows_module = addWindowsBackend(b, .{
            .target = target,
            .optimize = optimize,
            .core = core,
        });
    }

    addTests(b, .{
        .core = core,
        .glfw = glfw_module,
        .windows = windows_module,
    });

    if (b.isRoot()) {
        addExamples(b, .{
            .target = target,
            .glfw = glfw_module != null,
            .windows = windows_module != null,
        });
    }
}

const Options = struct {
    glfw: bool,
    windows: bool,
};

fn parseOptions(b: *std.Build, target: std.Build.ResolvedTarget) Options {
    return .{
        .glfw = b.option(bool, "glfw", "Build the optional GLFW backend") orelse b.isRoot(),
        .windows = b.option(bool, "windows", "Build the optional Windows API backend") orelse
            (b.isRoot() and target.result.os.tag == .windows),
    };
}

const ModuleOptions = struct {
    target: std.Build.ResolvedTarget,
    optimize: std.builtin.Optimize,
};

fn addCoreModule(b: *std.Build, options: ModuleOptions) *std.Build.Module {
    return b.addModule("vfevents", .{
        .root_source_file = b.path("src/root.zig"),
        .target = options.target,
        .optimize = options.optimize,
    });
}

const BackendOptions = struct {
    target: std.Build.ResolvedTarget,
    optimize: std.builtin.Optimize,
    core: *std.Build.Module,
};

fn addGlfwBackend(b: *std.Build, options: BackendOptions) !?*std.Build.Module {
    const binding = try addGlfwBinding(b, options) orelse return null;

    const module = b.addModule("vfevents_glfw", .{
        .root_source_file = b.path("src/device/backend/glfw/root.zig"),
        .target = options.target,
        .optimize = options.optimize,
    });
    module.addImport("vfevents", options.core);
    module.addImport("glfw", binding.module);
    return module;
}

const GlfwBinding = struct {
    module: *std.Build.Module,
};

fn addGlfwBinding(b: *std.Build, options: BackendOptions) !?GlfwBinding {
    const translate_c = b.lazyImport(@This(), "translate_c") orelse return null;
    const glfw_dependency = try b.dependencyLazy("glfw_zig", .{
        .target = options.target,
        .optimize = options.optimize,
    });
    const glfw_library = glfw_dependency.artifact("glfw");

    const translator = translate_c.Translator.init(
        try b.dependencyLazy("translate_c", .{}),
        .{
            .name = "glfw",
            .c_source_file = glfw_dependency.path("glfw/include/GLFW/glfw3.h"),
            .target = options.target,
            .optimize = options.optimize,
        },
    );
    translator.defineCMacro("GLFW_INCLUDE_NONE", null);
    translator.linkLibrary(glfw_library);
    return .{ .module = translator.mod };
}

fn addWindowsBackend(b: *std.Build, options: BackendOptions) *std.Build.Module {
    const module = b.addModule("vfevents_windows", .{
        .root_source_file = b.path("src/device/backend/windows/root.zig"),
        .target = options.target,
        .optimize = options.optimize,
    });
    module.addImport("vfevents", options.core);
    module.linkSystemLibrary("user32", .{ .use_pkg_config = .no });
    return module;
}

const TestOptions = struct {
    core: *std.Build.Module,
    glfw: ?*std.Build.Module,
    windows: ?*std.Build.Module,
};

fn addTests(b: *std.Build, options: TestOptions) void {
    const step = b.step("test", "Run unit tests");
    addTest(b, step, options.core);
    if (options.glfw) |module| addTest(b, step, module);
    if (options.windows) |module| addTest(b, step, module);
}

fn addTest(b: *std.Build, step: *std.Build.Step, module: *std.Build.Module) void {
    const tests = b.addTest(.{ .root_module = module });
    step.dependOn(&b.addRunArtifact(tests).step);
}

const ExamplesOptions = struct {
    target: std.Build.ResolvedTarget,
    glfw: bool,
    windows: bool,
};

const Example = struct {
    path: []const u8,
    step_name: []const u8,
    description: []const u8,
    available: bool,
};

fn addExamples(b: *std.Build, options: ExamplesOptions) void {
    const step = b.step("examples", "Run all examples");
    const native = options.target.query.isNative();
    const host_windows = options.target.result.os.tag == .windows;

    addExample(b, step, .{
        .path = "examples/action",
        .step_name = "run-example-action",
        .description = "Run the headless action example",
        .available = true,
    });
    addExample(b, step, .{
        .path = "examples/glfw_polling",
        .step_name = "run-example-glfw-polling",
        .description = "Run the GLFW polling example",
        .available = options.glfw and native,
    });
    addExample(b, step, .{
        .path = "examples/glfw_callbacks",
        .step_name = "run-example-glfw-callbacks",
        .description = "Run the GLFW callback example",
        .available = options.glfw and native,
    });
    addExample(b, step, .{
        .path = "examples/windows_polling",
        .step_name = "run-example-windows-polling",
        .description = "Run the Windows API polling example",
        .available = options.windows and native and host_windows,
    });
}

fn addExample(b: *std.Build, parent: *std.Build.Step, example: Example) void {
    if (!example.available) return;

    const run = b.addSystemCommand(&.{ b.graph.zig_exe, "build", "run" });
    run.setName(example.step_name);
    run.setCwd(b.path(example.path));

    const step = b.step(example.step_name, example.description);
    step.dependOn(&run.step);
    parent.dependOn(&run.step);
}
