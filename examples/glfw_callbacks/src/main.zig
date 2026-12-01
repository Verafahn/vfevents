const std = @import("std");
const vfevents = @import("vfevents");
const glfw_backend = @import("vfevents_glfw");

const glfw = glfw_backend.glfw;

const WindowState = struct {
    close_requested: bool = false,
};

fn onWindow(context: ?*anyopaque, event: vfevents.Window.Event) void {
    const state: *WindowState = @ptrCast(@alignCast(context.?));
    if (event == .close_requested) state.close_requested = true;
    std.debug.print("window: {s}\n", .{@tagName(event)});
}

fn onKeyboard(context: ?*anyopaque, event: vfevents.Keyboard.Event) void {
    _ = context;
    switch (event) {
        .key => |value| std.debug.print(
            "keyboard: {s} {s}\n",
            .{ @tagName(value.key), @tagName(value.state) },
        ),
        .text => |value| std.debug.print("text: U+{X}\n", .{value.codepoint}),
    }
}

fn onMouse(context: ?*anyopaque, event: vfevents.Mouse.Event) void {
    _ = context;
    std.debug.print("mouse: {s}\n", .{@tagName(event)});
}

fn onGamepad(context: ?*anyopaque, event: vfevents.Gamepad.Event) void {
    _ = context;
    std.debug.print("gamepad: {s}\n", .{@tagName(event)});
}

pub fn main() !void {
    if (glfw.glfwInit() == 0) return error.GlfwInitFailed;
    defer glfw.glfwTerminate();

    glfw.glfwWindowHint(glfw.GLFW_CLIENT_API, glfw.GLFW_NO_API);
    const window = glfw.glfwCreateWindow(960, 540, "vfevents: GLFW callbacks", null, null) orelse
        return error.WindowCreationFailed;
    defer glfw.glfwDestroyWindow(window);

    var backend: glfw_backend.Backend = undefined;
    backend.init(.{ .glfw_window = window });
    defer backend.deinit();

    var window_state: WindowState = .{};

    backend.window().setListener(.{ .context = &window_state, .callback = onWindow });
    backend.keyboard().setListener(.{ .callback = onKeyboard });
    backend.mouse().setListener(.{ .callback = onMouse });
    backend.gamepad().setListener(.{ .callback = onGamepad });

    var frame: usize = 0;
    while (frame < 180 and !window_state.close_requested) : (frame += 1) {
        backend.pump();
        _ = glfw.glfwWaitEventsTimeout(1.0 / 60.0);
    }

    std.debug.print("finished after {d} frames\n", .{frame});
}
