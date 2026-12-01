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

    const window_events = backend.window();
    const keyboard_events = backend.keyboard();
    const mouse_events = backend.mouse();
    const gamepad_events = backend.gamepad();

    var frame: usize = 0;
    outer: while (frame < 180) : (frame += 1) {
        while (window_events.pollEvent()) |event| {
            std.debug.print("window: {s}\n", .{@tagName(event)});
            if (event == .close_requested) break :outer;
        }

        while (keyboard_events.pollEvent()) |event| {
            switch (event) {
                .key => |value| std.debug.print(
                    "keyboard: {s} {s}\n",
                    .{ @tagName(value.key), @tagName(value.state) },
                ),
                .text => |value| std.debug.print("text: U+{X}\n", .{value.codepoint}),
            }
        }

        while (mouse_events.pollEvent()) |event| {
            std.debug.print("mouse: {s}\n", .{@tagName(event)});
        }

        while (gamepad_events.pollEvent()) |event| {
            std.debug.print("gamepad: {s}\n", .{@tagName(event)});
        }

        _ = glfw.glfwWaitEventsTimeout(1.0 / 60.0);
    }

    std.debug.print("finished after {d} frames\n", .{frame});
}
