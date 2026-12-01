const std = @import("std");
const vfevents = @import("vfevents");
const glfw_backend = @import("vfevents_glfw");

const glfw = glfw_backend.glfw;

pub fn main() !void {
    if (glfw.glfwInit() == 0) return error.GlfwInitFailed;
    defer glfw.glfwTerminate();

    glfw.glfwWindowHint(glfw.GLFW_CLIENT_API, glfw.GLFW_NO_API);
    const window = glfw.glfwCreateWindow(960, 540, "vfevents: GLFW polling", null, null) orelse
        return error.WindowCreationFailed;
    defer glfw.glfwDestroyWindow(window);

    var backend: glfw_backend.Backend = undefined;
    backend.init(.{ .glfw_window = window });
    defer backend.deinit();

    const events = backend.eventSource();

    var frame: usize = 0;
    outer: while (frame < 180) : (frame += 1) {
        while (events.pollEvent()) |event| {
            switch (event) {
                .window => |value| {
                    std.debug.print("window: {s}\n", .{@tagName(value)});
                    if (value == .close_requested) break :outer;
                },
                .keyboard => |value| switch (value) {
                    .key => |key| std.debug.print(
                        "keyboard: {s} {s}\n",
                        .{ @tagName(key.key), @tagName(key.state) },
                    ),
                    .text => |text| std.debug.print("text: U+{X}\n", .{text.codepoint}),
                },
                .mouse => |value| std.debug.print("mouse: {s}\n", .{@tagName(value)}),
                .gamepad => |value| std.debug.print("gamepad: {s}\n", .{@tagName(value)}),
            }
        }

        _ = glfw.glfwWaitEventsTimeout(1.0 / 60.0);
    }

    std.debug.print("finished after {d} frames\n", .{frame});
}
